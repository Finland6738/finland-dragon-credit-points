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

-- The names as a player reads them (Domain/Names.lua).
describe("a name shown to a player", function()
	fit("is Name Surname without realms, the first name with one", function()
		local show = FDCP.Names.Display
		eq(show(BELL), "Aurel Bell"); eq(show(STONE), "Aurel Stone")
		eq(show("Aurel-De Bell-Forever"), "Aurel De Bell")
		eq(show("Aurel-TestRealm"), "Aurel"); eq(show("Aurel"), "Aurel"); eq(show("Aurel Bell"), "Aurel Bell")
		eq(show("Aurel-Forever"), "Aurel"); eq(show(nil), "?"); eq(show(""), "")
		eq(FDCP.Names.NO_REALM, C().NO_REALM)
	end)

	fit("is whole in the notices and in the Discord table, so two namesakes differ", function()
		local lines = FDCP.Notice.Compose("Update: {names}", { BELL, STONE })
		deepEq(lines, { "Update: Aurel Bell, Aurel Stone" })
		eq(FDCP.SessionBoard.Short(BELL), "Aurel Bell")
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		for _, name in ipairs({ BELL, STONE }) do assert(FDCP.RosterController:AddMember(name, { class = "WARRIOR", ms1 = 73 })) end
		local data = FDCP.Export.Data(FDCP.NightController:Ledger(), FDCP.NightController:Season().id)
		deepEq({ data.rows[1].member, data.rows[2].member }, { "Aurel Bell", "Aurel Stone" })
	end)

	fit("is shortened before the surname when there is no room, whole characters only", function()
		Mock.textScale = 0.5
		local fs = FDCP.Theme.NewText(UIParent, "Body", "text-1")
		local W = FDCP.Widgets
		truthy(W.FitName(fs, "Ánduínïel-Wintermane-Forever", 1000)); eq(fs:GetText(), "Ánduínïel Wintermane"); isNil(fs.wholeName)
		for n = 20, 14, -1 do
			W.FitName(fs, "Ánduínïel-Wintermane-Forever", n * 6.5 + 0.1)
			truthy(fs:GetText():find("Wintermane", 1, true), fs:GetText())
			truthy(fs:GetStringWidth() <= n * 6.5 + 0.1, fs:GetText())
			for bad in fs:GetText():gmatch("[\194-\244]([^\128-\191])") do error("half a character: " .. bad) end
		end
		eq(fs.wholeName, "Ánduínïel Wintermane")
		W.FitName(fs, BELL, 1000, " +2"); eq(fs:GetText(), "Aurel Bell +2"); isNil(fs.wholeName)
		fs:SetText("Aurel"); falsy(W.FitName(fs, "Aurel-TestRealm", 1)); eq(fs:GetText(), "Aurel")
		eq(W.NameWidth(100), 150)
	end)
end)

