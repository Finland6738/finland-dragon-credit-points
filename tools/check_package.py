"""Offline check of what the release package contains (the BigWigs packager reads .pkgmeta). No network, no secrets.

Adapted from Azeroth Accord (tools/check_package.py), same owner, GPL-3.0. FDCP bundles no font, so the
font-licence rules of the original are left out.

Two modes:

  python -I -X utf8 tools/check_package.py
      Reads .pkgmeta and the files git tracks, and works out what the BigWigs packager would put in the zip: the
      packager copies only tracked files, skips every dotfile and dot-folder, skips what `ignore:` matches (a shell
      pattern against the path from the repository root, `*` crossing folders), adds the `externals:` and moves the
      addon folder to the top of the package (`move-folders:`). It then checks the result (see check_contents).
      Add --list to print the files.

  python -I -X utf8 tools/check_package.py --zip .release/FinlandDragonCreditPoints-v1.0.0-forever.zip [--tag v1.0.0] [--list]
      Checks a zip the packager really built, with the same rules plus: the version in the TOC was filled in (and is
      the tag), and every file the TOC and embeds.xml load is inside.

Rules: the GPL-3.0 LICENSE ships; Tests/, docs/, tools/, .github,
Markdown files and other development files do not; no packaged Lua file can run as a development build (the
`--@debug@` block of Core/Config.lua is commented out by the packager, so Config.DEV is false in a release);
every Lua file in the addon is loaded by the TOC; the modules of AzerothLib ship with their licence and are loaded.

The kit (ADR 0015): while nothing loads it, its 13 MB must stay out of the package. KIT_HELD says so, the `ignore:` of
.pkgmeta does it, and the check fails when the kit would ship or when a TOC or embeds.xml loads it. No `ignore:` entry may
end with a slash or hold a comment: the packager would leave nothing out.

Also called by tools/check_docs.py (with a self-test of the zip rules on small made-up zips).
"""
import argparse
import fnmatch
import io
import os
import re
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import fetch_libs  # noqa: E402  (the one parser of the externals block)

PKGMETA = os.path.join(ROOT, ".pkgmeta")
LICENSE_FIRST_LINE = "GNU GENERAL PUBLIC LICENSE"

# Never in a package, whatever .pkgmeta says (matched on the path inside the package, folder by folder).
FORBIDDEN_DIRS = {"Tests", "docs", "tools", ".github", ".git", ".idea", ".vscode", ".claude", "__pycache__"}
FORBIDDEN_FILES = {".pkgmeta", ".gitignore", ".gitattributes", ".luarc.json", "local.ini"}
FORBIDDEN_SUFFIXES = (".md", ".pyc", ".ini", ".toml")

# The shared library (ADR 0012): an external of .pkgmeta at a tag. Its modules are loaded by embeds.xml, after what they
# need, and its folder ships with its own licence (MIT).
AZEROTHLIB = "Libs/AzerothLib"
AZEROTHLIB_MODULES = ("AzerothLib-Bus-1.0", "AzerothLib-Comm-1.0", "AzerothLib-Store-1.0", "AzerothLib-Timers-1.0")
AZEROTHLIB_NEEDS = ("Libs/Ace3/LibStub/LibStub.lua", "Libs/Ace3/AceComm-3.0/ChatThrottleLib.lua")

# The kit (ADR 0015): fetched, but neither loaded nor shipped. The step that loads it removes this, its uses and the
# `ignore:` entry of .pkgmeta.
KIT_HELD = "Libs/AzerothKit"


# --- .pkgmeta -----------------------------------------------------------------------------------------------------

def parse_pkgmeta(text):
    """{'package-as': str, 'move-folders': {src: dest}, 'ignore': [patterns], 'externals': {path: (url, tag)}}.
    A deliberately small YAML subset. As in the packager, a comment at the end of an `ignore` line is part of the value."""
    meta = {"package-as": None, "move-folders": {}, "ignore": [], "externals": fetch_libs.parse_externals(text)}
    phase = None
    for raw in text.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        if not line.startswith(" "):
            key, _, value = line.partition(":")
            phase = key.strip()
            if phase == "package-as":
                meta["package-as"] = value.strip()
            continue
        item = line.strip()
        if phase == "ignore" and item.startswith("- "):
            meta["ignore"].append(raw.strip()[2:].strip().strip('"').strip("'"))
        elif phase == "move-folders" and ":" in item:
            src, _, dest = item.partition(":")
            meta["move-folders"][src.strip()] = dest.strip()
    return meta


