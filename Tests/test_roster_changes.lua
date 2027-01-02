-- Changing the roster (M11-2b, #140, ADR 0018), through App/RosterController.lua and the windows: an officer corrects a
-- member, takes one out and back in, unlinks an alt and changes a player's main. The order of the events is in
-- Tests/test_roster.lua, the loot session in Tests/test_session_context.lua.
local function RC() return FDCP.RosterController end
local function RW() return FDCP.RosterWindow end
local function RF() return FDCP.RosterForms end
local function LW() return FDCP.LedgerWriter end
local function R() return FDCP.Roster end

local REALM = "TestRealm"
local function full(n) return n .. "-" .. REALM end
local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Raider" }
-- The player (Testchar) is an officer outside the pool; Corinalt, Edda and Fenn are in the guild and not in the pool.
local GUILD = { { "Aurel", 0, "WARRIOR" }, { "Bryn", 1, "PALADIN" }, { "Corin", 3, "PRIEST" }, { "Corinalt", 3, "MAGE" },
	{ "Dara", 3, "MAGE" }, { "Edda", 3, "DRUID" }, { "Fenn", 3, "ROGUE" } }

local function guild(rank, locale)
	return function(M)
		if locale then M.player.locale = locale end
		local members = {}
		for i, m in ipairs(GUILD) do members[i] = { name = m[1], rank = m[2], class = m[3] } end
		M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = rank, members = members })
	end
end

