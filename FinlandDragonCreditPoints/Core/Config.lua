-- Config: SavedVariables, profiles, per-guild data, validation and schema migrations (docs/ANALISI.md §8.3, §10). Lua 5.1.
-- * FinlandDragonCreditPointsDB (AceDB): profiles hold the settings; db.global.guilds["<realm>/<guild>"] holds the data
--   of one guild (seasons, ledger, snapshots from later steps), so two guilds never mix.
-- * db.global.schema is the schema version. AzerothLib-Store-1.0 (Libs/AzerothLib, ADR 0013) opens the saved table and
--   migrates it, one version at a time, whole or not at all; AceDB works on what Store gives. A database written by a
--   newer addon, damaged, or whose migration failed opens read-only: every write is refused, and the table in use is a
--   copy, so the file stays as it was. Never touch the global by its name: work on Config.db.
-- * FinlandDragonCreditPointsCharDB: per-character data (window positions, personal choices).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}

local Config = {}
ns.Config, ns.modules.Config = Config, Config

local Log = ns.Log
local function log(level, code, ...) if Log then Log[level]("Config", code, ...) end end
local function plain(s) return Log and Log.Plain(s) or s end

-- Development mode: only the packager-stripped block below may turn it on (tools/check_package.py checks this).
Config.DEV = false
--@debug@
Config.DEV = true
--@end-debug@

Config.SCHEMA = 1   -- bump it together with a new entry in Config.migrations

-- migrations[n] upgrades a database from schema n-1 to n, in place; it raises to give up. It receives a copy of the whole
-- saved table before AceDB sees it (data.global, data.profiles): a value equal to its default is not there.
Config.migrations = {
	[1] = function(data)   -- the first schema: make sure the containers exist
		data.global = data.global or {}
		data.global.guilds = data.global.guilds or {}
	end,
}