def ignored(path, patterns):
    """The packager's match_pattern: a bash glob against the repository-relative path, where * crosses folders.
    An ignore entry that names a folder ignores everything under it; one that does not exist as a file matches a file
    or a folder of that name."""
    for pattern in patterns:
        if fnmatch.fnmatchcase(path, pattern) or fnmatch.fnmatchcase(path, pattern + "/*"):
            return True
    return False


def tracked_files():
    out = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return [f for f in out.splitlines() if f and os.path.isfile(os.path.join(ROOT, f))]


# --- debug block (the packager's lua_filter) ----------------------------------------------------------------------

DEBUG_OPEN, DEBUG_CLOSE = "--@debug@", "--@end-debug@"


def packager_debug_filter(text):
    """What the packager does to a Lua file: `--@debug@` becomes `--[==[@debug@` and `--@end-debug@` becomes
    `--@end-debug@]==]`, which comments the block out."""
    return text.replace(DEBUG_OPEN, "--[==[@debug@").replace(DEBUG_CLOSE, DEBUG_CLOSE + "]==]")


def active_code(text):
    """The Lua text without long comments (--[==[ ... ]==]) and line comments (strings are not parsed; the check only
    looks for a DEV assignment)."""
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    return "\n".join(line.split("--", 1)[0] for line in text.splitlines())


DEV_TRUE = re.compile(r"\bDEV\s*=\s*true\b")


def check_dev_code(files, problems, filtered):
    """files: {package path: text of a .lua file}. filtered: True when the packager already ran (a zip)."""
    for path, text in sorted(files.items()):
        if filtered:
            if DEBUG_OPEN in text:
                problems.append(f"{path}: still has an unprocessed {DEBUG_OPEN} marker")
            body = text
        else:
            if text.count(DEBUG_OPEN) != text.count(DEBUG_CLOSE):
                problems.append(f"{path}: {DEBUG_OPEN} and {DEBUG_CLOSE} do not pair up")
            body = packager_debug_filter(text)
        if DEV_TRUE.search(active_code(body)):
            problems.append(f"{path}: sets DEV = true outside a {DEBUG_OPEN} block, so a release would be a development build")


def check_config_block(config_text, problems):
    """Core/Config.lua is the one place that turns development mode on, and only between the debug markers."""
    if "Config.DEV = false" not in config_text:
        problems.append("Core/Config.lua: no 'Config.DEV = false' default")
    m = re.search(re.escape(DEBUG_OPEN) + r"(.*?)" + re.escape(DEBUG_CLOSE), config_text, re.S)
    if not m or not DEV_TRUE.search(m.group(1)):
        problems.append(f"Core/Config.lua: 'Config.DEV = true' must sit between {DEBUG_OPEN} and {DEBUG_CLOSE}")


def check_azerothlib(files, embeds, problems, zip_mode, externals=None):
    """embeds: the text of embeds.xml. externals: {path in the package: (url, tag)}, in source mode only."""
    loads = [inc.replace("\\", "/") for inc in
             re.findall(r'<(?:Script|Include)\s+file="([^"]+)"', re.sub(r"<!--.*?-->", "", embeds, flags=re.S))]
    for need in AZEROTHLIB_NEEDS:
        if need not in loads:
            problems.append(f"embeds.xml does not load {need}, which AzerothLib needs")
    for module in AZEROTHLIB_MODULES:
        xml = f"{AZEROTHLIB}/{module}/{module}.xml"
        if xml not in loads:
            problems.append(f"embeds.xml does not load {xml}")
        elif any(need in loads and loads.index(need) > loads.index(xml) for need in AZEROTHLIB_NEEDS):
            problems.append(f"embeds.xml loads {xml} before LibStub or ChatThrottleLib")
        if zip_mode:
            for path in (xml, xml[:-4] + ".lua"):
                if path not in files:
                    problems.append(f"{path} is not in the package")
    if zip_mode and f"{AZEROTHLIB}/LICENSE" not in files:
        problems.append(f"{AZEROTHLIB}/LICENSE (MIT) does not ship")
    if not zip_mode and AZEROTHLIB not in (externals or {}):
        problems.append(f".pkgmeta has no external for {AZEROTHLIB}")


# --- the common rules ---------------------------------------------------------------------------------------------

