-- Config, Log and Bus (M1-4): per-guild data, schema migrations, read-only on a newer schema, the ring buffer without
-- names and the internal event bus. Read the game's globals inside the tests: every test boots a fresh client.

local function config() return FDCP.Config end

describe("Bus", function()
	it("runs handlers in order and passes the arguments", function()
		local got = {}
		FDCP.Bus:On("T", function(ev, a, b) got[#got + 1] = ev .. a .. b end)
		FDCP.Bus:On("T", function() got[#got + 1] = "second" end)
		eq(FDCP.Bus:Emit("T", 1, 2), 2)
		deepEq(got, { "T12", "second" })
	end)

	it("a failing handler is logged and the others still run", function()
		local ran = false
		FDCP.Bus:On("T", function() error("boom") end)
		FDCP.Bus:On("T", function() ran = true end)
		eq(FDCP.Bus:Emit("T"), 1, "the one that raised is not counted")
		truthy(ran)
		eq(#Mock.errors, 0, "nothing goes to the game's error window")
		contains(table.concat(FDCP.Log.Lines(), "\n"), "HANDLER_ERROR")
	end)

	it("OffOwner removes by owner, for one event or all", function()
		local owner = {}
		FDCP.Bus:On("A", function() end, owner)
		FDCP.Bus:On("B", function() end, owner)
		eq(FDCP.Bus:OffOwner(owner, "A"), 1)
		eq(FDCP.Bus:OffOwner(owner), 1)
		eq(FDCP.Bus:Count("B"), 0)
	end)

	it("a handler may remove itself while the event runs", function()
		local n = 0
		local owner = {}
		FDCP.Bus:On("A", function() n = n + 1; FDCP.Bus:OffOwner(owner, "A") end, owner)
		FDCP.Bus:On("A", function() n = n + 10 end)
		FDCP.Bus:Emit("A"); FDCP.Bus:Emit("A")
		eq(n, 21)
	end)
end)

describe("Log", function()
	it("keeps the newest entries in a ring buffer", function()
		local Log = FDCP.Log
		Log.Clear()
		Log.SetLevel("debug")
		for i = 1, Log.CAPACITY + 5 do Log.debug("T", "X", i) end
		local e = Log.Entries()
		eq(#e, Log.CAPACITY)
		eq(e[1].args[1], 6)
		eq(e[#e].args[1], Log.CAPACITY + 5)
	end)

	it("drops entries below the level", function()
		local Log = FDCP.Log
		Log.Clear(); Log.SetLevel("warn")
		falsy(Log.info("T", "X"))
		truthy(Log.error("T", "X"))
		eq(#Log.Entries(), 1)
		falsy(Log.SetLevel("nonsense"))
	end)

	it("never prints a name: strings are hidden unless marked plain", function()
		local Log = FDCP.Log
		Log.Clear()
		Log.warn("T", "CODE", "Aurel-Stormrage", Log.Plain("READ_ONLY"), 7, true)
		local text = table.concat(Log.Lines(), "\n")
		contains(text, "CODE <text> READ_ONLY 7 true")
		falsy(text:find("Aurel", 1, true))
	end)
end)

describe("guild key", function()
	it("is <realm>/<guild>", function()
		Mock.guild.Set({ name = "Keepers" })
		config():UpdateGuildKey()
		eq(config():GuildKey(), FDCP.Compat.Player.Realm() .. "/Keepers")
	end)

	it("is nil without a guild", function()
		Mock.guild.Leave()
		config():UpdateGuildKey()
		isNil(config():GuildKey())
		isNil(config():GuildData())
	end)

	it("changes with the guild and tells the bus", function()
		local keys = {}
		FDCP.Bus:On("GUILD_KEY_CHANGED", function(_, k) keys[#keys + 1] = k end)
		Mock.guild.Set({ name = "One" }); config():UpdateGuildKey()
		Mock.guild.Set({ name = "Two" }); config():UpdateGuildKey()
		falsy(config():UpdateGuildKey(), "no change, no event")
		eq(#keys, 2)
		ne(keys[1], keys[2])
	end)
end)

-- F0.2: the key when the client gives no realm, another spelling of it, or no guild name for a moment.
local function key() return config():GuildKey() end
local function guilds() return FinlandDragonCreditPointsDB.global.guilds end

-- A client whose saved data holds `saved` ({ [key] = table }), in the guild "Keepers".
local function client(saved, player, guild)
	T.boot(function(M)
		FinlandDragonCreditPointsDB = { global = { schema = 1, guilds = saved or {} } }
	end)
	for k, v in pairs(player or {}) do Mock.player[k] = v end
	local g = { name = "Keepers" }
	for k, v in pairs(guild or {}) do g[k] = v end
	Mock.guild.Set(g)
	Mock.Reload()
end

local function saved(mark) return { ledger = { mark = mark } } end
local function mark(k) local d = guilds()[k]; return d and d.ledger and d.ledger.mark end
local function count() local n = 0; for _ in pairs(guilds()) do n = n + 1 end return n end

describe("guild key of a client without realms", function()
	it("is Forever/<guild>, and the data survives /reload", function()
		client(nil, { realm = "", surname = "Wintermane" })
		eq(key(), "Forever/Keepers")
		config():GuildData().season = "s1"
		Mock.Reload()
		eq(key(), "Forever/Keepers")
		eq(config():GuildData().season, "s1")
		eq(#Mock.errors, 0)
	end)

	it("the surname is never part of it", function()
		client(nil, { realm = "", surname = "Wintermane" })
		Mock.player.surname = "Oakheart"
		Mock.Reload()
		eq(key(), "Forever/Keepers")
	end)

	it("waits for PLAYER_ENTERING_WORLD: a realm that comes late never makes a second copy", function()
		client({ ["TestRealm/Keepers"] = saved("old") })
		Mock.player.realm = ""
		config().guildKey, config().inWorld = nil, false
		config():UpdateGuildKey()
		isNil(key())
		Mock.player.realm = "Test Realm"
		Mock.Fire("PLAYER_ENTERING_WORLD", true, false)
		eq(key(), "TestRealm/Keepers")
		eq(count(), 1)
	end)

	it("a realm missing for a moment does not change the key", function()
		client({ ["TestRealm/Keepers"] = saved("old"), ["Forever/Keepers"] = saved("other") })
		Mock.player.realm = ""
		falsy(config():UpdateGuildKey())
		eq(key(), "TestRealm/Keepers")
	end)

	it("finds what was saved while the client gave a realm; with two tables nothing is guessed", function()
		client({ ["TestRealm/Keepers"] = saved("old"), ["TestRealm/Others"] = saved("no") }, { realm = "" })
		eq(key(), "TestRealm/Keepers")
		eq(config():GuildData().ledger.mark, "old")
		client({ ["RealmA/Keepers"] = saved("a"), ["RealmB/Keepers"] = saved("b") }, { realm = "" })
		eq(key(), "Forever/Keepers")
		eq(mark("RealmA/Keepers"), "a"); eq(mark("RealmB/Keepers"), "b")
	end)

	it("runs for a while without an error and writes no event", function()
		client(nil, { realm = "", surname = "Wintermane" }, { members = { { name = "Aurel Oakheart", rank = 0 } }, myRank = 1 })
		Mock.Advance(120)
		eq(#Mock.errors, 0)
		local L = config():GuildData().ledger
		isNil(L and next(L.events or {}))
	end)
end)

describe("guild key: the spelling of the guild's realm", function()
	local SPELLINGS = { ["Argent Dawn"] = "ArgentDawn", ["Azjol-Nerub"] = "AzjolNerub", ["Quel'Thalas"] = "QuelThalas" }

	it("is normalized for a new guild, the same for every character", function()
		for raw, realm in pairs(SPELLINGS) do
			client(nil, nil, { realm = raw })
			eq(key(), realm .. "/Keepers")
			client(nil, { realm = raw })
			eq(key(), realm .. "/Keepers")
		end
	end)

	it("data 1.0.4 saved under the client's spelling is found where it is", function()
		for raw in pairs(SPELLINGS) do
			client({ [raw .. "/Keepers"] = saved("old") }, nil, { realm = raw })
			eq(key(), raw .. "/Keepers")
			eq(config():GuildData().ledger.mark, "old")
			eq(count(), 1)
		end
	end)

	it("a character of the guild's own realm finds the data of one from a connected realm, and the other way round", function()
		client({ ["Quel'Thalas/Keepers"] = saved("old") }, { realm = "Quel'Thalas" })
		eq(config():GuildData().ledger.mark, "old")
		eq(count(), 1)
		client({ ["QuelThalas/Keepers"] = saved("old") }, nil, { realm = "Quel'Thalas" })
		eq(config():GuildData().ledger.mark, "old")
		eq(count(), 1)
	end)

	it("with data under both, each character keeps the one it used in 1.0.4 and nothing is lost", function()
		local function both() return { ["Quel'Thalas/Keepers"] = saved("raw"), ["QuelThalas/Keepers"] = saved("norm") } end
		client(both(), nil, { realm = "Quel'Thalas" })
		eq(config():GuildData().ledger.mark, "raw")
		eq(mark("QuelThalas/Keepers"), "norm")
		client(both(), { realm = "Quel'Thalas" })
		eq(config():GuildData().ledger.mark, "norm")
		eq(mark("Quel'Thalas/Keepers"), "raw")
	end)

	it("every other key of 1.0.4 is the same: the player's realm, and a guild realm already normalized", function()
		client({ ["TestRealm/Keepers"] = saved("old"), ["ElseRealm/Keepers"] = saved("else") })
		eq(config():GuildData().ledger.mark, "old")
		client({ ["TestRealm/Keepers"] = saved("old"), ["ElseRealm/Keepers"] = saved("else") }, nil, { realm = "ElseRealm" })
		eq(config():GuildData().ledger.mark, "else")
		-- the same guild name on another realm is another guild
		client({ ["TestRealm/Keepers"] = saved("old") }, nil, { realm = "ElseRealm" })
		eq(key(), "ElseRealm/Keepers")
		-- GetNormalizedRealmName without an answer: GetRealmName, normalized
		client({ ["TestRealm/Keepers"] = saved("old") })
		GetNormalizedRealmName = nil
		config().guildKey = nil
		config():UpdateGuildKey()
		eq(key(), "TestRealm/Keepers")
	end)

	it("a read-only database finds its data under the old spelling and writes nothing", function()
		client()
		FinlandDragonCreditPointsDB = { global = { schema = config().SCHEMA + 1, guilds = { ["Quel'Thalas/Keepers"] = saved("old") } } }
		Mock.guild.Set({ name = "Keepers", realm = "Quel'Thalas" })
		Mock.Reload()
		truthy(config():IsReadOnly())
		eq(config():GuildData().ledger.mark, "old")
		Mock.guild.Set({ name = "Fresh", realm = "Quel'Thalas" })
		isNil(config():GuildData())
		eq(count(), 1)
	end)
end)

describe("guild name missing for a moment", function()
	local function changes()
		local seen = {}
		FDCP.Bus:On("GUILD_KEY_CHANGED", function(_, k) seen[#seen + 1] = k or "nil" end)
		return seen
	end

	it("while in the guild it does not change the key", function()
		client()
		local seen = changes()
		Mock.guild.nameLate = true
		Mock.Fire("GUILD_ROSTER_UPDATE", false)
		eq(key(), "TestRealm/Keepers")
		Mock.guild.nameLate = nil
		Mock.Fire("GUILD_ROSTER_UPDATE", false)
		eq(key(), "TestRealm/Keepers")
		eq(#seen, 0)
	end)

	it("at login the key waits for the name and changes once", function()
		client({ ["TestRealm/Keepers"] = saved("old") })
		Mock.guild.nameLate = true
		Mock.Reload()
		isNil(key())
		local seen = changes()
		Mock.guild.nameLate = nil
		Mock.Fire("GUILD_ROSTER_UPDATE", false)
		deepEq(seen, { "TestRealm/Keepers" })
		eq(config():GuildData().ledger.mark, "old")
		eq(count(), 1)
	end)

	it("leaving the guild clears the key, also while the name is missing", function()
		client()
		Mock.guild.Leave()
		isNil(key())
		Mock.guild.Set({ name = "Keepers" })
		Mock.guild.nameLate = true
		Mock.guild.Leave()
		isNil(key())
	end)
end)

describe("guild name from the guild's community (WoW Forever)", function()
	local function forever(saved)
		client(saved, { realm = "", surname = "Wintermane" })
		Mock.guild.nameLate = true
		Mock.Reload()
	end

	it("gives the key when GetGuildInfo gives no name, and the data is the same once it does", function()
		forever()
		eq(key(), "Forever/Keepers")
		config():GuildData().season = "s1"
		Mock.guild.nameLate = nil
		Mock.Reload()
		eq(key(), "Forever/Keepers")
		eq(config():GuildData().season, "s1")
		eq(count(), 1)
	end)

	it("a community that comes late: the key follows at the next roster event", function()
		client(nil, { realm = "" })
		Mock.guild.nameLate = true
		Mock.Reload()
		local real = C_Club.GetGuildClubId
		config().guildKey = nil
		C_Club.GetGuildClubId = function() return nil end
		config():UpdateGuildKey()
		isNil(key())
		C_Club.GetGuildClubId = real
		Mock.Fire("GUILD_ROSTER_UPDATE", false)
		eq(key(), "Forever/Keepers")
	end)

	it("GetGuildInfo comes first, and without a guild the community is not asked", function()
		client(nil, { realm = "" })
		Mock.club.name = "Oldname"
		eq(FDCP.Compat.Guild.GuildName(), "Keepers")
		Mock.guild.Leave()
		C_Club.GetGuildClubId = function() error("asked") end
		isNil(FDCP.Compat.Guild.GuildName())
		isNil(key())
	end)

	it("with a realm it is not asked: the guild's own realm would be missing from the key", function()
		client({ ["ElseRealm/Keepers"] = saved("old") }, nil, { realm = "ElseRealm" })
		Mock.guild.nameLate = true
		Mock.Reload()
		isNil(key())
		Mock.guild.nameLate = nil
		Mock.Fire("GUILD_ROSTER_UPDATE", false)
		eq(config():GuildData().ledger.mark, "old")
		eq(count(), 1)
	end)

	it("a client without C_Club, or with an empty or failing answer, has no key and no error", function()
		for _, fake in ipairs({ false, { GetGuildClubId = function() return 1 end, GetClubInfo = function() return nil end },
			{ GetGuildClubId = function() return 1 end, GetClubInfo = function() return { name = "" } end },
			{ GetGuildClubId = function() error("no") end } }) do
			forever()
			C_Club = fake or nil
			config().guildKey = nil
			config():UpdateGuildKey()
			isNil(key())
			eq(#Mock.errors, 0)
		end
	end)
end)

describe("per-guild data", function()
	it("two guilds never share a table, and the data survives /reload", function()
		Mock.guild.Set({ name = "One" }); config():UpdateGuildKey()
		config():GuildData().season = "s1"
		Mock.guild.Set({ name = "Two" }); config():UpdateGuildKey()
		isNil(config():GuildData().season)
		config():GuildData().season = "s2"
		Mock.Reload()
		eq(config():GuildKey(), FDCP.Compat.Player.Realm() .. "/Two")
		eq(config():GuildData().season, "s2")
		eq(config():GuildData(FDCP.Compat.Player.Realm() .. "/One").season, "s1")
	end)
end)

describe("settings", function()
	it("has defaults and keeps a valid change across /reload", function()
		eq(config():Get("rollSeconds"), 30)
		truthy(config():Set("rollSeconds", 45))
		Mock.Reload()
		eq(config():Get("rollSeconds"), 45)
	end)

	it("rejects unknown names, wrong types and out-of-range values", function()
		local ok, err = config():Set("nope", 1); falsy(ok); eq(err, "UNKNOWN_SETTING")
		ok, err = config():Set("rollSeconds", "x"); falsy(ok); eq(err, "BAD_TYPE")
		ok, err = config():Set("rollSeconds", 1); falsy(ok); eq(err, "OUT_OF_RANGE")
		ok, err = config():Set("rollSeconds", 0 / 0); falsy(ok); eq(err, "BAD_VALUE")
		ok, err = config():Set("guildLanguage", "xxXX"); falsy(ok); eq(err, "BAD_VALUE")
		eq(config():Get("rollSeconds"), 30)
	end)

	it("announces a change on the bus", function()
		local seen
		FDCP.Bus:On("CONFIG_CHANGED", function(_, n, v, o) seen = { n, v, o } end)
		config():Set("debug", true)
		deepEq(seen, { "debug", true, false })
	end)
end)

describe("schema", function()
	it("a new database is stamped with the current schema", function()
		eq(FinlandDragonCreditPointsDB.global.schema, config().SCHEMA)
		falsy(config():IsReadOnly())
	end)

	it("an old database (schema 0 data) is migrated at load", function()
		FinlandDragonCreditPointsDB = { global = { schema = 0, guilds = { ["R/G"] = { kept = 1 } } } }
		Mock.Reload()
		eq(FinlandDragonCreditPointsDB.global.schema, config().SCHEMA)
		eq(config():GuildData("R/G").kept, 1)
	end)

	it("a newer schema opens read-only and nothing is written", function()
		local newer = config().SCHEMA + 1
		FinlandDragonCreditPointsDB = { global = { schema = newer, guilds = { ["R/G"] = { kept = 1 } } } }
		Mock.Reload()
		truthy(config():IsReadOnly())
		local ok, err = config():Set("rollSeconds", 40)
		falsy(ok); eq(err, "READ_ONLY")
		Mock.guild.Set({ name = "Fresh" }); config():UpdateGuildKey()
		isNil(config():GuildData(), "no new guild table in a read-only database")
		eq(config():GuildData("R/G").kept, 1, "existing data stays readable")
		Mock.Reload()
		eq(FinlandDragonCreditPointsDB.global.schema, newer, "the version is not lowered")
		contains(table.concat(FDCP.Log.Lines(), "\n"), "SCHEMA_NEWER")
	end)
end)

-- AzerothLib-Store under AceDB (ADR 0013). A login here is T.boot with a saved table, the end of a session is /reload.
local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end

local function openWith(db) T.boot(function() FinlandDragonCreditPointsDB = copy(db) end) end
-- The number in the text written at the last logout: after the login Store would have put a missing one back.
local function writtenNumber()
	return assert(loadstring("return " .. Mock.savedText.FinlandDragonCreditPointsDB))().global.schema
end
local function logText() return table.concat(FDCP.Log.Lines(), "\n") end

-- What 1.0.5 leaves in the file: the number, two profiles without the values equal to a default, a guild with its ledger.
local function file105()
	return {
		global = { schema = 1, language = "itIT", guilds = { ["TestRealm/Keepers"] = {
			season = "s1", ledger = { schema = 1, events = { { id = "a:1", author = "a", seq = 1, payload = { credits = 100 } } } } } } },
		profiles = { Default = { rollSeconds = 45, minimap = { hide = true } }, Raid = { theme = "aurora" } },
		profileKeys = { ["Aurel - TestRealm"] = "Raid" },
	}
end

-- A session that tries to write everywhere: the settings, the language, the profiles, a new guild, and the tables themselves.
local function writeEverywhere()
	local c = config()
	c:Set("rollSeconds", 77); c:SetLanguage("enUS"); c:NewProfile("New"); c:ResetProfile()
	Mock.guild.Set({ name = "Fresh" }); c:UpdateGuildKey(); c:GuildData()
	c.db.global.language = "enUS"
	c.db.global.guilds["R/G"] = { made = 1 }
	c.db.profile.rollSeconds = 99
	c.db.profile.minimap.minimapPos = 12
end

describe("saved data: the file does not change its shape", function()
	it("a file of 1.0.5 opens with everything in it, and stays writable", function()
		openWith(file105())
		falsy(config():IsReadOnly())
		eq(config():GetLanguage(), "itIT")
		eq(config().db.profiles.Default.rollSeconds, 45)
		eq(config().db.profiles.Raid.theme, "aurora")
		deepEq(config():GuildData("TestRealm/Keepers"), file105().global.guilds["TestRealm/Keepers"])
		truthy(config():SelectProfile("Raid"))
		eq(config():Get("theme"), "aurora")
		truthy(config():Set("rollSeconds", 50))
		Mock.Reload()
		eq(config():Get("rollSeconds"), 50)
		eq(FinlandDragonCreditPointsDB.global.schema, 1)
		isNil(FinlandDragonCreditPointsDB.setAside)
		eq(#Mock.errors, 0)
	end)

	it("it is not migrated again, and the saved table itself is in use", function()
		openWith(file105())
		falsy(logText():find("MIGRAT", 1, true))
		eq(config().db.sv, FinlandDragonCreditPointsDB)
	end)

	it("the number stays in the file with every setting at its default", function()
		for _ = 1, 3 do
			eq(FinlandDragonCreditPointsDB.global.schema, 1)
			falsy(config():IsReadOnly())
			FDCP.Config.db.global.language = "auto"
			Mock.Reload()
			eq(writtenNumber(), 1)
		end
		isNil(FDCP.Config.defaults.global.schema, "never a default: AceDB would take it out")
	end)

	it("the number survives a new, copied, reset and deleted profile", function()
		openWith(file105())
		truthy(config():NewProfile("Third"))
		truthy(config():CopyProfile("Default"))
		eq(config():Get("rollSeconds"), 45)
		truthy(config():ResetProfile())
		eq(config():Get("rollSeconds"), 30)
		truthy(config():SelectProfile("Raid"))
		truthy(config():DeleteProfile("Third"))
		Mock.Reload()
		eq(writtenNumber(), 1)
		falsy(config():IsReadOnly())
		eq(config():GuildData("TestRealm/Keepers").season, "s1")
		eq(config().db.profiles.Default.rollSeconds, 45)
	end)

	it("a file without a number is migrated and keeps what it holds", function()
		local file = file105()
		file.global.schema = nil
		openWith(file)
		falsy(config():IsReadOnly())
		eq(FinlandDragonCreditPointsDB.global.schema, 1)
		eq(config():GuildData("TestRealm/Keepers").season, "s1")
		contains(logText(), "MIGRATED")
		openWith({ profiles = { Default = { rollSeconds = 45 } } })
		eq(FinlandDragonCreditPointsDB.global.schema, 1)
		eq(config().db.profiles.Default.rollSeconds, 45)
	end)
end)

describe("saved data that must not be written", function()
	-- opens `file`, writes everywhere, ends the session: the file is as it was
	local function untouched(file, code)
		openWith(file)
		truthy(config():IsReadOnly())
		contains(logText(), code)
		writeEverywhere()
		deepEq(FinlandDragonCreditPointsDB, file, "during the session")
		Mock.Reload()
		deepEq(FinlandDragonCreditPointsDB, file, "after the logout")
		truthy(config():IsReadOnly())
	end

	it("a newer file is the same after the session, also a value equal to a default of today", function()
		local file = file105()
		file.global.schema = config().SCHEMA + 1
		file.global.later = { 1, 2 }
		file.profiles.Default.rollSeconds = 30
		untouched(file, "SCHEMA_NEWER")
		eq(config():GuildData("TestRealm/Keepers").season, "s1", "it can be read")
	end)

	it("a number that is not a whole number: the file stays, and the addon starts", function()
		for _, bad in ipairs({ "1", 1.5, -1, true }) do
			local file = file105()
			file.global.schema = bad
			untouched(file, "SCHEMA_DAMAGED")
			eq(#Mock.errors, 0)
		end
	end)

	it("a saved variable that is no table stays as it is", function()
		openWith("broken")
		truthy(config():IsReadOnly())
		writeEverywhere()
		Mock.Reload()
		eq(FinlandDragonCreditPointsDB, "broken")
	end)

	-- Setup again on `file`, with these steps: what a later version with a new schema will do
	local function setupWith(file, schema, steps)
		FinlandDragonCreditPointsDB = copy(file)
		local c = config()
		c.db, c.SCHEMA, c.migrations = nil, schema, steps
		FDCP.Log.Clear()
		c:Setup()
		return c
	end

	it("a failing step changes nothing, not even what the steps before it did, and names nobody in the log", function()
		local file, order = file105(), {}
		local c = setupWith(file, 4, {
			[2] = function(data) order[#order + 1] = 2; data.global.guilds = {} end,
			[3] = function(data) order[#order + 1] = 3; error("no ledger in " .. next(data.profileKeys)) end,
			[4] = function() order[#order + 1] = 4 end,
		})
		deepEq(order, { 2, 3 })
		eq(#Mock.errors, 1, "the game's error handler is told")
		Mock.ClearErrors()
		truthy(c:IsReadOnly())
		deepEq(FinlandDragonCreditPointsDB, file)
		eq(c:GuildData("TestRealm/Keepers").season, "s1", "the session works on the old data")
		contains(logText(), "MIGRATION_FAILED 4 step 3")
		falsy(logText():find("Aurel", 1, true))
		c = setupWith(file, 2, { [2] = function(data) data.global.guilds["TestRealm/Keepers"].f = function() end end })
		truthy(c:IsReadOnly())
		deepEq(FinlandDragonCreditPointsDB, file)
		contains(logText(), "MIGRATION_FAILED")
		falsy(logText():find("Keepers", 1, true))
	end)

	it("a missing step is a failure; with all of them the file is migrated in order", function()
		local file = file105()
		truthy(setupWith(file, 3, { [2] = function() end }):IsReadOnly())
		deepEq(FinlandDragonCreditPointsDB, file)
		local c = setupWith(file, 3, {
			[2] = function(data) data.global.a = 1 end,
			[3] = function(data) data.global.b = data.global.a + 1 end,
		})
		falsy(c:IsReadOnly())
		eq(FinlandDragonCreditPointsDB.global.schema, 3)
		eq(FinlandDragonCreditPointsDB.global.b, 2)
		eq(c.db.sv, FinlandDragonCreditPointsDB)
	end)
end)

describe("character data", function()
	it("is a table that survives /reload", function()
		config().char.windowX = 10
		Mock.Reload()
		eq(config().char.windowX, 10)
	end)
end)