-- The season with a night played by everybody: Aurel 2 credits, Bryn 5, Corin 9, Dara 4; Corinalt is Corin's alt.
local function bound()
	Mock.Advance(3)
	local L = FDCP.Ledger.New()
	FDCP.NightController:Bind(L)
	RC().faction = "Horde"
	local opener = Mock.guild.SetMyRank
	opener(0); Mock.Advance(3)
	assert(FDCP.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } }, startCredits = 0 }))
	local pool = { { "Aurel", "WARRIOR", 73, 2 }, { "Bryn", "PALADIN", 65, 5 }, { "Corin", "PRIEST", 257, 9 }, { "Dara", "MAGE", 63, 4 } }
	local raid = {}
	for i, m in ipairs(pool) do
		assert(RC():AddMember(full(m[1]), { class = m[2], ms1 = m[3], note = m[1] == "Corin" and "late" or nil }))
		raid[i] = full(m[1])
	end
	assert(FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" }))
	assert(LW().SetLineup(L, { raid = raid }))
	assert(LW().RecordKill(L, { encounterID = 663, instanceID = 409 }))
	Mock.Advance(60)
	assert(FDCP.NightController:Close())
	for _, m in ipairs(pool) do assert(LW().Adjust(L, { member = full(m[1]), delta = m[4], reason = "MISTAKE" })) end
	local r = assert(RC():RequestAlt({ alt = full("Corinalt"), main = full("Corin"), faction = "Horde" }))
	assert(RC():Approve(r.id))
	Mock.Advance(5)
	return L
end

local function credits(L, n) return FDCP.Ledger.Credits(L, "S1")[full(n)] end
local function types(L, from)
	local out = {}
	for i, e in ipairs(FDCP.Ledger.Sorted(L)) do if i > from then out[#out + 1] = e.type end end
	return table.concat(out, ",")
end
local function holder(L, n) return (R().CreditHolder(L, "S1", full(n))) end
local function adjustments(L) return #FDCP.Ledger.Sorted(L, function(e) return e.type == "CREDITS_ADJUSTED" end) end

describe("a member is corrected", function()
	before_boot(guild(1))

	it("class, specs, days and note, and the ledger says who did it", function()
		local L = bound()
		local e = assert(RC():EditMember(full("Corin"), { class = "PALADIN", ms1 = 66, ms2 = 65, avail = { "WED", "MON" } }))
		eq(e.type, "ROSTER_CHANGED"); eq(e.author, full("Testchar"))
		local m = R().Get(L, "S1", full("Corin"))
		eq(m.class, "PALADIN"); eq(m.ms1, 66); eq(m.ms2, 65); eq(m.role, "TANK"); deepEq(m.avail, { "MON", "WED" })
		isNil(m.note, "a field left empty is cleared")
		eq(m.status, "ACTIVE"); eq(credits(L, "Corin"), 9); deepEq(m.alts, { full("Corinalt") })
		local again, code = RC():EditMember(full("Corin"), { class = "PALADIN", ms1 = 66, ms2 = 65, avail = { "MON", "WED" } })
		isNil(again); eq(code, "UNCHANGED", "the same twice is written once")
		local bad, why = RC():EditMember(full("Corin"), { class = "PALADIN", ms1 = 257 })
		isNil(bad); eq(why, "SPEC_CLASS")
	end)

	it("only by who manages the roster", function()
		local L = bound()
		Mock.guild.SetMyRank(3); Mock.Advance(3)
		local n = FDCP.Ledger.Count(L)
		for _, try in ipairs({
			function() return RC():EditMember(full("Corin"), { class = "PRIEST", ms1 = 258 }) end,
			function() return RC():SetStatus(full("Corin"), "INACTIVE") end,
			function() return RC():UnlinkAlt(full("Corinalt")) end,
			function() return RC():ChangeMain(full("Corin"), full("Corinalt"), true) end,
			function() return RC():MainChange(full("Corin"), full("Corinalt")) end,
		}) do
			local ok, code = try()
			isNil(ok); eq(code, "RANK_TOO_LOW")
		end
		-- and the ledger itself refuses the event of a raider, also in a merge
		local other = FDCP.Ledger.New()
		assert(FDCP.Ledger.Append(other, { author = full("Dara"), ts = FDCP.Compat.ServerTime(), season = "S1",
			type = "MEMBER_UNLINKED_ALT", payload = { alt = full("Corinalt"), main = full("Corin") } }))
		eq(FDCP.PermissionService:Merge(L, FDCP.Ledger.Since(other)).refused[1].code, "RANK_TOO_LOW")
		eq(FDCP.Ledger.Count(L), n)
	end)
end)

describe("out of the roster and back", function()
	before_boot(guild(1))

	it("keeps the credits, leaves the pool and the basis of who joins late", function()
		local L = bound()
		eq(RC():JoinCredits(full("Edda")), 2, "the fewest is Aurel")
		assert(RC():SetStatus(full("Aurel"), "INACTIVE"))
		eq(RC():Pool().total, 3)
		eq(credits(L, "Aurel"), 2)
		eq(RC():JoinCredits(full("Edda")), 4, "who left is not in the roster: the fewest is Dara")
		local again, code = RC():SetStatus(full("Aurel"), "INACTIVE")
		isNil(again); eq(code, "UNCHANGED")
		local new, why = RC():AddMember(full("Aurel"), { class = "WARRIOR", ms1 = 73 })
		isNil(new); eq(why, "ALREADY_JOINED", "nobody comes back as new")
		assert(RC():SetStatus(full("Aurel"), "ACTIVE"))
		eq(credits(L, "Aurel"), 2); eq(RC():Pool().total, 4)
	end)

	it("works for a member without a declaration too", function()
		local L = bound()
		assert(LW().JoinUndeclared(L, { member = full("Fenn"), faction = "Horde", decl = { class = "ROGUE" } }))
		assert(RC():SetStatus(full("Fenn"), "INACTIVE"))
		eq(R().Get(L, "S1", full("Fenn")).status, "INACTIVE")
		assert(RC():SetStatus(full("Fenn"), "TRIAL"))
		assert(RC():EditMember(full("Fenn"), { class = "ROGUE", ms1 = 260 }))
		eq(R().Get(L, "S1", full("Fenn")).ms1, 260)
	end)

	it("does not rewrite the nights already played, and costs no absence", function()
		local L = bound()
		local before = FDCP.Nights.Attendance(L, "S1").members[full("Dara")]
		assert(RC():SetStatus(full("Dara"), "INACTIVE"))
		deepEq(FDCP.Nights.Attendance(L, "S1").members[full("Dara")], before)
		-- a night while Dara is out: nothing to attend, no penalty, also once back
		Mock.Advance(60)
		Mock.guild.SetMyRank(1); Mock.Advance(3)
		local night = assert(FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" }))
		assert(LW().RecordKill(L, { encounterID = 663, instanceID = 409 }))
		Mock.Advance(60)
		assert(FDCP.NightController:Close())
		Mock.Advance(5)
		assert(RC():SetStatus(full("Dara"), "ACTIVE"))
		eq(FDCP.Nights.Attendance(L, "S1").members[full("Dara")].possible, before.possible)
		for _, x in ipairs(assert(FDCP.Absence.Propose(L, "S1", night.id)).entries) do
			truthy(x.member ~= full("Dara"), "out of the roster when the night opened")
		end
	end)

	it("a request of who is out is answered with the reason", function()
		bound()
		assert(RC():SetStatus(full("Dara"), "INACTIVE"))
		local r, code = RC():RequestJoin({ member = full("Dara"), from = full("Dara"), ms1 = 63 })
		isNil(r); eq(code, "INACTIVE")
		contains(RW().ErrorText(code), "officer")
		-- it may ask to be an alt: an officer decides
		local alt = assert(RC():RequestAlt({ alt = full("Dara"), main = full("Bryn"), from = full("Dara") }))
		assert(RC():Approve(alt.id))
	end)
end)

describe("an alt is unlinked", function()
	before_boot(guild(1))

	it("it no longer uses the credits of that main, and what it won stays charged", function()
		local L = bound()
		assert(FDCP.Ledger.Append(L, { author = full("Aurel"), ts = FDCP.Compat.ServerTime(), season = "S1", type = "ITEM_AWARDED",
			payload = { member = full("Corin"), char = full("Corinalt"), item = 19003, cost = 3, response = "MS" } }))
		eq(credits(L, "Corin"), 12)
		Mock.Advance(5)
		local e = assert(RC():UnlinkAlt(full("Corinalt")))
		eq(e.type, "MEMBER_UNLINKED_ALT"); eq(e.author, full("Testchar"))
		deepEq(e.payload, { alt = full("Corinalt"), main = full("Corin") })
		isNil(holder(L, "Corinalt")); eq(credits(L, "Corin"), 12); isNil(credits(L, "Corinalt"))
		deepEq(R().Get(L, "S1", full("Corin")).alts, {})
		local again, code = RC():UnlinkAlt(full("Corinalt"))
		isNil(again); eq(code, "NOT_LINKED", "a double click writes once")
		contains(RW().ErrorText(code), "alt")
	end)

	it("and linked again, to the same main or to another, gains nothing", function()
		local L = bound()
		local function link(main)
			Mock.Advance(5)
			assert(RC():Approve(assert(RC():RequestAlt({ alt = full("Corinalt"), main = full(main) })).id))
			eq(holder(L, "Corinalt"), full(main))
		end
		for _, main in ipairs({ "Corin", "Bryn" }) do
			Mock.Advance(5)
			assert(RC():UnlinkAlt(full("Corinalt")))
			link(main)
		end
		eq(credits(L, "Corin"), 9); eq(credits(L, "Bryn"), 5); isNil(credits(L, "Corinalt"))
		-- the window of an officer who saw the old link: the other main is not what they confirmed
		local stale, code = RC():UnlinkAlt(full("Corinalt"), full("Corin"))
		isNil(stale); eq(code, "NOT_LINKED")
	end)
end)

describe("a player changes main", function()
	before_boot(guild(1))

	it("to an alt: it starts as a late joiner, the old main is out with its past, nothing is adjusted", function()
		local L = bound()
		local n, adj = FDCP.Ledger.Count(L), adjustments(L)
		local plan = assert(RC():MainChange(full("Corin"), full("Corinalt")))
		eq(plan.before, 9); eq(plan.after, 2, "the fewest of the roster"); falsy(plan.returning)
		eq(FDCP.Ledger.Count(L), n, "the preview writes nothing")
		local done = assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))
		eq(#done, 4)
		eq(types(L, n), "MEMBER_UNLINKED_ALT,MEMBER_JOINED,ROSTER_CHANGED,MEMBER_LINKED_ALT")
		eq(credits(L, "Corinalt"), 2); eq(credits(L, "Corin"), 9); eq(adjustments(L), adj)
		local st = R().State(L, "S1")
		eq(st.members[full("Corinalt")].status, "ACTIVE"); eq(st.members[full("Corinalt")].class, "MAGE")
		eq(st.members[full("Corin")].status, "INACTIVE")
		eq(holder(L, "Corin"), full("Corinalt"), "the old main is an alt of the new one")
		deepEq(st.members[full("Corinalt")].alts, { full("Corin") })
		-- who reads the roster sees one main
		eq(RC():Pool().total, 4)
		local roster = FDCP.SessionContext.Roster(L, "S1")
		eq(roster.main[full("Corin")], full("Corinalt")); eq(roster.credits[full("Corin")], 2)
		isNil(roster.inactive[full("Corin")], "as an alt it rolls")
		eq(FDCP.CreditTable.Build(L, "S1").rows[1].member, full("Aurel"))
		-- a second click, or the same change by another officer
		local again, code = RC():ChangeMain(full("Corin"), full("Corinalt"), true)
		isNil(again); eq(code, "IS_ALT")
		eq(FDCP.Ledger.Count(L), n + 4)
	end)

	it("to a character outside the pool, without the old main as an alt: its other alts follow the player", function()
		local L = bound()
		local done = assert(RC():ChangeMain(full("Corin"), full("Edda"), false))
		truthy(#done >= 3)
		eq(credits(L, "Edda"), 2)
		eq(R().Get(L, "S1", full("Edda")).class, "DRUID")
		isNil(R().State(L, "S1").alts[full("Corin")])
		truthy(FDCP.SessionContext.Roster(L, "S1").inactive[full("Corin")], "out of the roster: no roll")
		eq(holder(L, "Corinalt"), full("Edda"))
		local again, code = RC():ChangeMain(full("Corin"), full("Edda"), false)
		isNil(again); eq(code, "INACTIVE")
	end)

	it("and back: it has the credits it left with", function()
		local L = bound()
		assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))
		Mock.Advance(5)
		assert(LW().Adjust(L, { member = full("Corinalt"), delta = 3, reason = "MISTAKE" }))
		local plan = assert(RC():MainChange(full("Corinalt"), full("Corin")))
		truthy(plan.returning); eq(plan.before, 5); eq(plan.after, 9)
		Mock.Advance(5)
		assert(RC():ChangeMain(full("Corinalt"), full("Corin"), true))
		eq(credits(L, "Corin"), 9); eq(credits(L, "Corinalt"), 5)
		eq(holder(L, "Corinalt"), full("Corin")); eq(holder(L, "Corin"), full("Corin"))
		eq(R().Get(L, "S1", full("Corin")).status, "ACTIVE")
	end)

	it("the old main comes back in only once it is no alt any more", function()
		local L = bound()
		assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))
		Mock.Advance(5)
		local e, code = RC():SetStatus(full("Corin"), "ACTIVE")
		isNil(e); eq(code, "IS_ALT")
		assert(RC():UnlinkAlt(full("Corin")))
		Mock.Advance(5)
		assert(RC():SetStatus(full("Corin"), "ACTIVE"))
		eq(credits(L, "Corin"), 9); eq(holder(L, "Corin"), full("Corin"))
	end)

	it("keeps the trial, and refuses what is not a change of main", function()
		local L = bound()
		assert(RC():SetStatus(full("Dara"), "TRIAL"))
		Mock.Advance(5)
		for _, case in ipairs({ { "Edda", "Fenn", "NOT_MEMBER" }, { "Corinalt", "Fenn", "IS_ALT" }, { "Dara", "Bryn", "ALREADY_JOINED" },
			{ "Dara", "Corinalt", "ALREADY_LINKED" }, { "Dara", "Dara", "member" } }) do
			local p, code = RC():MainChange(full(case[1]), full(case[2]))
			isNil(p); eq(code, case[3], case[1] .. " to " .. case[2])
			isNil(RC():ChangeMain(full(case[1]), full(case[2]), true))
		end
		assert(RC():ChangeMain(full("Dara"), full("Fenn"), true))
		eq(R().Get(L, "S1", full("Fenn")).status, "TRIAL")
	end)

	it("before the first night everybody starts with the credits of the season", function()
		Mock.guild.SetMyRank(0); Mock.Advance(3)
		local L = FDCP.Ledger.New()
		FDCP.NightController:Bind(L)
		assert(FDCP.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } }, startCredits = 3 }))
		assert(RC():AddMember(full("Corin"), { class = "PRIEST", ms1 = 257 }))
		assert(LW().Adjust(L, { member = full("Corin"), delta = 4, reason = "MISTAKE" }))
		local plan = assert(RC():MainChange(full("Corin"), full("Edda")))
		eq(plan.before, 7); eq(plan.after, 3)
		assert(RC():ChangeMain(full("Corin"), full("Edda"), true))
		eq(credits(L, "Edda"), 3)
	end)

	it("a night that is open follows: the player counts once", function()
		local L = bound()
		local night = assert(FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" }))
		Mock.group.Set({ raid = true, members = { { name = "Testchar" }, { name = "Corin", inGuild = true, class = "PRIEST" } } })
		Mock.Advance(3)
		eq(FDCP.Nights.Lineup(L, night.id)[full("Corin")], "RAID")
		assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))   -- the player is still on the old main
		FDCP.NightController:Sync()
		local states = FDCP.Nights.Lineup(L, night.id)
		eq(states[full("Corinalt")], "RAID"); eq(states[full("Corin")], "ABSENT")
		Mock.Advance(60)
		assert(FDCP.NightController:Close())
		for _, x in ipairs(assert(FDCP.Absence.Propose(L, "S1", night.id)).entries) do
			truthy(x.member ~= full("Corin") and x.member ~= full("Corinalt"), "no penalty for " .. x.member)
		end
	end)

	it("the public API and the council's list know one main", function()
		bound()
		assert(RC():ChangeMain(full("Corin"), full("Corinalt"), true))
		local m = FDCP.PublicAPI:Member(full("Corin"))
		eq(m.name, full("Corinalt")); truthy(m.viaAlt)
		eq(FDCP.PublicAPI:Credits(full("Corin")).credits, 2)
		for _, e in ipairs(FDCP.PublicAPI:Pool()) do truthy(e.name ~= full("Corin")) end
		for _, n in ipairs(FDCP.CouncilService:Pool()) do truthy(n ~= full("Corin")) end
	end)