def forbidden_reason(path):
    """Why a path inside the package (below the addon folder) must not be there, or None."""
    parts = path.split("/")
    for part in parts[:-1]:
        if part in FORBIDDEN_DIRS:
            return f"development folder {part}/"
    name = parts[-1]
    if path == "CHANGELOG.md":
        return None   # the packager writes this file itself, from the git history; shipping it is wanted
    if name in FORBIDDEN_FILES or name.endswith(FORBIDDEN_SUFFIXES):
        return "development or documentation file"
    return None


def toc_info(toc_text):
    meta, listed = {}, []
    for line in toc_text.splitlines():
        m = re.match(r"^##\s*([\w-]+)\s*:\s*(.*)$", line)
        if m:
            meta[m.group(1)] = m.group(2).strip()
        elif line.strip() and not line.startswith("#"):
            listed.append(line.strip().replace("\\", "/"))
    return meta, listed


def check_contents(files, texts, problems, zip_mode, tag=None):
    """files: set of paths relative to the addon folder (FinlandDragonCreditPoints/ in the zip). texts: {path: str} for the
    text files that are checked (TOC, LICENSE, .lua, embeds.xml)."""
    toc_name = "FinlandDragonCreditPoints.toc"
    if toc_name not in files:
        problems.append(f"{toc_name} is not in the package")
        return
    for path in sorted(files):
        if path.startswith("Libs/"):
            continue   # the libraries come as their authors made them, minus what .pkgmeta ignores
        why = forbidden_reason(path)
        if why:
            problems.append(f"{path} would ship: {why}")

    # Licences.
    if "LICENSE" not in files:
        problems.append("LICENSE (the GPL-3.0 text) does not ship: do not ignore it in .pkgmeta")
    elif LICENSE_FIRST_LINE not in texts.get("LICENSE", LICENSE_FIRST_LINE):
        problems.append("LICENSE is not the GPL text")

    # The TOC and what it loads.
    meta, listed = toc_info(texts.get(toc_name, ""))
    version = meta.get("Version", "")
    if zip_mode:
        if not version or "@" in version:
            problems.append(f"the TOC version is {version!r}: the packager did not fill it in")
        elif tag and version != tag:
            problems.append(f"the TOC version is {version!r} but the tag is {tag!r}")
    elif version != "@project-version@":
        problems.append(f"the TOC version is {version!r}: it must stay '## Version: @project-version@'")
    project_id = meta.get("X-Curse-Project-ID")
    if project_id is not None and not project_id.isdigit():
        problems.append(f"## X-Curse-Project-ID is {project_id!r}: it must be the number of the CurseForge project")
    for rel in listed:
        if rel not in files:
            problems.append(f"the TOC loads {rel} but it is not in the package")
    loaded = set(listed)
    for rel in listed:
        if rel.lower().endswith(".xml") and rel in texts:
            base = os.path.dirname(rel)
            for _kind, inc in re.findall(r'<(Script|Include)\s+file="([^"]+)"', texts[rel]):
                target = os.path.normpath(os.path.join(base, inc.replace("\\", "/"))).replace("\\", "/")
                loaded.add(target)
                if target not in files and (zip_mode or not target.startswith("Libs/")):   # sources: Libs/ is fetched
                    problems.append(f"{rel} loads {inc} but it is not in the package")
    # Every TOC, the one with the client's suffix too: the game may read either.
    for path, text in sorted(texts.items()):
        if path.endswith(".toc"):
            loaded.update(toc_info(text)[1])
    kit = KIT_HELD.lower() + "/"
    if any(rel.lower().startswith(kit) for rel in loaded):
        problems.append(f"the game would load {KIT_HELD}, which is held back from the package (KIT_HELD, ADR 0015)")
    if any(rel.lower().startswith(kit) for rel in files):
        problems.append(f"{KIT_HELD} would ship while nothing loads it: keep it in `ignore` of .pkgmeta (KIT_HELD, ADR 0015)")
    for path in sorted(files):
        if path.endswith(".lua") and not path.startswith("Libs/") and path not in loaded:
            problems.append(f"{path} ships but nothing loads it (not in the TOC)")
    if zip_mode and not any(f.startswith("Libs/Ace3/") for f in files):
        problems.append("Libs/Ace3 is not in the package: the externals of .pkgmeta were not embedded")

    # Development code.
    lua = {p: t for p, t in texts.items() if p.endswith(".lua") and not p.startswith("Libs/")}
    check_dev_code(lua, problems, filtered=zip_mode)
    if not zip_mode and "Core/Config.lua" in texts:
        check_config_block(texts["Core/Config.lua"], problems)


