-- Names: how the name of a player in the ledger is shown, and how it is given to other addons (ADR 0014). Lua 5.1, pure: it
-- looks only at the text, so it also works for a name that came from another client.
--
-- With realms a name is "Name-Realm", and a realm has no hyphen in it. Without realms (WoW Forever) it is
-- "Name-Surname-Forever", so the two hyphens tell one from the other. Core/Compat.lua makes the names.
--
--   Names.Display(name)   what a player reads: "Aurel" with a realm, "Aurel Bell" without realms ("?" without a name)
--   Names.Public(name)    what the public API gives: "Aurel-Realm" as it is, "Aurel Bell-Forever" without realms, the form
--                         Azeroth Accord looks up in its roster
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}
local Names = {}
ns.Names, ns.modules.Names = Names, Names

local type, tostring = type, tostring

Names.NO_REALM = "Forever"   -- the same as Compat.NO_REALM

-- The first name and the surname of a name without realms, nil for any other.
function Names.Split(name)
	if type(name) ~= "string" then return nil end
	local first, surname, last = name:match("^([^%-]+)%-([^%-]+)%-([^%-]+)$")
	if last ~= Names.NO_REALM then return nil end
	return first, surname
end

function Names.Display(name)
	if name == nil then return "?" end
	local first, surname = Names.Split(name)
	if first then return first .. " " .. surname end
	return (tostring(name):gsub("%-.*$", ""))
end

function Names.Public(name)
	local first, surname = Names.Split(name)
	if first then return first .. " " .. surname .. "-" .. Names.NO_REALM end
	return name
end

if ns.addon then ns.addon.Names = Names end   -- also reachable from tests
