-- LedgerWriter: the one door through which this client writes the guild's ledger (docs/ANALISI.md §8.1, ADR 0016, M11-1).
-- Lua 5.1, no frames. The rules of each event stay in the domain; this module fills what every event needs and no caller may
-- choose: the author (the player), the time (the server's, never the client's uptime), the open season and the trust gate.
--
--   LW.Ready(L, permission)        may this client write now? L and the open season's id, or nil and a code ("NOT_READY",
--                                  "NO_SEASON", a permission code). LW.Ready(L, permission, true): no season asked, L alone
--   LW.<Write>(L, fields)          one per write of the domain (the table WRITES, and the joins below). `fields` are the
--                                  draft's own fields; the caller's table is not changed. Returns what the domain returns,
--                                  or nil and "NOT_READY" / "NO_SEASON"
--   LW.MemberRules(L)              the members section of the rules in force: how a late joiner starts. The joins use it, and
--                                  the preview of the roster reads it here, so the two never differ
--   LW.SessionEnv(L)               what the loot session needs to write its awards (Domain/SessionFSM.lua): ledger, gate and
--                                  `stamp(season)`, the time and the open night of an award
--
-- The ledger is always the caller's. A merge (officer sync, restore) is not a write: it takes what others wrote, through
-- PermissionService:Merge. The gate given here also refuses a time that is not a date ("ts"): an event is never changed, and
-- one stamped with the seconds since the client started belongs to no night. The check is not in Ledger.Append, which is
-- pure and takes the time it is given.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}
local LW = {}
ns.LedgerWriter, ns.modules.LedgerWriter = LW, LW

local type, pairs = type, pairs

LW.MIN_TIME = 1000000000   -- September 2001; a client's uptime would reach it after 31 years

local function PS() return ns.PermissionService end
local function serverTime() return ns.Compat.ServerTime() end
local function me() return ns.GuildRanks and ns.GuildRanks.Me() or nil end

local function gate()
	local trust = PS() and PS():Gate() or nil
	return { accept = function(L, e)
		if not (e.ts >= LW.MIN_TIME) then return false, "ts" end
		if trust then return trust.accept(L, e) end
		return true
	end }
end

function LW.Ready(L, permission, noSeason)
	if not L then return nil, "NOT_READY" end
	local season
	if not noSeason then
		season = ns.Season.Current(L)
		if not season then return nil, "NO_SEASON" end
	end
	if PS() then
		local ok, why = PS():Can(permission, nil, L)
		if not ok then return nil, why end
	end
	if not me() then return nil, "NOT_READY" end
	return L, season and season.id or nil
end

-- The draft of a write: the caller's fields, signed and stamped here. `open` = the event belongs to the open season.
local function draft(L, fields, open)
	local author = me()
	if not L or not author then return nil, "NOT_READY" end
	local d = {}
	for k, v in pairs(type(fields) == "table" and fields or {}) do d[k] = v end
	d.author, d.ts = author, serverTime()
	if open then
		local season = ns.Season.Current(L)
		if not season then return nil, "NO_SEASON" end
		d.season = season.id
	end
	return d
end

-- The writes of the form fn(L, draft, opts): { module, function, in the open season? }. Without the third the event is the
-- guild's, or takes the season of what it refers to, or `fields.season` names it (CompactSeason).
local WRITES = {
	ChangeRules       = { "Rules", "Change" },
	ChangePermissions = { "Permissions", "Change" },
	CloseSeason       = { "Season", "Close", true },
	SetSeasonBand     = { "Season", "SetBand", true },
	ChangeMember      = { "Roster", "Change", true },
	SetMemberStatus   = { "Roster", "SetStatus", true },
	UnlinkAlt         = { "Roster", "UnlinkAlt", true },
	OpenNight         = { "Nights", "Open", true },
	CloseNight        = { "Nights", "Close", true },
	SetLineup         = { "Nights", "SetLineup", true },
	RecordKill        = { "Nights", "Kill", true },
	ApplyAbsences     = { "Absence", "Apply", true },
	SetFirstKill      = { "Progress", "Set" },
	ClearFirstKill    = { "Progress", "Clear" },
	Void              = { "Council", "Void" },
	Adjust            = { "Council", "Adjust", true },
	PenalizeCheat     = { "Cheat", "Apply", true },
	OpenProject       = { "Legendary", "OpenProject", true },
	CloseProject      = { "Legendary", "Close" },
	RecordSale        = { "GuildBank", "RecordSale" },
	RecordRestore     = { "Backup", "RecordRestore" },
	CompactSeason     = { "Backup", "Compact" },
}

for name, w in pairs(WRITES) do
	LW[name] = function(L, fields)
		local d, why = draft(L, fields, w[3])
		if not d then return nil, why end
		return ns[w[1]][w[2]](L, d, gate())
	end
end

-- Opens a season: `fields.season` is the id of the new one.
function LW.OpenSeason(L, fields)
	local d, why = draft(L, fields)
	if not d then return nil, why end
	return ns.Season.Open(L, d, nil, gate())
end

---------------------------------------------------------------------------------------------------------------------
-- The ways into the pool: always with the guild's rule for late joiners

function LW.MemberRules(L) return ns.Rules.Current(L).members end

-- A player with a declaration (Roster.Join).
function LW.JoinMember(L, fields)
	local d, why = draft(L, fields, true)
	if not d then return nil, why end
	return ns.Roster.Join(L, d, LW.MemberRules(L), gate())
end

-- A player without a declaration, as "Add the raid group" does (Members.Join).
function LW.JoinUndeclared(L, fields)
	local d, why = draft(L, fields, true)
	if not d then return nil, why end
	return ns.Members.Join(L, d, LW.MemberRules(L), gate())
end

-- The request `id` of the inbox `R` (Roster.Approve): the event takes the request's season.
function LW.ApproveRequest(L, R, id, fields)
	local d, why = draft(L, fields)
	if not d then return nil, why end
	return ns.Roster.Approve(R, L, id, d, LW.MemberRules(L), gate())
end

-- A player changes main (Roster.ChangeMain): several events, all with the same time. Returns their list.
function LW.ChangeMain(L, fields)
	local d, why = draft(L, fields, true)
	if not d then return nil, why end
	return ns.Roster.ChangeMain(L, d, LW.MemberRules(L), gate())
end

---------------------------------------------------------------------------------------------------------------------
-- The loot session

function LW.SessionEnv(L)
	return {
		ledger = L, opts = gate(),
		stamp = function(season)
			local night = L and ns.Nights.Current(L, season)
			return serverTime(), night and night.id or nil
		end,
	}
end

if ns.addon then ns.addon.LedgerWriter = LW end   -- also reachable from tests