# --- source mode --------------------------------------------------------------------------------------------------

def simulate(meta, tracked):
    """Paths relative to the addon folder that the packager would ship, and the externals it would add."""
    package = meta["package-as"]
    moves = meta["move-folders"]
    shipped = {}
    for path in tracked:
        if any(part.startswith(".") for part in path.split("/")):
            continue   # dotfiles and dot-folders are pruned
        if ignored(path, meta["ignore"]):
            continue
        shipped[path] = path
    # The repository root is the package, then each move-folders entry merges into its destination.
    result = {}
    for path in shipped:
        inside = package + "/" + path
        for src, dest in moves.items():
            prefix = src + "/"   # move-folders paths start at the release folder, where the package folder sits
            if inside.startswith(prefix):
                inside = dest + "/" + inside[len(prefix):]
                break
        result[inside] = path
    return package, result


def shipped_externals(meta):
    """{path in the package: (url, tag)} of the externals that ship. The packager matches `ignore:` against the files of an
    external too, by their path before move-folders."""
    result = {}
    for path, pinned in meta["externals"].items():
        if ignored(path, meta["ignore"]):
            continue
        inside = meta["package-as"] + "/" + path
        for src, dest in meta["move-folders"].items():
            if inside.startswith(src + "/"):
                inside = dest + "/" + inside[len(src) + 1:]
                break
        result[inside] = pinned
    return result


def check_ignore_entries(patterns, problems):
    for pattern in patterns:
        if pattern.endswith("/") or "#" in pattern:
            problems.append(f".pkgmeta: the `ignore` entry {pattern!r} leaves nothing out: no slash and no comment at its end")


def check_source():
    problems = []
    with open(PKGMETA, encoding="utf-8") as f:
        meta = parse_pkgmeta(f.read())
    if not meta["package-as"]:
        problems.append(".pkgmeta: no package-as")
        return problems, {}
    check_ignore_entries(meta["ignore"], problems)
    package, result = simulate(meta, tracked_files())
    prefix = package + "/"
    files, texts, origin = set(), {}, {}
    for inside, path in result.items():
        if not inside.startswith(prefix):
            problems.append(f"{path} would ship outside the folder {package}/: {inside}")
            continue
        rel = inside[len(prefix):]
        files.add(rel)
        origin[rel] = path
        if rel in ("LICENSE", "Core/Config.lua") or rel.endswith((".lua", ".xml", ".toc")):
            with open(os.path.join(ROOT, *path.split("/")), encoding="utf-8", newline="") as f:
                texts[rel] = f.read()
    # Externals are fetched into Libs/ by the packager (tools/kit.py fetch puts them in the same place for development).
    externals = {dest[len(prefix):]: pinned for dest, pinned in shipped_externals(meta).items() if dest.startswith(prefix)}
    files.update(path + "/" for path in externals)
    # The folder of the kit stays in the list when it ships: that is what the rule looks for.
    files_for_rules = {f for f in files if not f.endswith("/") or f == KIT_HELD + "/"}
    check_contents(files_for_rules, texts, problems, zip_mode=False)
    check_azerothlib(files_for_rules, texts.get("embeds.xml", ""), problems, zip_mode=False, externals=externals)
    left_out = [path for path in meta["externals"] if ignored(path, meta["ignore"])]
    return problems, {"files": sorted(files), "externals": meta["externals"], "left_out": left_out}


# --- zip mode -----------------------------------------------------------------------------------------------------

def read_zip(zf):
    """(files, texts) of a package zip, paths relative to its single top folder; problems for anything else."""
    problems = []
    names = [n for n in zf.namelist() if not n.endswith("/")]
    tops = {n.split("/", 1)[0] for n in names}
    if len(tops) != 1:
        problems.append(f"the zip must have one top folder, it has: {sorted(tops)}")
        return problems, set(), {}
    top = tops.pop()
    files, texts = set(), {}
    for n in names:
        rel = n[len(top) + 1:]
        files.add(rel)
        if rel == "LICENSE" or rel.endswith((".lua", ".xml", ".toc")):
            texts[rel] = zf.read(n).decode("utf-8", errors="replace")
    if top != "FinlandDragonCreditPoints":
        problems.append(f"the top folder is {top!r}, it must be FinlandDragonCreditPoints (the addon folder name)")
    return problems, files, texts