end)

for _, locale in ipairs({ "enUS", "itIT" }) do
	describe("the windows in " .. locale, function()
		before_boot(guild(1, locale))

		local function open()
			local L = bound()
			Mock.guild.SetMyRank(1); Mock.Advance(3)
			Mock.Slash("/fdcp")
			RW():Refresh()
			return L, RW().pool
		end
		local function edit(name)
			local d = assert(RF():OpenEdit())
			truthy(d.list:Select(full(name)))
			return d
		end

		it("the button opens the members, the form holds what is declared, Save writes it", function()
			local L, pool = open()
			truthy(pool.edit:IsShown())
			pool.edit:Click()
			local d = RF().form
			truthy(d:IsShown()); eq(d.list:Count(), 4)
			falsy(d.ok:IsEnabled(), "nobody is chosen yet")
			d.list:Select(full("Corin"))
			eq(d.classPick:Selected(), "PRIEST"); eq(d.ms1:Value(), 257); eq(d.note:GetText(), "late")
			truthy(d.ok:IsEnabled())
			d.ms1:Pick(258); d.days:Pick("MON")
			d.ok:Click()
			falsy(d:IsShown())
			local m = R().Get(L, "S1", full("Corin"))
			eq(m.ms1, 258); eq(m.role, "DAMAGER"); deepEq(m.avail, { "MON" }); eq(m.note, "late")
			contains(pool.message:GetText(), "Corin")
			-- another class: its specs to choose again
			d = edit("Corin")
			d.classPick:Select("PALADIN")
			falsy(d.ok:IsEnabled())
			d.ms1:Pick(70)
			d.ok:Click()
			eq(R().Get(L, "S1", full("Corin")).class, "PALADIN")
		end)

		it("a click on a player's row opens the same form on them", function()
			local _, pool = open()
			local row = pool.cards.HEALER.rows[1]
			Mock.RunScript(row, "OnMouseUp", "LeftButton")
			truthy(RF().form:IsShown())
			eq(RF().form.member, row.member)
		end)

		it("out and back in, each with its confirmation", function()
			local L = open()
			local d = edit("Dara")
			d.status:Click()
			local c = RF().confirm
			truthy(c:IsShown()); contains(c.body:GetText(), "Dara"); contains(c.body:GetText(), "4")
			eq(R().Get(L, "S1", full("Dara")).status, "ACTIVE", "nothing before the confirmation")
			c.ok:Click()
			eq(R().Get(L, "S1", full("Dara")).status, "INACTIVE")
			local n = FDCP.Ledger.Count(L)
			c.ok:Click()
			eq(FDCP.Ledger.Count(L), n, "a double click writes once")
			d = edit("Dara")
			falsy(d.main:IsEnabled(), "who is out has no main to change")
			eq(d.status.label:GetText(), FDCP.L["ROSTER_TAKE_BACK"])
			d.status:Click(); c.ok:Click()
			eq(R().Get(L, "S1", full("Dara")).status, "ACTIVE")
		end)

		it("unlinks the alt chosen in the list", function()
			local L = open()
			falsy(edit("Dara").unlink:IsEnabled(), "no alts")
			local d = edit("Corin")
			truthy(d.unlink:IsEnabled())
			d.unlink:Click()
			local p = RF().pick
			truthy(p:IsShown()); eq(p.list:Count(), 1)
			falsy(p.ok:IsEnabled())
			p.list:Select(full("Corinalt"))
			p.ok:Click()
			isNil(holder(L, "Corinalt"))
			local n = FDCP.Ledger.Count(L)
			p.ok:Click()
			eq(FDCP.Ledger.Count(L), n)
		end)

		it("changes the main with one confirmation that shows the credits before and after", function()
			local L = open()
			local d = edit("Corin")
			d.main:Click()
			local p = RF().pick
			eq(p.list.choices[1].id, full("Corinalt"), "the player's own alts first")
			truthy(p.list:Count() >= 3, "then who is outside the pool")
			truthy(p.switch:IsShown()); truthy(p.switch:IsOn(), "the old main becomes an alt, unless the officer says no")
			p.list:Select(full("Corinalt"))
			contains(p.info:GetText(), "9"); contains(p.info:GetText(), "2")
			local n = FDCP.Ledger.Count(L)
			p.ok:Click()
			local c = RF().confirm
			truthy(c:IsShown())
			for _, s in ipairs({ "Corin", "Corinalt", "9", "2" }) do contains(c.body:GetText(), s) end
			eq(FDCP.Ledger.Count(L), n)
			c.ok:Click()
			eq(credits(L, "Corinalt"), 2); eq(holder(L, "Corin"), full("Corinalt"))
			contains(RW().pool.message:GetText(), "Corinalt")
			n = FDCP.Ledger.Count(L)
			c.ok:Click()
			eq(FDCP.Ledger.Count(L), n)
		end)

		it("a member has no button, and a click on a row does nothing", function()
			local _, pool = open()
			Mock.guild.SetMyRank(3); Mock.Advance(3)
			RW():Refresh()
			falsy(pool.edit:IsShown())
			Mock.RunScript(pool.cards.HEALER.rows[1], "OnMouseUp", "LeftButton")
			falsy(RF().form and RF().form:IsShown())
		end)
	end)
end
