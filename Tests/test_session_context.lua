-- What the loot session knows (M11-2, App/SessionContext.lua, ADR 0017): the credits and the nights of a character are its
-- main's, the award charges the main and the item goes to the character, and who is outside the roster cannot roll. Through
-- the controllers with the real gate, then on the network simulator with every client whole.
local function SC() return FDCP.SessionController end
local function Lg() return FDCP.Ledger end
local function PS() return FDCP.Protocol.Session end

local REALM = "Camelot"
local function full(n) return n .. "-" .. REALM end
local function link(id) return "|cffa335ee|Hitem:" .. id .. "::::::::70:::::|h[Item " .. id .. "]|h|r" end
local BOSS_GUID = "Creature-0-3-2000-1-11502-0000A1B2C3"
local ITEMS = {
	{ id = 19003, name = "Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0 },
	{ id = 19001, name = "Shoulders", equipLoc = "INVTYPE_SHOULDER", classID = 4, subclassID = 4 },
}
local function addItems(M)
	for _, d in ipairs(ITEMS) do
		M.items.Add{ id = d.id, link = link(d.id), name = d.name, quality = 4, equipLoc = d.equipLoc, classID = d.classID,
			subclassID = d.subclassID }
	end
end
local function slots()
	local out = {}
	for i, d in ipairs(ITEMS) do out[i] = { link = link(d.id), name = d.name, quality = 4, sources = { BOSS_GUID, 1 } } end
	return out
end

-- Dara is the Guild Master and the master looter. The raid: Aurel and Bryn (mains), Corinalt (Corin's alt: Corin is not in the
-- raid), Edda (nobody added her) and Dara herself.
local RAID = { "Aurel", "Bryn", "Corinalt", "Dara", "Edda" }
local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Raider" }
local function setup(M)
	M.player.name, M.player.realm, M.player.classFile = "Dara", REALM, "WARRIOR"
	addItems(M)
	local members = {}
	for _, n in ipairs({ "Aurel", "Bryn", "Corin", "Corinalt", "Edda", "Fenn" }) do
		members[#members + 1] = { name = n, rank = 3, class = "WARRIOR" }
	end
	M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = members })
end

local function bench(opts)
	opts = opts or {}
	Mock.Advance(3)   -- the guild roster is read: the gate knows the ranks
	local b = { L = Lg().New(), store = {} }
	FDCP.NightController:Bind(b.L)
	SC():Bind(nil, b.store)
	local seats = {}
	for i, n in ipairs(RAID) do seats[i] = n end
	Mock.loot.Set{ method = "master", masterLooter = true, threshold = 3, slots = slots(), candidates = seats }
	assert(FDCP.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } }, startCredits = 0 }))
	if opts.rules then
		local config = FDCP.Rules.WithDefaults(nil)
		opts.rules(config)
		assert(FDCP.LedgerWriter.ChangeRules(b.L, { rules = config, confirmed = true }))
	end
	function b.s() return SC().session end
	function b.item(i) local s = b.s(); return s.items[i or s.active] end
	function b.add(name) return assert(FDCP.RosterController:AddMember(full(name), { class = "WARRIOR", ms1 = 71 })) end
	function b.alt(alt, main)
		return assert(FDCP.Members.LinkAlt(b.L, { author = full("Dara"), ts = FDCP.Compat.ServerTime(), season = "S1",
			main = full(main), alt = full(alt) }, FDCP.PermissionService:Gate()))
	end
	function b.adjust(name, n) assert(FDCP.LedgerWriter.Adjust(b.L, { member = full(name), delta = n, reason = "MISTAKE" })) end
	function b.credits(name) return Lg().Credits(b.L, "S1")[full(name)] end
	if not opts.empty then
		for _, n in ipairs({ "Aurel", "Bryn", "Corin" }) do b.add(n) end
		b.alt("Corinalt", "Corin")
	end
	function b.collect()
		Mock.encounter.Start(601, "Boss")
		Mock.encounter.End(601, "Boss", true)
		b.s().rules.session.buttonRollsOnly = false   -- typed rolls (test_button_rolls.lua has the button)
		Mock.loot.Open()
		local present = {}
		for _, n in ipairs(RAID) do present[full(n)] = true end
		assert(SC():Step({ type = "SET_RAID", present = present, addon = present }))
	end
	function b.open() b.collect(); assert(SC():Command("START")) end
	function b.respond(name, rs)
		local s = b.s()
		Mock.chat.Receive("FDCP1", FDCP.Codec:Encode("SRESP", { s = s.id, i = s.active, r = s.net.rounds[s.active], rs = rs }),
			"RAID", name)
	end
	function b.roll(name, value) Mock.loot.Roll(name, value, 1, 100) end
	function b.ask(name, value) b.respond(name, "MS"); b.roll(name, value) end
	function b.pass(...) for _, n in ipairs({ ... }) do b.respond(n, "PASS") end end
	function b.awards() return Lg().Sorted(b.L, function(e) return e.type == "ITEM_AWARDED" end) end
	function b.candidate(name)
		for _, c in ipairs(SC():Board().candidates) do if c.player == full(name) then return c end end
	end
	return b
