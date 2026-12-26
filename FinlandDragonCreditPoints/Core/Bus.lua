-- Bus: the addon's internal events (docs/ANALISI.md §8.1). Modules talk through the bus instead of calling each other.
-- The bus is AzerothLib-Bus-1.0 (Libs/AzerothLib, ADR 0012), with its own functions and no wrapper:
--   ns.Bus:On(event, fn, owner), fn(event, ...); ns.Bus:Off(event, fn); ns.Bus:OffOwner(owner [, event]); ns.Bus:Emit(event, ...)
-- A failing handler goes to the addon's log, not to the game's error window, and never stops the others. Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}

ns.Bus = LibStub("AzerothLib-Bus-1.0"):New(ADDON_NAME, {
	passEvent = true,
	quietErrors = true,
	onError = function(err, event)
		if ns.Log then ns.Log.warn("Bus", "HANDLER_ERROR", ns.Log.Plain(event), ns.Log.Plain(tostring(err):sub(1, 80))) end
	end,
})
ns.modules.Bus = ns.Bus
