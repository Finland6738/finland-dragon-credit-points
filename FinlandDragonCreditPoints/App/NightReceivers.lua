-- NightReceivers: who receives tonight's items for the guild bank and those to disenchant (docs/ANALISI.md §3.8, M11-3). Lua
-- 5.1, no frames. The master looter chooses them in Loot > Session, before the first boss or during the night, among who is in
-- the raid; they need not be in the roster, because nobody pays. It is not a rule of the guild and not an event: each award
-- already names who received the item.
--
--   NR:Get(kind)           kind = "bank" | "disenchant". The name chosen for this night and "SET", or "AWAY" when that character
--                          is not in the raid (it counts as not set until it is back); nil when nobody is chosen
--   NR:Names()             { bank = name | nil, disenchant = name | nil }: only who is in the raid. What the loot session gets
--                          (App/SessionContext.lua)
--   NR:Choices(kind)       who can be chosen: { { name, last? } ... }, last time's choice first when it is in the raid
--   NR:Choose(kind, name)  sets it (name nil: nobody). true, or nil and "NOT_MASTER_LOOTER", "NOT_READY" or "NOT_IN_RAID"
--   NR:CanChoose()         is this client the master looter's, in a raid?
--
-- Saved with the guild's data (`tonight`), so a /reload keeps it: { [kind] = { name, set, at, night, ml } }. The name stays when
-- the night is over: it is what the next night's list offers first. A night is the official one of the ledger; a choice made
-- before it opens belongs to it, and one of a night just closed still counts for the items left to hand out. In any case it
-- lasts LASTS seconds, so it never reaches the next evening. Another master looter has their own client, and chooses again.
--
-- Bus events: "NIGHT_RECEIVERS_CHANGED"(kind) after a choice.
-- Not verified in the real client: the raid list at the moment somebody leaves.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}
local NR = {}
ns.NightReceivers, ns.modules.NightReceivers = NR, NR

local type, pairs, ipairs, sort = type, pairs, ipairs, table.sort

NR.KINDS = { "bank", "disenchant" }
NR.LASTS = 12 * 3600
NR.away = {}   -- { [kind] = the name the master looter was told is not in the raid }

local function SC() return ns.SessionController end
local function me() return ns.GuildRanks and ns.GuildRanks.Me() or nil end
local function now() return ns.Compat.ServerTime() end

-- The raid as it was last read; read now when it was not yet (right after a /reload). nil outside a raid.
local function raid()
	local r = ns.AddonCheck and ns.AddonCheck.raid
	if not (type(r) == "table" and r.inRaid) and ns.Group then r = ns.Group.Snapshot() end
	return type(r) == "table" and r.inRaid and r or nil
end

-- A row the client hides does not mean that the player left.
local function isHere(r, name)
	return r ~= nil and (r.members[name] ~= nil or r.complete == false)
end

local function saved(create)
	local store = SC():Store()
	if not store then return nil end
	if type(store.tonight) ~= "table" and create then store.tonight = {} end
	return type(store.tonight) == "table" and store.tonight or nil
end

local function record(kind)
	local all = saved()
	local rec = all and all[kind]
	return type(rec) == "table" and type(rec.name) == "string" and rec or nil
end

local function openNight()
	local L = SC():Ledger()
	local season = L and ns.Season.Current(L)
	local night = season and ns.Nights.Current(L, season.id)
	return night and night.id or nil
end

function NR:Get(kind)
	local rec = record(kind)
	if not rec or not rec.set or rec.ml ~= me() then return nil end
	if type(rec.at) ~= "number" or now() - rec.at >= NR.LASTS then return nil end
	local night = openNight()
	if night ~= nil then
		if rec.night == nil then rec.night = night end   -- chosen before this night was opened
		if rec.night ~= night then return nil end
	end
	return rec.name, isHere(raid(), rec.name) and "SET" or "AWAY"
end

function NR:Names()
	local out = {}
	for _, kind in ipairs(NR.KINDS) do
		local name, state = self:Get(kind)
		if state == "SET" then out[kind] = name end
	end
	return out
end

function NR:CanChoose()
	if not raid() or not SC():Store() then return false end
	return SC():IsHost() or ns.Compat.Loot.IsMasterLooter()
end

function NR:Choices(kind)
	local r, rec, out = raid(), record(kind), {}
	for name in pairs(r and r.members or {}) do out[#out + 1] = { name = name, last = rec ~= nil and rec.name == name or nil } end
	sort(out, function(a, b)
		if a.last ~= b.last then return a.last == true end
		return a.name < b.name
	end)
	return out
end

-- locale-key: ML_ERR_NOT_IN_RAID ML_ERR_NOT_MASTER_LOOTER
function NR:Choose(kind, name)
	if kind ~= "bank" and kind ~= "disenchant" then return nil, "UNKNOWN_INPUT" end
	if not self:CanChoose() then
		return nil, SC():Store() and "NOT_MASTER_LOOTER" or "NOT_READY"
	end
	if name ~= nil then
		if not raid().members[name] then return nil, "NOT_IN_RAID" end
		saved(true)[kind] = { name = name, set = true, at = now(), night = openNight(), ml = me() }
	else
		local rec = record(kind)
		if rec then rec.set = nil end
	end
	self.away[kind] = nil
	SC():Follow()
	if ns.Bus then ns.Bus:Emit("NIGHT_RECEIVERS_CHANGED", kind) end
	return true
end

-- The raid was read: the master looter is told once that the character they chose is not in it.
-- locale-key: ML_RECEIVER_LEFT_BANK ML_RECEIVER_LEFT_DISENCHANT
function NR:OnRaid()
	if not self:CanChoose() then return end
	for _, kind in ipairs(NR.KINDS) do
		local name, state = self:Get(kind)
		local away = state == "AWAY" and name or nil
		if away and self.away[kind] ~= away and ns.addon then
			ns.addon:Print(ns.L["ML_RECEIVER_LEFT_" .. kind:upper()]:format(ns.Names.Display(away)))
		end
		self.away[kind] = away
	end
end

if ns.Bus then
	ns.Bus:On("GROUP_SCANNED", function() NR:OnRaid() end, NR)   -- after App/AddonCheck.lua, which keeps the raid
end
if ns.addon then ns.addon.NightReceivers = NR end   -- also reachable from tests
