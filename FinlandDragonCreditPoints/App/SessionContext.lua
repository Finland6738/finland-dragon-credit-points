-- SessionContext: what the loot session knows of the guild (docs/ANALISI.md §3.4, §4.1, §8.1, ADR 0017, M11-2). Lua 5.1, no
-- frames. Domain/SessionFSM.lua is pure and receives data: this module reads it from the ledger.
--
--   SX.Env(L, season)           the `env` of SessionFSM.Step: App/LedgerWriter.lua's ledger, gate and stamp, the council's
--                               members, the legendary pieces, `receivers`, a function that gives who the master looter
--                               chose tonight for the guild bank and to disenchant (App/NightReceivers.lua, M11-3), and
--                               `roster`, a function that gives SX.Roster when asked
--   SX.Roster(L, season, nights)   who may roll and with what, by character (a main of the season's pool, or an alt linked to
--                               one); nil without a ledger or a season:
--                                 main     = { [character] = the main that holds its credits and pays }
--                                 credits  = { [character] = the credits of its main }
--                                 nights   = { [character] = the nights its main played }   (only when `nights` is asked:
--                                            the metric "credits per night")
--                                 inactive = { [character] = true }   its main was set inactive: in the roster, does not roll
--                               Who is not in `main` is outside the roster. Read only: it is kept until the ledger changes
--   SX.MainOf(L, season, name)  the main that holds the credits of a character, or nil
--
-- With the rule members.mainOnly off an alt counts on its own: it is its own holder. The ledger stays the only source: an
-- officer's addition made on another client is known here as soon as the ledger sync brings its event.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}
local SX = {}
ns.SessionContext, ns.modules.SessionContext = SX, SX

local pairs = pairs

SX.cache = nil   -- { ledger, count, season, roster }

local function build(L, season)
	local state = ns.Roster.State(L, season)
	local credits = ns.Ledger.Credits(L, season)
	local out = { main = {}, credits = {}, inactive = {} }
	local function put(name, holder, m)
		out.main[name] = holder
		out.credits[name] = credits[holder] or 0
		out.inactive[name] = not ns.Roster.IsPlaying(m) or nil   -- an old main linked as an alt is read twice: as an alt it rolls
	end
	local mainOnly = ns.Rules.Current(L).members.mainOnly ~= false
	for name, m in pairs(state.members) do put(name, name, m) end
	for alt, main in pairs(state.alts) do
		if state.members[main] then put(alt, mainOnly and main or alt, state.members[main]) end
	end
	return out
end

function SX.Roster(L, season, nights)
	if not L or season == nil then return nil end
	local c, count = SX.cache, ns.Ledger.Count(L)
	if not c or c.ledger ~= L or c.count ~= count or c.season ~= season then
		c = { ledger = L, count = count, season = season, roster = build(L, season) }
		SX.cache = c
	end
	local roster = c.roster
	if nights and not roster.nights then
		local played = ns.Nights.Played(L, season)
		roster.nights = {}
		for name, holder in pairs(roster.main) do roster.nights[name] = played[holder] or 0 end
	end
	return roster
end

function SX.MainOf(L, season, name)
	local roster = SX.Roster(L, season)
	return roster and roster.main[name] or nil
end

-- The council's membership for the state machine's VOTE (App/CouncilService.lua: the rank or the explicit list, and
-- present in the raid); nil where the service is not loaded (every voter counts then).
local function isCouncil()
	local CS = ns.CouncilService
	if not CS then return nil end
	return function(name) return CS:IsMember(name) == true end
end

function SX.Env(L, season)
	local env = ns.LedgerWriter.SessionEnv(L)
	env.isCouncil = isCouncil()
	-- the chain pieces of the season's open legendary projects (M5-6), read only when a corpse is opened
	env.legendary = function() return L and ns.Legendary and ns.Legendary.Pieces(L, season) or nil end
	env.receivers = function() return ns.NightReceivers:Names() end
	env.roster = function(nights) return SX.Roster(L, season, nights) end
	return env
end

if ns.addon then ns.addon.SessionContext = SX end   -- also reachable from tests
