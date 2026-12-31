-- The names of players in the ledger (ADR 0014): "Name-Realm", and "Name-Surname-Forever" on a client without realms (WoW
-- Forever). The rule is in Core/Compat.lua; here also what depends on it: ranks, whispers, the raid, the report, the council.
-- What the client of Forever writes in each place is imitated, not known: see docs/checklists/azerothlib.md.
local function C() return FDCP.Compat end
local function GR() return FDCP.GuildRanks end
local ME = "Testchar-Wintermane-Forever"
local BELL, STONE, OAK = "Aurel-Bell-Forever", "Aurel-Stone-Forever", "Bryn-Oak-Forever"
local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Raider", "Initiate" }

-- A client without realms, in the world, in a guild where two members share the first name.
local function forever(myRank, player)
	T.boot(function(M)
		M.player.realm, M.player.surname = "", "Wintermane"
		for k, v in pairs(player or {}) do M.player[k] = v end
		M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = myRank or 0, members = {
			{ name = "Aurel Stone", rank = 4 }, { name = "Aurel Bell", rank = 1 }, { name = "Bryn Oak", rank = 3 } } })
	end)
	Mock.Advance(20)
end

local function fit(name, fn) it(name, function() forever() fn() end) end   -- a test on that client

describe("a name without realms", function()
	fit("is written Name-Surname-Forever from every spelling", function()
		for _, spelling in ipairs({ "Aurel Bell", "Aurel-Bell", "Aurel-Bell-Forever", "Aurel Bell-Forever", "Aurel Bell-Some Realm",
			"Aurel-Bell-SomeRealm", "Aurel Bell " }) do
			eq(C().FullName(spelling), BELL, spelling)
		end
		eq(GR().Me(), ME)
	end)

	fit("a bare first name, or no name, is nobody's", function()
		for _, bad in ipairs({ "Aurel", "Aurel-Forever", "Aurel Forever", "", " ", "-", "Aurel-", "Aurel ", "-Bell", " Bell", 7, true }) do
			isNil(C().FullName(bad), tostring(bad))
		end
		isNil(C().FullName(nil))
		isNil(C().FullName("Testchar"))   -- the player's own first name too: a namesake may have it
	end)

	fit("a surname of several words is kept, and its form does not change when read again", function()
		local full = C().FullName("Aurel De Bell")
		eq(full, "Aurel-De Bell-Forever")
		eq(C().FullName(full), full)
		eq(C().WhisperName(full), "Aurel De Bell")
	end)

	fit("the player without a surname has no name yet", function()
		forever(0, { surname = "" })
		isNil(GR().Me())
		eq(#Mock.errors, 0)
	end)

	fit("nothing is said before the player is in the world: a realm may still come", function()
		FDCP.Config.inWorld = false
		falsy(C().NoRealms())
		for _, name in ipairs({ "Aurel Bell", "Aurel-Bell", BELL, "Aurel" }) do isNil(C().FullName(name), name) end
		isNil(GR().Me())
		isNil(C().Guild.MemberRankIndex(BELL))
		eq(C().WhisperName(BELL), BELL)
	end)
end)

describe("a name with realms stays as it was", function()
	it("Name-Realm, the realm normalized, the player's for a bare name", function()
		T.boot(function() end)
		falsy(C().NoRealms())
		eq(C().FullName("Aurel"), "Aurel-TestRealm")
		eq(C().FullName("Aurel-Quel'Thalas"), "Aurel-QuelThalas")
		eq(C().FullName("Zed-Other Realm-X"), "Zed-OtherRealmX")
		eq(GR().Me(), "Testchar-TestRealm")
		eq(C().WhisperName("Aurel-TestRealm"), "Aurel-TestRealm")
		eq(#C().NameSpellings("Aurel-TestRealm"), 0)
	end)

	it("a realm that is missing for a moment does not make it a client without realms", function()
		T.boot(function() end)
		eq(GR().Me(), "Testchar-TestRealm")
		Mock.player.realm = ""
		falsy(C().NoRealms())
		eq(C().FullName("Aurel-TestRealm"), "Aurel-TestRealm")
		isNil(C().FullName("Aurel"))
		eq(C().WhisperName("Aurel-TestRealm"), "Aurel-TestRealm")
	end)
end)

describe("ranks without realms", function()
	fit("two members with one first name have each their own rank", function()
		eq(GR().RankOf(BELL), 1); eq(GR().RankOf(STONE), 4)
		eq(GR().RankOf("aurel bell"), 1); eq(GR().RankOf("Aurel-Stone"), 4)
		isNil(GR().RankOf("Aurel"))
		isNil(GR().RankOf("Aurel-Hill-Forever"))
	end)

	fit("the scan has every member, and the permissions follow it", function()
		local s = GR().Scan()
		truthy(s.complete); eq(s.me, ME); eq(s.gm, ME)
		deepEq(s.members, { [ME] = 0, [BELL] = 1, [STONE] = 4, [OAK] = 3 })
		truthy(FDCP.PermissionService:Can("night.run", BELL))
		falsy(FDCP.PermissionService:Can("night.run", STONE))
	end)
end)

describe("a season without realms", function()
	it("opens, takes members and a night, and is there after /reload", function()
		forever()
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		for _, name in ipairs({ "Aurel Bell", "Aurel-Stone", BELL }) do
			local e, code = FDCP.RosterController:AddMember(name, { class = "WARRIOR", ms1 = 73 })
			if name == BELL then eq(code, "ALREADY_JOINED") else eq(e and e.payload.member, C().FullName(name)); eq(e.author, ME) end
		end
		Mock.encounter.Set({ instance = { name = "Molten Core", type = "raid", difficultyID = 14, difficultyName = "Normal",
			maxPlayers = 40, instanceID = 409 } })
		Mock.group.Set({ raid = true, members = { { name = "Aurel Bell", inGuild = true } } })
		Mock.Advance(3)
		local night = assert(FDCP.NightController:Open({}))
		local L = FDCP.NightController:Ledger()
		local lists = FDCP.Nights.Lists(FDCP.Nights.Lineup(L, night.id))
		deepEq(lists.raid, { BELL })
		local events = FDCP.Ledger.Count(L)
		Mock.Reload(); Mock.Advance(20)
		eq(FDCP.Ledger.Count(FDCP.NightController:Ledger()), events)
		eq(FDCP.NightController:Ledger().events[ME .. ":1"].author, ME)
		eq(#Mock.errors, 0)
	end)

	it("the raid is read also when its list gives the first name alone and the unit gives the surname", function()
		forever()
		local two = { { name = "Aurel", realm = "Bell" }, { name = "Aurel", surname = "Stone" } }
		Mock.group.Set({ raid = true, members = two })
		local s = FDCP.Group.Snapshot()
		truthy(s.members[BELL]); truthy(s.members[STONE]); truthy(s.members[ME], "the player")
		truthy(s.complete)
		two[3] = { name = "Zed" }   -- nobody gives this surname
		Mock.group.Set({ raid = true, members = two })
		s = FDCP.Group.Snapshot()
		eq(s.read, 3); falsy(s.complete)
	end)

	it("a member whose row has the first name alone is neither offered nor added", function()
		forever()
		Mock.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = { { name = "Aurel", rank = 1 }, { name = "Bryn Oak", rank = 3 } } })
		Mock.Advance(3)
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		local names = {}
		for _, c in ipairs(FDCP.RosterController:Candidates()) do names[c.name] = true end
		deepEq(names, { [ME] = true, [OAK] = true })
		local e, code = FDCP.RosterController:AddMember("Aurel", { class = "WARRIOR", ms1 = 73 })
		isNil(e); truthy(code)
	end)
end)

describe("whispers without realms", function()
	fit("go to Name Surname, as the client writes a sender", function()
		C().Chat.Send("hi", "WHISPER", BELL)
		eq(Mock.chat.messages[#Mock.chat.messages].target, "Aurel Bell")
		FDCP.Codec:RegisterType("OPEN", { s = "string" })
		assert(FDCP.Transport:Send("WHISPER", { t = "OPEN", s = "x" }, { target = BELL }))
		Mock.Advance(5)
		eq(Mock.chat.sent[#Mock.chat.sent].target, "Aurel Bell")
	end)

	fit("my own message is mine in every spelling, a namesake's is not", function()
		for _, s in ipairs({ "Testchar Wintermane", "Testchar-Wintermane", "Testchar Wintermane-Some Realm" }) do
			truthy(FDCP.Transport.IsSelf(s), s)
		end
		for _, s in ipairs({ "Testchar Oak", "Testchar-Oak-Forever", "Aurel Bell" }) do falsy(FDCP.Transport.IsSelf(s), s) end
	end)
end)

describe("typed and shown names without realms", function()
	fit("the council's list holds names as the officer typed them", function()
		local CS = FDCP.CouncilService
		CS.Rules = function() return { members = { "Aurel Bell", "Bryn-Oak" }, requirePresent = false } end
		truthy(CS:IsMember(BELL, true)); truthy(CS:IsMember(OAK, true))
		falsy(CS:IsMember(STONE, true)); falsy(CS:IsMember(ME, true))
		deepEq(CS:Rules().members, { "Aurel Bell", "Bryn-Oak" })
	end)

	fit("the report hides every spelling", function()
		FDCP.Diagnostics.Record("Interface/AddOns/FinlandDragonCreditPoints/App/X.lua:1: bad Aurel-Bell-Forever, Aurel Stone, "
			.. "Bryn-Oak, Bryn and Testchar-Wintermane-Forever")
		local text = FDCP.Diagnostics:Text()
		contains(text, "<name>")
		for _, name in ipairs({ "Aurel", "Bell", "Stone", "Bryn", "Oak", "Testchar", "Wintermane" }) do
			falsy(text:find(name, 1, true), name)
		end
	end)
end)

describe("the public API without realms", function()
	fit("finds a player under every spelling and gives the ledger's form", function()
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		for _, name in ipairs({ "Aurel Bell", "Aurel Stone" }) do
			assert(FDCP.RosterController:AddMember(name, { class = "WARRIOR", ms1 = 73 }))
		end
		local API = FinlandDragonCreditPointsAPI
		for _, name in ipairs({ "Aurel Bell", "Aurel-Bell", BELL }) do   -- Azeroth Accord asks with "Aurel Bell"
			eq(API.GetMember(name).name, BELL, name); eq(API.GetCredits(name).name, BELL, name)
		end
		eq(API.GetMember("Aurel Stone").name, STONE)
		isNil(API.GetMember("Aurel")); isNil(API.GetCredits("Aurel"))
	end)
end)