end
local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end

describe("a linked alt", function()
	before_boot(setup)

	it("is ranked with the credits of its main", function()
		local b = bench()
		b.adjust("Corin", 5)
		b.adjust("Aurel", 3)
		b.open()
		b.pass("Bryn")
		b.ask("Corinalt", 99)
		b.ask("Aurel", 2)
		eq(b.item().proposal.winner, full("Aurel"), "3 credits come before the 5 of Corin")
	end)

	it("wins: the main pays, the item goes to the alt", function()
		local b = bench()
		b.adjust("Corin", 1)
		b.adjust("Aurel", 4)
		b.open()
		b.pass("Bryn")
		b.ask("Aurel", 99)
		b.ask("Corinalt", 7)
		local p = b.item().proposal
		eq(p.winner, full("Corinalt"))
		eq(p.credits, 1, "the credits of the main")
		eq(b.candidate("Corinalt").credits, 1)
		contains(FDCP.MLSession.ui.card.strip.main:GetText(), "Corinalt")
		contains(FDCP.MLSession.ui.card.strip.sub:GetText(), FDCP.L["ML_PAYS_MAIN"]:format("Corin"))
		local said = {}
		FDCP.Bus:On("SESSION_CHANGED", function(_, _, effects)
			for _, e in ipairs(effects or {}) do if e.type == "AWARDED" then said[#said + 1] = e.winner end end
		end, said)
		assert(SC():Command("CONFIRM"))

		local award = b.awards()[1].payload
		eq(award.member, full("Corin"), "the main is charged")
		eq(award.char, full("Corinalt"), "the character that won")
		eq(award.credits, 1)
		eq(b.credits("Corin"), 1 + award.cost)
		isNil(b.credits("Corinalt"))
		eq(said[1], full("Corinalt"), "the announcement names the character")

		-- the delivery follows the character: master loot, then its loot message
		eq(#Mock.loot.given, 1)
		eq(Mock.loot.given[1].candidate, 3, "Corinalt's index on the master loot list")
		eq(SC():Deliveries()[1].recipient, full("Corinalt"))
		local item = b.item(1)
		SC():OnLootReceived({ itemID = item.itemID, player = full("Corin") })
		eq(item.state, "ASSIGNED", "the main did not receive it")
		SC():OnLootReceived({ itemID = item.itemID, player = full("Corinalt") })
		eq(item.state, "DELIVERED")

		-- who reads the ledger: the main pays, the character is named
		local m = assert(FDCP.History.Member(b.L, "S1", full("Corin")))
		eq(#m.items, 1); eq(m.items[1].char, full("Corinalt")); eq(m.total, 1 + award.cost)
		local log = assert(FDCP.History.Log(b.L, "S1"))
		eq(FDCP.LogWindow.Recipient(log[1]), "Corinalt")
		local own = FDCP.History.Item(b.L, item.itemID).owners[1]
		eq(own.member, full("Corin")); eq(own.char, full("Corinalt"))
		eq(FDCP.Council.Voidable(b.L, "S1")[1].char, full("Corinalt"))
	end)

	it("a main's award says no character", function()
		local b = bench()
		b.open()
		b.pass("Aurel", "Corinalt")
		b.ask("Bryn", 50)
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.member, full("Bryn"))
		isNil(b.awards()[1].payload.char)
	end)

	it("chosen by the master looter pays with the main too, and the audit names the character", function()
		local b = bench()
		b.open()
		b.pass("Aurel", "Corinalt")
		b.ask("Bryn", 50)
		assert(SC():Command("MODIFY", { winner = full("Corinalt"), reason = "OTHER" }))
		assert(SC():Command("CONFIRM"))
		local p = b.awards()[1].payload
		eq(p.member, full("Corin")); eq(p.char, full("Corinalt")); eq(p.ruleWinner, full("Bryn"))
		contains(FDCP.CouncilService.AuditLine(FDCP.Council.Audit(b.L, "S1")[1]), "Corinalt")
	end)

	it("who takes a chain piece as the builder: the project names the main that paid", function()
		local b = bench()
		assert(FDCP.LegendaryService:Open({ name = "Hammer", item = 17182, pieces = { ITEMS[1].id }, builder = "Corinalt" }))
		b.open()
		eq(b.item().proposal.winner, full("Corinalt"))
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.member, full("Corin")); eq(b.awards()[1].payload.char, full("Corinalt"))
		local paid = Lg().Sorted(b.L, function(e) return e.type == "LEGENDARY_PROJECT_PAID" end)[1].payload
		eq(paid.member, full("Corin")); eq(paid.char, full("Corinalt"))
	end)

	it("a penalty for roll cheating goes to the main, once", function()
		local b = bench()
		local t = { member = full("Corinalt"), cause = "GEAR_SWAP", item = ITEMS[1].id, sid = "S1-1", amount = 2 }
		local e = assert(FDCP.CheatService:Penalize(t))
		eq(e.payload.member, full("Corin"))
		eq(b.credits("Corin"), 2)
		eq(select(2, FDCP.CheatService:Penalize(t)), "DUPLICATE")
	end)
end)

describe("a player outside the roster", function()
	before_boot(setup)

	it("cannot answer nor roll, and the raid is told who and why", function()
		local b = bench()
		b.open()
		local seen = {}
		FDCP.Bus:On("ROLL_SEEN", function(_, e) seen[#seen + 1] = e.code end, seen)
		b.respond("Edda", "MS")
		isNil(b.item().responses[full("Edda")])
		local ok, code = SC():Step({ type = "RESPONSE", player = full("Edda"), response = "MS" })
		falsy(ok); eq(code, "NOT_IN_ROSTER")
		b.roll("Edda", 100)
		eq(seen[1], "NOT_IN_ROSTER")
		b.pass("Bryn", "Corinalt")
		b.ask("Aurel", 2)
		eq(b.s().state, "PROPOSAL", "nobody waits for her")
		eq(b.item().proposal.winner, full("Aurel"))
		local row = b.candidate("Edda")
		eq(row.flag.code, "NOT_IN_ROSTER", "the master looter sees the roll that did not count")
		local who = PS():Who()
		truthy(who.no[full("Edda")]); truthy(who.no[full("Dara")], "the master looter was not added either")
		falsy(who.no[full("Corinalt")])
	end)

	it("has a popup that says what to do, with no button to press", function()
		bench().open()   -- this client is Dara's: she is in the raid and not in the roster
		FDCP.MemberLootPopup:Refresh()
		local card = FDCP.MemberLootPopup:Current()
		eq(card.hint, "OUTSIDE")
		for _, btn in ipairs(card.buttons) do falsy(btn.enabled, btn.code) end
		eq(select(2, FDCP.MemberLootPopup:Press("MS")), "LOCKED")
		contains(FDCP.MemberLootPopup.cards[1].hint:GetText(), FDCP.L["ROSTER_JOIN"])
	end)

	it("is listed by name to the master looter before the start, with the way to add them", function()
		local b = bench()
		b.collect()
		local board = SC():Board()
		deepEq(board.outside, { full("Dara"), full("Edda") })
		local text = FDCP.SessionBoard.OutsideText(board)
		contains(text, "Edda"); contains(text, FDCP.L["ROSTER_ADD_RAID"]); contains(text, FDCP.L["ROSTER_ADD_PLAYER"])
		local strip = FDCP.MLSession.ui.card.strip
		eq(strip.sub:GetText(), text, "under the item, in the window")
		b.add("Dara"); b.add("Edda")
		eq(strip.sub:GetText() or "", "", "gone as soon as they are added")
		isNil(SC():Board().outside)
	end)

	it("cannot be chosen by the master looter", function()
		local b = bench()
		b.open()
		b.roll("Edda", 100)   -- she is in the table, with the reason, and still not among the winners to pick
		b.pass("Bryn", "Corinalt")
		b.ask("Aurel", 2)
		truthy(b.candidate("Edda").barred)
		falsy(has(SC():Board().pool, full("Edda")))
		truthy(has(SC():Board().pool, full("Bryn")))
		local p, why = SC():PreviewModify({ winner = full("Edda") })
		isNil(p); eq(why, "NOT_IN_ROSTER")
		local ok, code = SC():Command("MODIFY", { winner = full("Edda"), reason = "OTHER" })
		falsy(ok); eq(code, "NOT_IN_ROSTER")
		b.add("Edda")
		truthy(SC():PreviewModify({ winner = full("Edda") }), "added with the proposal open")
		assert(SC():Command("MODIFY", { winner = full("Edda"), reason = "OTHER" }))
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.member, full("Edda"))
	end)

	it("added while the round is open can roll in it, and a roll made before does not count", function()
		local b = bench()
		b.open()
		b.respond("Edda", "MS")
		b.roll("Edda", 100)
		b.add("Edda")
		Mock.Advance(1)
		falsy(PS():Who().no[full("Edda")], "the raid is told again")
		b.respond("Edda", "MS")
		eq(b.item().responses[full("Edda")], "MS")
		b.pass("Bryn", "Corinalt")
		b.ask("Aurel", 50)
		eq(b.s().state, "ROLLING", "the round waits for her roll now")
		b.roll("Edda", 40)
		eq(b.s().state, "PROPOSAL")
		eq(b.item().proposal.winner, full("Aurel"), "the 100 rolled from outside is not hers to use")
	end)

	it("added between two items rolls for the next one", function()
		local b = bench()
		b.open()
		b.pass("Bryn", "Corinalt")
		b.ask("Aurel", 2)
		b.add("Edda")
		assert(SC():Command("CONFIRM"))
		eq(b.s().active, 2)
		b.pass("Aurel", "Bryn", "Corinalt")
		b.ask("Edda", 9)
		eq(b.item().proposal.winner, full("Edda"))
	end)

	it("an alt linked during the round rolls with its main's credits", function()
		local b = bench()
		b.adjust("Bryn", 2)
		b.open()
		b.alt("Edda", "Bryn")
		Mock.Advance(1)
		b.pass("Aurel", "Corinalt", "Bryn")
		b.ask("Edda", 9)
		eq(b.item().proposal.winner, full("Edda"))
		eq(b.item().proposal.credits, 2)
	end)

	it("a member set inactive does not roll, one without a declaration does", function()
		local b = bench()
		assert(FDCP.LedgerWriter.JoinUndeclared(b.L, { member = full("Edda"), decl = { class = "MAGE" } }))
		assert(FDCP.RosterController:SetStatus(full("Bryn"), "INACTIVE"))
		b.collect()
		deepEq(SC():Board().inactive, { full("Bryn") })
		assert(SC():Command("START"))
		local ok, code = SC():Step({ type = "RESPONSE", player = full("Bryn"), response = "MS" })
		falsy(ok); eq(code, "INACTIVE")
		b.pass("Aurel", "Corinalt")
		b.ask("Edda", 9)
		eq(b.item().proposal.winner, full("Edda"))
	end)

	it("an empty roster stops the start and says so", function()
		local b = bench({ empty = true })
		b.collect()
		eq(SC():Board().nobody, "ROSTER_EMPTY")
		contains(FDCP.SessionBoard.OutsideText(SC():Board()), FDCP.L["ROSTER_ADD_RAID"])
		local ok, code = SC():Command("START")
		falsy(ok); eq(code, "ROSTER_EMPTY")
		eq(b.s().state, "COLLECTING")
		b.add("Fenn")   -- not in the raid
		eq(select(2, SC():Command("START")), "NOBODY_IN_ROSTER")
		b.add("Edda")
		assert(SC():Command("START"))
		eq(b.s().state, "ROLLING")
	end)

	it("an item nobody in the roster wants has no winner, as always", function()
		local b = bench()
		b.open()
		b.respond("Edda", "MS"); b.roll("Edda", 100)
		b.pass("Aurel", "Bryn", "Corinalt")
		eq(b.s().state, "PROPOSAL")
		isNil(b.item().proposal.winner)
	end)
end)

-- #109: Aurel has 6 credits over 3 nights (2 a night), Bryn 4 credits in 1 night (4 a night).
-- M11-2b (#140, ADR 0018): the roster changes while the session goes on. The item whose roll is open keeps the mains it was
-- opened with (ADR 0017), the next one reads the roster again.
describe("the roster changed during the loot", function()
	before_boot(setup)
	local function RC() return FDCP.RosterController end

	it("who is taken out finishes the open roll and is not in the next one; back in, rolls with the same credits", function()
		local b = bench()
		b.adjust("Bryn", 2)
		b.open()
		assert(RC():SetStatus(full("Bryn"), "INACTIVE"))
		Mock.Advance(1)
		b.pass("Aurel", "Corinalt")
		b.ask("Bryn", 9)
		eq(b.item().proposal.winner, full("Bryn"), "the roll was open already")
		assert(SC():Command("CONFIRM"))
		eq(b.s().active, 2)
		local had = b.credits("Bryn")
		local ok, code = SC():Step({ type = "RESPONSE", player = full("Bryn"), response = "MS" })
		falsy(ok); eq(code, "INACTIVE")
		assert(RC():SetStatus(full("Bryn"), "ACTIVE"))
		Mock.Advance(1)
		b.pass("Aurel", "Corinalt")
		b.ask("Bryn", 9)
		eq(b.item().proposal.winner, full("Bryn"))
		eq(b.item().proposal.credits, had)
	end)

	it("an unlinked alt cannot roll from the next item, and what it won stays charged to that main", function()
		local b = bench()
		b.open()
		b.pass("Aurel", "Bryn")
		b.ask("Corinalt", 9)
		assert(RC():UnlinkAlt(full("Corinalt")))
		assert(SC():Command("CONFIRM"))
		local award = b.awards()[1].payload
		eq(award.member, full("Corin"), "the item was opened when it was an alt")
		eq(b.credits("Corin"), award.cost)
		eq(b.s().active, 2)
		local ok, code = SC():Step({ type = "RESPONSE", player = full("Corinalt"), response = "MS" })
		falsy(ok); eq(code, "NOT_IN_ROSTER")
	end)

	it("a change of main: the open item charges the old one, the next one ranks and charges the new one", function()
		local b = bench()
		b.adjust("Corin", 6); b.adjust("Aurel", 4); b.adjust("Bryn", 5)
		b.open()
		b.pass("Aurel", "Bryn")
		b.ask("Corinalt", 9)
		assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))
		assert(SC():Command("CONFIRM"))
		local first = b.awards()[1].payload
		eq(first.member, full("Corin")); eq(first.char, full("Corinalt"))
		eq(b.credits("Corin"), 6 + first.cost)
		eq(b.s().active, 2)
		eq(b.credits("Corinalt"), 0, "no night yet: the credits everybody starts with")
		b.pass("Bryn")
		b.ask("Aurel", 99)
		b.ask("Corinalt", 9)
		eq(b.item().proposal.winner, full("Corinalt")); eq(b.item().proposal.credits, 0)
		assert(SC():Command("CONFIRM"))
		local second = b.awards()[2].payload
		eq(second.member, full("Corinalt")); isNil(second.char)
		eq(b.credits("Corin"), 6 + first.cost, "the past stays")
		eq(b.credits("Corinalt"), second.cost)
	end)
end)

describe("credits per night", function()
	before_boot(setup)

	local function nights(b)
		for i = 1, 3 do
			local night = assert(FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" }))
			assert(FDCP.LedgerWriter.SetLineup(b.L, { night = night.id,
				raid = i == 1 and { full("Aurel"), full("Bryn") } or { full("Aurel") }, bench = {} }))
			assert(FDCP.LedgerWriter.RecordKill(b.L, { night = night.id, encounterID = 663 }))
			Mock.Advance(60)
			assert(FDCP.NightController:Close())
			Mock.Advance(60)
		end
		b.adjust("Aurel", 6)
		b.adjust("Bryn", 4)
	end

	it("ranks by the credits divided by the nights the main has played", function()
		local b = bench({ rules = function(c) c.priority.metric = "creditsPerNight" end })
		nights(b)
		local played = FDCP.Nights.Played(b.L, "S1")
		eq(played[full("Aurel")], 3); eq(played[full("Bryn")], 1)
		b.open()
		b.pass("Corinalt")
		b.ask("Bryn", 99)
		b.ask("Aurel", 2)
		eq(b.item().proposal.winner, full("Aurel"))
		truthy(has(b.item().proposal.reasons, "LOWER_CREDITS_PER_NIGHT"))
	end)

	it("the plain metric still takes the fewest credits", function()
		local b = bench()
		nights(b)
		b.open()
		b.pass("Corinalt")
		b.ask("Bryn", 1)
		b.ask("Aurel", 99)
		eq(b.item().proposal.winner, full("Bryn"))
	end)
end)

-- Every client whole: Aurel is the master looter and the Guild Master, Bryn an officer, Dalt the alt of Dara (who is not in
-- the raid), Corin a raider nobody added.
describe("on every client of the raid", function()
	local NAMES = { "Aurel", "Bryn", "Corin", "Dalt", "Edda" }
	local function rank(n) return n == "Aurel" and 0 or n == "Bryn" and 1 or 3 end
	local function setupFor(name)
		return function(M)
			addItems(M)
			local members = {}
			for _, n in ipairs({ "Aurel", "Bryn", "Corin", "Dalt", "Dara", "Edda" }) do
				if n ~= name then members[#members + 1] = { name = n, rank = rank(n), class = "WARRIOR" } end
			end
			M.guild.Set({ name = "Keepers", ranks = RANKS, members = members, myRank = rank(name) })
			M.loot.Set{ method = "master", masterLooter = name == "Aurel", masterPartyID = 1, threshold = 3, candidates = NAMES,
				slots = {} }
			M.encounter.Set{ instance = { name = "Molten Core", type = "raid", difficultyID = 9, maxPlayers = 40, instanceID = 409 } }
		end
	end
	local function A(c) return c.addon() end
	local function card(c) return A(c).MemberLootPopup:Current() end

	local function raid()
		local net = Sim.new{ realm = REALM, step = 0.25 }
		local c = {}
		for _, n in ipairs(NAMES) do c[n] = net:Client(n, { setup = setupFor(n) }) end
		net:Raid(NAMES)
		net:Advance(3)
		local a = A(c.Aurel)
		local L = a.NightController:Ledger()
		assert(a.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } } }))
		for _, n in ipairs({ "Aurel", "Bryn", "Dara", "Edda" }) do
			assert(a.RosterController:AddMember(full(n), { class = "WARRIOR", ms1 = 71 }))
		end
		assert(a.Members.LinkAlt(L, { author = full("Aurel"), ts = a.Compat.ServerTime(), season = "S1", main = full("Dara"),
			alt = full("Dalt") }, a.PermissionService:Gate()))
		assert(a.NightController:Open({ instanceID = 409, difficulty = "normal" }))
		net:Advance(60)   -- the presence check, the officers' sync, the members' snapshot
		net:Encounter(663, "Lucifron", "start")
		net:Advance(1)
		net:Encounter(663, "Lucifron", "kill")
		c.Aurel.Mock.loot.Set{ slots = slots() }
		c.Aurel.Mock.loot.Open()
		net:Advance(3)
		return net, c, L
	end

	it("the popup shows the master looter's credits, the outsider reads why, and an officer's addition lets them roll", function()
		local net, c, L = raid()
		local a = A(c.Aurel)
		local sc = a.SessionController
		deepEq(sc:Board().outside, { full("Corin") })
		-- an adjustment the members' snapshot does not carry yet
		assert(a.LedgerWriter.Adjust(L, { member = full("Dara"), delta = 3, reason = "MISTAKE" }))
		assert(sc:Command("START"))
		net:Advance(2)

		-- the same credits in the popup and in the master looter's window
		local function window(name)
			for _, r in ipairs(sc:Board().candidates) do if r.player == full(name) then return r.credits end end
		end
		for _, n in ipairs({ "Aurel", "Bryn", "Dalt", "Edda" }) do
			eq(card(c[n]).credits, window(n), n .. "'s credits")
			truthy(card(c[n]).position, n .. "'s place")
		end
		eq(card(c.Dalt).credits, 3, "the credits of Dara, the main")
		eq(card(c.Dalt).position, 4, "behind the three who have none")

		-- Corin: the reason, no button
		eq(card(c.Corin).hint, "OUTSIDE")
		falsy(card(c.Corin).buttons[2].enabled)
		isNil(window("Corin"))

		-- an old client answers all the same: the master looter refuses, and the answer comes back by whisper
		local whispers = net:SentBy("Aurel", "WHISPER", "FDCP1")
		local s = sc.session
		assert(A(c.Corin).Transport:Send("RAID", { t = "SRESP", s = s.id, i = 1, r = 1, rs = "MS" }))
		assert(A(c.Corin).Protocol.Session:RollIntent())   -- and his click on Roll, with the game's roll
		net:Roll("Corin", 100)
		net:Advance(1)
		isNil(s.items[1].responses[full("Corin")])
		truthy(net:SentBy("Aurel", "WHISPER", "FDCP1") > whispers, "told again, to him alone")

		-- Bryn, an officer who is not the master looter, adds him: the ledger sync brings the event to the session
		assert(A(c.Bryn).RosterController:AddMember(full("Corin"), { class = "WARRIOR", ms1 = 71 }))
		net:Advance(12)
		eq(s.state, "ROLLING"); eq(s.active, 1)
		eq(card(c.Corin).hint, "CHOOSE", "the popup opens up in the same round")
		eq(card(c.Corin).credits, 0)
		net.rolls = { Corin = { 77 } }
		assert(A(c.Corin).MemberLootPopup:Press("MS"))
		for _, n in ipairs({ "Aurel", "Bryn", "Dalt", "Edda" }) do assert(A(c[n]).MemberLootPopup:Press("PASS")) end
		net:Advance(2)
		eq(s.state, "PROPOSAL")
		eq(s.items[1].proposal.winner, full("Corin"))
		eq(s.items[1].proposal.roll, 77, "the click before he was added did not use up his turn")
		assert(sc:Command("CONFIRM"))
		eq(a.Ledger.Sorted(L, function(e) return e.type == "ITEM_AWARDED" end)[1].payload.member, full("Corin"))
	end)

	it("an officer changes a main: the master looter's next roll and the members' clients know the new one", function()
		local net, c, L = raid()
		local a = A(c.Aurel)
		assert(a.LedgerWriter.Adjust(L, { member = full("Dara"), delta = 3, reason = "MISTAKE" }))
		net:Advance(60)
		assert(A(c.Bryn).RosterController:ChangeMain(full("Dara"), full("Dalt"), true))   -- not the master looter
		net:Advance(60)
		eq(a.SessionContext.MainOf(L, "S1", full("Dalt")), full("Dalt"))
		eq(a.SessionContext.MainOf(L, "S1", full("Dara")), full("Dalt"))
		-- Dalt has no ledger: the credits snapshot says the new main, with the old one as an alt
		local view = assert(A(c.Dalt).RosterController:SeasonView())
		eq(view.source, "snapshot")
		truthy(view.members[full("Dalt")]); isNil(view.members[full("Dara")]); eq(view.alts[full("Dara")], full("Dalt"))
		eq(A(c.Dalt).RosterController:MyStatus().state, "UNDECLARED", "the new main declares its specs")
		assert(a.SessionController:Command("START"))
		net:Advance(2)
		eq(card(c.Dalt).credits, 0, "not the 3 of Dara")
	end)

	it("a player who reloads in the round is told again", function()
		local net, c = raid()
		assert(A(c.Aurel).SessionController:Command("START"))
		net:Advance(2)
		net:Reload("Corin")
		for _ = 1, 20 do
			net:Advance(0.5)
			if card(c.Corin) and card(c.Corin).hint == "OUTSIDE" then break end
		end
		eq(card(c.Corin).hint, "OUTSIDE")
	end)
end)