def check_zip(path, tag=None):
    with zipfile.ZipFile(path) as zf:
        problems, files, texts = read_zip(zf)
        if files:
            check_contents(files, texts, problems, zip_mode=True, tag=tag)
            check_azerothlib(files, texts.get("embeds.xml", ""), problems, zip_mode=True)
        total = sum(i.file_size for i in zf.infolist())
    return problems, {"files": sorted(files), "bytes": total}


# --- self-test (called by check_docs.py) --------------------------------------------------------------------------

def _zip(files):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        for name, text in files.items():
            zf.writestr(name, text)
    buf.seek(0)
    return zipfile.ZipFile(buf)


GOOD = {
    "FinlandDragonCreditPoints/FinlandDragonCreditPoints.toc": "## Version: v1.0.0\nembeds.xml\nCore\\Config.lua\n",
    "FinlandDragonCreditPoints/embeds.xml": "<Ui>" + "".join(
        '<Script file="%s"/>' % p.replace("/", "\\") for p in AZEROTHLIB_NEEDS) + "".join(
        '<Include file="Libs\\AzerothLib\\%s\\%s.xml"/>' % (m, m) for m in AZEROTHLIB_MODULES) + "</Ui>",
    **{"FinlandDragonCreditPoints/" + p: "-- lib\n" for p in AZEROTHLIB_NEEDS},
    **{f"FinlandDragonCreditPoints/{AZEROTHLIB}/{m}/{m}.{ext}": "" for m in AZEROTHLIB_MODULES for ext in ("lua", "xml")},
    f"FinlandDragonCreditPoints/{AZEROTHLIB}/LICENSE": "MIT License\n",
    "FinlandDragonCreditPoints/Core/Config.lua": "Config.DEV = false\n--[==[@debug@\nConfig.DEV = true\n--@end-debug@]==]\n",
    "FinlandDragonCreditPoints/LICENSE": "GNU GENERAL PUBLIC LICENSE\n",
}


