"""The libraries pinned in .pkgmeta: their list, and the command that fetches them (ADR 0015).

It downloads nothing itself: `tools/kit.py fetch` is the one fetcher, for the libraries and for azeroth-kit, because two
of them would each delete what the other put there. This file keeps the old command, which the tests, the checklists and the
manual name, and the list in the shape tools/check_package.py reads.
Usage: python -I -X utf8 tools/fetch_libs.py [--force]      (the same as tools/kit.py fetch [--force])
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # isolated mode (-I) leaves it out
import kit  # noqa: E402  (the copy of azeroth-kit, never edited here)


def parse_externals(text):
    """Returns {path: (url, tag)} from the `externals:` block, read by kit.py; ValueError when an entry is wrong."""
    try:
        return {e.target: (e.url, e.tag) for e in kit.parse_externals(text)}
    except kit.KitError as e:
        raise ValueError(str(e)) from None


if __name__ == "__main__":
    sys.exit(kit.main(["fetch", *sys.argv[1:]]))