describe("names typed in a command", function()
	fit("a list has names with a space or with a hyphen", function()
		deepEq(C().NameList("Aurel Bell, Bryn-Oak; Aurel-Stone"), { "Aurel Bell", "Bryn-Oak", "Aurel-Stone" })
		deepEq(C().NameList("Aurel-Bell Bryn-Oak"), { "Aurel-Bell", "Bryn-Oak" })
		deepEq(C().NameList(" Aurel Bell "), { "Aurel Bell" }); deepEq(C().NameList(""), {})
		local draft = FDCP.LegendaryService.ParseOpen("Hammer; 19101; 19102; Aurel Bell; Aurel Stone, Bryn-Oak")
		eq(draft.builder, "Aurel Bell"); deepEq(draft.queue, { "Aurel Stone", "Bryn-Oak" })
	end)

	it("with realms every word is a name, as before", function()
		T.boot(function() end)
		deepEq(C().NameList("Aurel Bryn, Corin"), { "Aurel", "Bryn", "Corin" })
		isNil(FDCP.LegendaryService.ParseOpen("Hammer; 19101; 19102; Aurel Bell"))
		eq(FDCP.Widgets.NameWidth(100), 100)
	end)

	fit("the council votes for and corrects a player under both spellings", function()
		local CS, voted, adjusted = FDCP.CouncilService, {}, {}
		CS.Vote = function(_, who) voted[#voted + 1] = C().FullName(who); return true end
		CS.Adjust = function(_, who, d, reason) adjusted[#adjusted + 1] = { C().FullName(who), d, reason }; return { payload = { member = BELL, reason = "BONUS" } } end
		for _, who in ipairs({ "Aurel Bell", "Aurel-Bell" }) do
			CS.Command("council vote " .. who)
			CS.Command("council adjust " .. who .. " -1.5 bonus")
			CS.Command("council adjust " .. who .. " +2 bonus")
		end
		deepEq(voted, { BELL, BELL })
		deepEq(adjusted, { { BELL, -1.5, "BONUS" }, { BELL, 2, "BONUS" }, { BELL, -1.5, "BONUS" }, { BELL, 2, "BONUS" } })
	end)
end)

describe("names in the settings and the dialogs", function()
	fit("the council's list is saved as the ledger writes names, and shown as Name Surname", function()
		local RF = FDCP.RuleFields
		Mock.Slash("/fdcp")
		FDCP.MainWindow:SelectTab("settings")
		FDCP.SettingsWindow.root.sub:Select("rules")
		local form = FDCP.SettingsWindow.rules
		form.list:Select("council")
		local field = RF.Field("council.members")
		local row
		for i, f in ipairs(form.fields) do if f == field then row = form.rows[i] end end
		Mock.TypeInto(row.edit.edit, "Aurel Bell, Aurel-Stone, Bryn")
		deepEq(form.draft.council.members, { BELL, STONE, "Bryn" })
		eq(RF.Get(form.draft, field), "Aurel Bell, Aurel Stone, Bryn")
		eq(RF.Get({ council = { members = { "Aurel-TestRealm" } } }, field), "Aurel-TestRealm", "with a realm as before")
	end)

	fit("restoring a backup names who made it", function()
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		Mock.Slash("/fdcp")
		FDCP.MainWindow:SelectTab("history")
		FDCP.HistoryWindow:ShowSub("backup")
		local BW = FDCP.BackupWindow
		BW:SetMode("backup")
		BW:SetText(assert(FDCP.BackupService:BackupText()))
		BW:OnApply()
		contains(BW.dialog.body:GetText(), "Testchar Wintermane")
		falsy(BW.dialog.body:GetText():find("-Forever", 1, true))
	end)

	fit("the button that confirms a penalty leaves the name to the message", function()
		local CS = FDCP.CheatService
		local target = { member = BELL, cause = "X", item = 1, sid = "s", amount = 2 }
		CS.IsArmed = function() return true end
		eq(CS:Label(target), FDCP.L["ML_PENALIZE"]:format("2") .. "?")
		contains(CS:Question(target), "Aurel Bell")
		target.member = "Aurel-TestRealm"
		contains(CS:Question(target), "Aurel"); falsy(CS:Label(target):find("Aurel", 1, true), "with a realm too")
	end)
end)

describe("the files for the community site without realms", function()
	fit("tell two players with one first name apart, in the rosters and in the awards", function()
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "Forever 1", instances = { { id = 409, size = 40 } } }))
		for _, name in ipairs({ BELL, STONE }) do assert(FDCP.RosterController:AddMember(name, { class = "WARRIOR", ms1 = 73 })) end
		local L, season = FDCP.NightController:Ledger(), FDCP.NightController:Season().id
		Mock.encounter.Set({ instance = { name = "Molten Core", type = "raid", difficultyID = 14, difficultyName = "Normal", maxPlayers = 40, instanceID = 409 } })
		Mock.group.Set({ raid = true, members = { { name = "Aurel Bell", inGuild = true }, { name = "Aurel Stone", inGuild = true } } })
		Mock.Advance(3)
		local night = assert(FDCP.NightController:Open({}))
		for i, name in ipairs({ BELL, STONE, STONE }) do
			assert(FDCP.Ledger.Append(L, { author = ME, ts = FDCP.Compat.ServerTime(), season = season, type = "ITEM_AWARDED", payload = { night = night.id,
				target = "member", member = name, item = 19500 + i, cost = 1, reasons = { "ONLY_CANDIDATE" }, flags = {} } }))
		end
		assert(FDCP.NightController:Close())
		local files = assert(FDCP.SiteExportService:Save()).files
		local function count(text, needle) local _, n = text:gsub(needle, "") return n end
		eq(count(files.roster, '"name": "Aurel Bell"'), 1); eq(count(files.roster, '"name": "Aurel Stone"'), 1)
		eq(count(files.loot, '"name": "Aurel Bell"'), 1); eq(count(files.loot, '"name": "Aurel Stone"'), 1)
		eq(count(files.loot, '"player": "Aurel Bell"'), 1); eq(count(files.loot, '"player": "Aurel Stone"'), 2)
		for _, name in ipairs({ "roster", "loot", "progress" }) do falsy(files[name]:find("-Forever", 1, true), name) end
	end)
end)

describe("the public API without realms", function()
	local OUT, OUT2 = "Aurel Bell-Forever", "Aurel Stone-Forever"
	fit("gives Name Surname-Forever everywhere, and finds a player under every spelling", function()
		assert(FDCP.SeasonController:Open({ confirmed = true, label = "S", instances = { { id = 409, size = 40 } } }))
		for _, name in ipairs({ "Aurel Bell", "Aurel Stone" }) do
			assert(FDCP.RosterController:AddMember(name, { class = "WARRIOR", ms1 = 73 }))
		end
		local L = FDCP.NightController:Ledger()
		assert(FDCP.Members.LinkAlt(L, { author = ME, ts = 9, season = FDCP.NightController:Season().id, alt = OAK, main = BELL }))
		Mock.encounter.Set({ instance = { name = "Molten Core", type = "raid", difficultyID = 14, difficultyName = "Normal", maxPlayers = 40, instanceID = 409 } })
		Mock.group.Set({ raid = true, members = { { name = "Aurel Bell", inGuild = true } } })
		Mock.Advance(3)
		assert(FDCP.NightController:Open({}))
		local API = FinlandDragonCreditPointsAPI
		for _, name in ipairs({ "Aurel Bell", "Aurel-Bell", BELL, OUT }) do
			eq(API.GetMember(name).name, OUT, name); eq(API.GetCredits(name).name, OUT, name)
		end
		eq(API.GetMember("Aurel Stone").name, OUT2)
		isNil(API.GetMember("Aurel")); isNil(API.GetCredits("Aurel"))
		local alt = API.GetMember("Bryn Oak")
		eq(alt.name, OUT); truthy(alt.viaAlt); deepEq(alt.alts, { "Bryn Oak-Forever" })
		eq(API.GetCredits("Bryn-Oak").name, OUT)
		local pool, list = API.GetPool(), API.GetCreditList()
		deepEq({ pool[1].name, pool[2].name }, { OUT, OUT2 }); deepEq({ list[1].name, list[2].name }, { OUT, OUT2 })
		deepEq(API.GetNight().raid, { OUT })
		local FP = FDCP.PublicAPI.Fingerprint
		falsy(FP({ pool, list, API.GetNight() }):find(BELL, 1, true), "the ledger's form does not go out")
		truthy(FP(FDCP.Ledger.Sorted(L)):find(BELL, 1, true), "and stays in the ledger")
	end)
end)