def self_test(problems):
    """The zip rules must accept a good package and refuse each kind of bad one."""
    def run(files, tag=None):
        with _zip(files) as zf:
            found, names, texts = read_zip(zf)
            if names:
                check_contents(names, texts, found, zip_mode=True, tag=tag)
                check_azerothlib(names, texts.get("embeds.xml", ""), found, zip_mode=True)
            return found

    if run(GOOD, "v1.0.0"):
        problems.append(f"tools/check_package.py: the good test package was refused: {run(GOOD, 'v1.0.0')}")
    cases = {
        "a missing LICENSE": ({k: v for k, v in GOOD.items() if not k.endswith("/LICENSE")}, "LICENSE"),
        "a Tests folder": ({**GOOD, "FinlandDragonCreditPoints/Tests/a.lua": ""}, "development folder Tests/"),
        "a Markdown file": ({**GOOD, "FinlandDragonCreditPoints/README.md": ""}, "documentation file"),
        "an unfilled version": ({**GOOD, "FinlandDragonCreditPoints/FinlandDragonCreditPoints.toc":
                                 GOOD["FinlandDragonCreditPoints/FinlandDragonCreditPoints.toc"].replace("v1.0.0", "@project-version@")},
                                "did not fill it in"),
        "development mode left on": ({**GOOD, "FinlandDragonCreditPoints/Core/Config.lua": "Config.DEV = true\n"}, "DEV = true"),
        "a Lua file nothing loads": ({**GOOD, "FinlandDragonCreditPoints/Extra.lua": ""}, "nothing loads it"),
        "a missing module of AzerothLib": ({k: v for k, v in GOOD.items() if not k.endswith("AzerothLib-Comm-1.0.lua")},
                                           "AzerothLib-Comm-1.0.lua is not in the package"),
        "a missing licence of AzerothLib": ({k: v for k, v in GOOD.items() if not k.endswith("AzerothLib/LICENSE")}, "(MIT)"),
        "a module loaded before ChatThrottleLib": ({**GOOD, "FinlandDragonCreditPoints/embeds.xml": GOOD[
            "FinlandDragonCreditPoints/embeds.xml"].replace("<Ui>", '<Ui><Include file="Libs\\AzerothLib\\AzerothLib-Comm-1.0'
                                                            '\\AzerothLib-Comm-1.0.xml"/>')}, "before LibStub"),
        "no Libs": ({k: v for k, v in GOOD.items() if "/Libs/" not in k}, "Libs"),
        "the kit": ({**GOOD, f"FinlandDragonCreditPoints/{KIT_HELD}/Kit.xml": ""}, "would ship while nothing loads it"),
        "embeds.xml loading the kit": ({**GOOD, "FinlandDragonCreditPoints/embeds.xml": GOOD[
            "FinlandDragonCreditPoints/embeds.xml"].replace("</Ui>", '<Include file="Libs\\AzerothKit\\Kit.xml"/></Ui>')},
            "would load Libs/AzerothKit"),
        "the second TOC loading the kit": ({**GOOD, "FinlandDragonCreditPoints/FinlandDragonCreditPoints_Camelot.toc":
                                            "Libs\\AzerothKit\\Kit.xml\n"}, "would load Libs/AzerothKit"),
        "the settings of the kit's tools": ({**GOOD, "FinlandDragonCreditPoints/kit.toml": ""}, "development or documentation file"),
    }
    for label, (files, expect) in cases.items():
        found = run(files, "v1.0.0")
        if not any(expect in p for p in found):
            problems.append(f"tools/check_package.py: {label} was not caught (got {found})")
    if not any("tag" in p for p in run(GOOD, "v2.0.0")):
        problems.append("tools/check_package.py: a TOC version that differs from the tag was not caught")
    # The packager's marker handling, on the real file shape.
    cfg = "Config.DEV = false\n--@debug@\nConfig.DEV = true\n--@end-debug@\nx = 1\n"
    probe = []
    check_dev_code({"Core/Config.lua": cfg}, probe, filtered=False)
    check_config_block(cfg, probe)
    if probe:
        problems.append(f"tools/check_package.py: a correct debug block was refused: {probe}")
    probe = []
    check_dev_code({"Core/Config.lua": "Config.DEV = true\n"}, probe, filtered=False)
    if not probe:
        problems.append("tools/check_package.py: DEV = true outside the debug block was not caught")
    # The kit is pinned and stays out; an entry the packager does not honour (a slash or a comment at its end) is caught.
    with open(PKGMETA, encoding="utf-8") as f:
        text = f.read()
    kit_path = f"FinlandDragonCreditPoints/{KIT_HELD}"
    meta = parse_pkgmeta(text)
    if kit_path not in meta["externals"]:
        problems.append(f".pkgmeta: {kit_path} is not one of the externals")
    if "kit.toml" in simulate(meta, ["kit.toml", "LICENSE"])[1].values():
        problems.append(".pkgmeta: kit.toml would ship")
    for entry, ships in ((kit_path, False), (f'"{kit_path}"', False), (kit_path + "/", True), (kit_path + "  # why", True),
                         ("docs", True)):
        changed = parse_pkgmeta(text.replace(f"  - {kit_path}\n", f"  - {entry}\n"))
        if (kit_path in shipped_externals(changed)) != ships:
            problems.append(f"tools/check_package.py: with the `ignore` entry {entry!r} the kit was read as "
                            f"{'left out' if ships else 'shipped'}")
        probe = []
        check_ignore_entries(changed["ignore"], probe)
        if bool(probe) != (entry.endswith("/") or "#" in entry):
            problems.append(f"tools/check_package.py: the `ignore` entry {entry!r} was judged wrongly: {probe}")


def check(problems):
    found, _ = check_source()
    problems.extend(f"package: {p}" for p in found)
    self_test(problems)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--zip", help="check a zip built by the packager instead of the sources")
    ap.add_argument("--tag", help="with --zip: the version tag the TOC must carry")
    ap.add_argument("--list", action="store_true", help="print the files of the package")
    args = ap.parse_args(argv)
    if args.zip:
        problems, info = check_zip(args.zip, args.tag)
        what = os.path.basename(args.zip)
    else:
        problems, info = check_source()
        self_test(problems)
        what = "the package as .pkgmeta describes it"
    if args.list:
        print(f"#### Package contents: {what}\n```")
        for f in info.get("files", []):
            print(f)
        for path, (url, tag) in info.get("externals", {}).items():
            out = " (fetched, left out of the package)" if path in info["left_out"] else ""
            print(f"(external) {path} <- {url} @ {tag}{out}")
        if "bytes" in info:
            print(f"{len(info['files'])} files, {info['bytes']:,} bytes unpacked")
        print("```")
    for p in problems:
        print(p)
    print(f"Package check of {what}: {len(problems)} problem(s).")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
