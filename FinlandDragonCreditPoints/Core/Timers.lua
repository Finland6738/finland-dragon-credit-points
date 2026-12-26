-- Timers: AzerothLib-Timers-1.0 (Libs/AzerothLib, ADR 0012), with its own functions and no wrapper:
--   ns.Timers:After(seconds, fn [, key]), ns.Timers:Every(seconds, fn [, key]) -> a handle with :Cancel(), or nil when the
-- client has no timers (the caller must cope: no timer, no sending). The handle is a table of the library: the client's own
-- is a userdata on WoW Forever and is never looked at. Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}

ns.Timers = LibStub("AzerothLib-Timers-1.0"):New(ADDON_NAME)
ns.modules.Timers = ns.Timers