Config.defaults = {
	-- the schema number is not a default: AceDB takes out at the logout what is equal to one
	global = { guilds = {}, language = "auto" },   -- language: personal, "auto" = the client's (needs /reload)
	profile = {
		guildLanguage = "enUS",   -- language of the texts sent to everyone (M1-5)
		rollSeconds = 30,
		debug = false,
		theme = "nebula",       -- "nebula" | "aurora" | "drago" (UI/Theme.lua)
		fontSource = "addon",   -- "addon" (Media/Fonts) | "game" (the game's fonts)
		effects = true,         -- glows and shadows
		animations = true,      -- transitions of 120-320 ms
		sounds = true,          -- the chime when a loot popup appears (M7-2)
		minimap = { hide = false },   -- LibDBIcon keeps its position here
	},
}

-- Validators of profile settings: type plus optional min / max / values.
Config.validators = {
	guildLanguage = { type = "string", check = function(v) return ns.Locale == nil or ns.Locale.Has(v) end },
	rollSeconds = { type = "number", min = 5, max = 300 },
	debug = { type = "boolean" },
	theme = { type = "string", check = function(v) return ns.Theme == nil or ns.Theme.Has(v) end },
	fontSource = { type = "string", values = { addon = true, game = true } },
	effects = { type = "boolean" },
	animations = { type = "boolean" },
	sounds = { type = "boolean" },
}

-- Opens the saved table with Store and logs what happened. Returns the store.
local function openSaved()
	local store = LibStub("AzerothLib-Store-1.0"):Open("FinlandDragonCreditPointsDB",
		{ schema = Config.SCHEMA, field = "global.schema", steps = Config.migrations })
	if store.readOnly == "newer" then
		log("warn", "SCHEMA_NEWER", store.found, Config.SCHEMA)
	elseif store.readOnly == "failed" then
		-- only where it stopped ("step 2", "result"): the rest may name a guild or a player, and the error of a step went
		-- to the game's error handler
		local why = store.why:match("^step %d+") or store.why:match("^%a+")
		log("error", "MIGRATION_FAILED", Config.SCHEMA, plain(why))
	elseif store.readOnly then
		log("error", "SCHEMA_DAMAGED", Config.SCHEMA)
	elseif not store.fresh and store.found ~= Config.SCHEMA then
		log("info", "MIGRATED", Config.SCHEMA)
	end
	return store
end

-- The guild key "<realm>/<guild>", or nil when the player has no guild (or the game does not say which one yet).
-- Nothing saved is ever moved, merged or deleted here: this only chooses the key under which the guild's data is.
Config.NO_REALM = ns.Compat and ns.Compat.NO_REALM or "Forever"   -- the realm of the key on a client without realms (WoW Forever), as in Azeroth Accord
Config.inWorld = false        -- PLAYER_ENTERING_WORLD was seen: a realm still missing is not a late answer of the login

-- The realm and the guild of a key; nil for anything else.
local function splitKey(key)
	if type(key) ~= "string" then return nil end
	return key:match("^([^/]*)/(.+)$")
end

local function savedGuilds()
	return Config.db and Config.db.global.guilds or {}
end

local function hasData(key)
	local data = savedGuilds()[key]
	return type(data) == "table" and next(data) ~= nil
end

-- The saved keys with data of the guild called `guild` whose realm passes `test`, sorted.
local function savedKeys(guild, test)
	local keys = {}
	for key in pairs(savedGuilds()) do
		local realm, name = splitKey(key)
		if name == guild and test(realm) and hasData(key) then keys[#keys + 1] = key end
	end
	table.sort(keys)
	return keys
end

-- The key of `guild` on a client that gives no realm at all.
local function keyWithoutRealm(guild)
	local _, current = splitKey(Config.guildKey)
	if current == guild then return Config.guildKey end   -- the realm is missing for a moment
	if not Config.inWorld then return nil end
	local key = Config.NO_REALM .. "/" .. guild
	if hasData(key) then return key end
	local others = savedKeys(guild, function() return true end)
	return #others == 1 and others[1] or key   -- saved while the client gave a realm; with more than one nothing is guessed
end

function Config.ComputeGuildKey()
	local Compat = ns.Compat
	if not Compat or not Compat.Guild.InGuild() then return nil end
	local guild = Compat.Guild.GuildName()
	if not guild then return Config.guildKey end   -- still in a guild, its name is missing for a moment
	local realm, raw = Compat.Guild.GuildRealm()
	realm = realm or Compat.Player.Realm()
	if not realm then return keyWithoutRealm(guild) end
	-- 1.0.4 wrote the guild's realm as the client gives it ("Quel'Thalas"): data under that key stays there, and so does
	-- data that another character of the account saved under another spelling of the same realm.
	local before, key = (raw or realm) .. "/" .. guild, realm .. "/" .. guild
	if hasData(before) then return before end
	if hasData(key) then return key end
	return savedKeys(guild, function(r) return Compat.NormalizeRealm(r) == realm end)[1] or key
end

function Config:Setup()
	if self.db then return self.db end
	local store = openSaved()
	self.readOnly = store.readOnly ~= nil
	self.db = LibStub("AceDB-3.0"):New(store.data, Config.defaults, true)   -- the table, not the name: it may be a copy
	if ns.Locale then ns.Locale.SetActive(self:GetLanguage() ~= "auto" and self:GetLanguage() or nil) end
	FinlandDragonCreditPointsCharDB = FinlandDragonCreditPointsCharDB or {}
	self.char = FinlandDragonCreditPointsCharDB
	self:UpdateGuildKey()
	self.db.RegisterCallback(self, "OnProfileChanged", function() ns.Bus:Emit("CONFIG_PROFILE_CHANGED") end)
	self.db.RegisterCallback(self, "OnProfileCopied", function() ns.Bus:Emit("CONFIG_PROFILE_CHANGED") end)
	self.db.RegisterCallback(self, "OnProfileReset", function() ns.Bus:Emit("CONFIG_PROFILE_CHANGED") end)
	return self.db
end

-- The personal language: "auto" or a registered code. It is applied once per session, at Setup (so a change needs /reload).
function Config:GetLanguage()
	local code = self.db and self.db.global.language
	if code ~= "auto" and not (ns.Locale and ns.Locale.Has(code)) then return "auto" end
	return code
end

function Config:SetLanguage(code)
	if not self.db then return false, "NOT_READY" end
	if self.readOnly then return false, "READ_ONLY" end
	if type(code) ~= "string" then return false, "BAD_TYPE" end
	if code:lower() == "auto" then code = "auto"
	else
		local found
		for _, lang in ipairs(ns.Locale and ns.Locale.Languages() or {}) do
			if lang.code:lower() == code:lower() then found = lang.code end   -- "itit" is accepted
		end
		if not found then return false, "BAD_VALUE" end
		code = found
	end
	self.db.global.language = code
	return true
end

function Config:IsReadOnly() return self.readOnly == true end

-- The current guild key; recomputed by UpdateGuildKey when the guild changes.
function Config:GuildKey() return self.guildKey end

function Config:UpdateGuildKey()
	local key = Config.ComputeGuildKey()
	if key ~= self.guildKey then
		self.guildKey = key
		if ns.Bus then ns.Bus:Emit("GUILD_KEY_CHANGED", key) end
		return true
	end
	return false
end

-- The data table of one guild (default: the current one), created on first use; nil without a guild, with the
-- database read-only and the guild not yet known (nothing may be created then).
function Config:GuildData(key)
	key = key or self.guildKey
	if not key or not self.db then return nil end
	local guilds = self.db.global.guilds
	if not guilds[key] then
		if self.readOnly then return nil end
		guilds[key] = {}
	end
	return guilds[key]
end

-- Validation of one setting: ok, error code.
function Config.Validate(name, value)
	local v = Config.validators[name]
	if not v then return false, "UNKNOWN_SETTING" end
	if type(value) ~= v.type then return false, "BAD_TYPE" end
	if v.type == "number" then
		if value ~= value or value == math.huge or value == -math.huge then return false, "BAD_VALUE" end
		if (v.min and value < v.min) or (v.max and value > v.max) then return false, "OUT_OF_RANGE" end
	end
	if v.values and not v.values[value] then return false, "BAD_VALUE" end
	if v.check and not v.check(value) then return false, "BAD_VALUE" end
	return true
end

function Config:Get(name)
	if not self.db then return Config.defaults.profile[name] end
	return self.db.profile[name]
end

function Config:Set(name, value)
	if not self.db then return false, "NOT_READY" end
	if self.readOnly then return false, "READ_ONLY" end
	local ok, err = Config.Validate(name, value)
	if not ok then return false, err end
	local old = self.db.profile[name]
	self.db.profile[name] = value
	if old ~= value then ns.Bus:Emit("CONFIG_CHANGED", name, value, old) end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Profiles (AceDB, M7-3): named sets of the personal settings; the guild's rules are not here (they live in the ledger).

-- The profile names, the current one first, the others by name.
function Config:ProfileNames()
	if not self.db then return {} end
	return ns.Profiles.Sorted(self.db:GetProfiles(), self.db:GetCurrentProfile())
end

function Config:CurrentProfile()
	return self.db and self.db:GetCurrentProfile() or nil
end

function Config:HasProfile(name)
	if not self.db then return false end
	for _, n in ipairs(self.db:GetProfiles()) do
		if n == name then return true end
	end
	return false
end

local function profileGuard(self, name, mustExist)
	if not self.db then return false, "NOT_READY" end
	if self.readOnly then return false, "READ_ONLY" end
	if name ~= nil then
		local ok = ns.Profiles.ValidName(name)
		if not ok then return false, "BAD_NAME" end
		local exists = self:HasProfile(name)
		if mustExist and not exists then return false, "NO_PROFILE" end
		if mustExist == false and exists then return false, "EXISTS" end
	end
	return true
end

-- Switches to a profile that exists. Returns true, or false and a code ("NOT_READY", "READ_ONLY", "BAD_NAME", "NO_PROFILE").
function Config:SelectProfile(name)
	local ok, err = profileGuard(self, name, true)
	if not ok then return false, err end
	if name ~= self.db:GetCurrentProfile() then self.db:SetProfile(name) end
	return true
end

-- Creates a profile (the defaults) and switches to it. Codes as SelectProfile plus "EXISTS".
function Config:NewProfile(name)
	local ok, err = profileGuard(self, name, false)
	if not ok then return false, err end
	self.db:SetProfile(name)
	return true
end

-- Copies the settings of profile `from` into the current one (AceDB overwrites it). Returns true, or a code.
function Config:CopyProfile(from)
	local ok, err = profileGuard(self, from, true)
	if not ok then return false, err end
	if from == self.db:GetCurrentProfile() then return false, "SAME" end
	self.db:CopyProfile(from)
	return true
end

-- Deletes a profile that is not the current one. Returns true, or a code ("CURRENT" for the one in use).
function Config:DeleteProfile(name)
	local ok, err = profileGuard(self, name, true)
	if not ok then return false, err end
	if name == self.db:GetCurrentProfile() then return false, "CURRENT" end
	self.db:DeleteProfile(name, true)
	return true
end

-- The current profile goes back to the defaults.
function Config:ResetProfile()
	local ok, err = profileGuard(self)
	if not ok then return false, err end
	self.db:ResetProfile()
	return true
end

local FDCP = ns.addon
if FDCP then
	FDCP.Config = Config
	FDCP.Log, FDCP.Bus, FDCP.Timers = ns.Log, ns.Bus, ns.Timers
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_GUILD_UPDATE")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("GUILD_ROSTER_UPDATE")
	frame:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_ENTERING_WORLD" then Config.inWorld = true end
		if Config.db then Config:UpdateGuildKey() end
	end)
end
