-- Who receives tonight's items for the guild bank and to disenchant (M11-3, App/NightReceivers.lua, issue #110): the master
-- looter chooses them in Loot > Session, for the night. Through the controllers and the window, with the real gate: without
-- a choice nothing goes to the bank and nobody gets the item for free; with one, that character receives it at no cost.
local function SC() return FDCP.SessionController end
local function NR() return FDCP.NightReceivers end
local function Lg() return FDCP.Ledger end
local function W() return FDCP.MLSession end
local function ui() return W().ui end
local function pick() return W().pick end
local function L(key) return FDCP.L[key] end

local REALM = "Camelot"
local function full(n) return n .. "-" .. REALM end
local function link(id) return "|cffa335ee|Hitem:" .. id .. "::::::::70:::::|h[Item " .. id .. "]|h|r" end
local BOSS_GUID = "Creature-0-3-2000-1-11502-0000A1B2C3"
-- The ring binds on pickup, the mantle on equip.
local ITEMS = {
	ring = { id = 19003, name = "Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0 },
	mantle = { id = 19006, name = "Mantle", equipLoc = "INVTYPE_SHOULDER", classID = 4, subclassID = 4, bindType = 2 },
}

-- Dara is the Guild Master and the master looter; Aurel, Bryn and Dara are in the pool, Corin and Edda are not.
local RAID = { "Aurel", "Bryn", "Corin", "Edda" }
local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Raider" }
local function setup(M)
	M.player.name, M.player.realm, M.player.classFile = "Dara", REALM, "WARRIOR"
	for _, d in pairs(ITEMS) do
		M.items.Add{ id = d.id, link = link(d.id), name = d.name, quality = 4, equipLoc = d.equipLoc, classID = d.classID,
			subclassID = d.subclassID, bindType = d.bindType }
	end
	local members = {}
	for _, n in ipairs(RAID) do members[#members + 1] = { name = n, rank = 3, class = "WARRIOR" } end
	M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = members })
end

local function raid(names)
	local members = {}
	for i, n in ipairs(names) do members[i] = { name = n, inGuild = true } end
	Mock.group.Set({ raid = true, members = members })
	Mock.Advance(2)
end

local function has(list, v) for _, x in ipairs(list or {}) do if x == v then return true end end return false end
local function copy(v)
	if type(v) ~= "table" then return v end
	local c = {}
	for k, x in pairs(v) do c[k] = copy(x) end
	return c
end

local function bench(opts)
	opts = opts or {}
	Mock.Advance(3)   -- the guild roster is read: the gate knows the ranks
	local b = { L = Lg().New(), store = {} }
	FDCP.NightController:Bind(b.L)
	SC():Bind(nil, b.store)
	FDCP.AddonCheck.StateOf = function() return "ACTIVE" end
	local slots = {}
	for i, key in ipairs(opts.items or { "ring" }) do
		slots[i] = { link = link(ITEMS[key].id), name = ITEMS[key].name, quality = 4, sources = { BOSS_GUID, 1 } }
	end
	Mock.loot.Set{ method = "master", masterLooter = true, threshold = 3, slots = slots,
		candidates = { "Aurel", "Bryn", "Corin", "Dara", "Edda" } }
	Mock.encounter.Set({ instance = { name = "Molten Core", type = "raid", difficultyID = 14, difficultyName = "Normal",
		maxPlayers = 40, instanceID = 409 } })
	raid(RAID)
	assert(FDCP.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } }, startCredits = 0 }))
	if opts.rules then
		local config = FDCP.Rules.WithDefaults(nil)
		opts.rules(config)
		assert(FDCP.LedgerWriter.ChangeRules(b.L, { rules = config, confirmed = true }))
	end
	for _, n in ipairs({ "Aurel", "Bryn", "Dara" }) do
		assert(FDCP.RosterController:AddMember(full(n), { class = "WARRIOR", ms1 = 71 }))
	end
	FDCP.MainWindow:Open("loot")
	function b.s() return SC().session end
	function b.item(i) local s = b.s(); return s.items[i or s.active] end
	function b.collect()
		Mock.encounter.Start(601, "Boss")
		Mock.encounter.End(601, "Boss", true)
		b.s().rules.session.buttonRollsOnly = false   -- typed rolls (test_button_rolls.lua has the button)
		Mock.loot.Open()
	end
	function b.open() b.collect(); assert(SC():Command("START")) end
	function b.respond(name, rs)
		if name == "Dara" then return assert(FDCP.Protocol.Session:Respond(rs)) end
		local s = b.s()
		Mock.chat.Receive("FDCP1", FDCP.Codec:Encode("SRESP", { s = s.id, i = s.active, r = s.net.rounds[s.active], rs = rs }),
			"RAID", name)
	end
	-- Bryn wins the item in progress by the rules, or nobody wants it
	function b.bryn()
		b.respond("Aurel", "PASS"); b.respond("Dara", "PASS"); b.respond("Bryn", "MS")
		Mock.loot.Roll("Bryn", 50, 1, 100)
		eq(b.item().proposal.winner, full("Bryn"))
	end
	function b.nobody() for _, n in ipairs({ "Aurel", "Bryn", "Dara" }) do b.respond(n, "PASS") end end
	function b.awards() return Lg().Sorted(b.L, function(e) return e.type == "ITEM_AWARDED" end) end
	function b.unpaid()
		local credits = Lg().Credits(b.L, "S1")
		for _, n in ipairs({ "Aurel", "Bryn", "Dara" }) do eq(credits[full(n)] or 0, 0, n .. " pays nothing") end
		isNil(credits[full("Corin")]); isNil(credits[full("Edda")])
	end
	-- the choice from the window, as the master looter makes it
	function b.choose(kind, name)
		ui().receivers[kind].button:Click()
		truthy(pick():IsShown(), "the list opens")
		truthy(pick().list:Select(name and full(name) or "@nobody"), tostring(name) .. " is in the list")
		pick().ok:Click()
		falsy(pick():IsShown())
	end
	function b.reload()
		b.store = copy(b.store)
		FDCP.AddonCheck:Reset()
		SC():Reset()
		SC():Bind(nil, b.store)
	end
	return b
end
local function buttonText(kind) return ui().receivers[kind].button.label:GetText() end
local function modifyTo(id, reason)
	ui().modify:Click()
	local d = W().dlg
	local picked = d.list:Select(id)
	d.reasons:Select(reason or "OTHER")
	return d, picked
end
local function clickRow(list, id)
	list:Reveal(id)
	for _, r in ipairs(list.rows) do if r:IsShown() and r.choice and r.choice.id == id then return r:Click() end end
	error("no row " .. id)
end

describe("with nobody chosen for the night", function()
	before_boot(setup)

	it("Modify to the bank or to disenchant writes nothing, never falls back on the winner, and says where to choose", function()
		local b = bench()
		b.open()
		b.bryn()
		for target, code in pairs({ bank = "NO_BANK_CHARACTER", disenchant = "NO_DISENCHANTER" }) do
			local ok, why = SC():Command("MODIFY", { target = target, reason = "OTHER" })
			falsy(ok); eq(why, code)
			eq(b.item().proposal.winner, full("Bryn"), "the proposal is as it was"); eq(b.item().proposal.kind, "AWARD")
			falsy(b.item().intervention)
			local _, preview = SC():PreviewModify({ target = target })
			eq(preview, code)
			-- the window: the choice is off and the click says why
			local d, picked = modifyTo("@" .. target)
			falsy(picked, "the choice is off")
			clickRow(d.list, "@" .. target)
			eq(d.error:GetText(), L("RC_REFUSAL_" .. code))
			ne(d.list:Selected(), "@" .. target)
			W():CloseDialog()
		end
		eq(#b.awards(), 0)
	end)

	it("Reject to the bank or to disenchant is off too, and the proposal stays", function()
		local b = bench()
		b.open()
		b.bryn()
		for what, code in pairs({ BANK = "NO_BANK_CHARACTER", DISENCHANT = "NO_DISENCHANTER" }) do
			local ok, why = SC():Command("REJECT", { ["then"] = what })
			falsy(ok); eq(why, code)
			eq(b.item().proposal.winner, full("Bryn"))
			ui().reject:Click()
			falsy(W().dlg.list:Select(what))
			clickRow(W().dlg.list, what)
			eq(W().dlg.error:GetText(), L("RC_REFUSAL_" .. code))
			W():CloseDialog()
		end
		falsy(b.item().rejected)
	end)

	it("a BoE nobody wants waits: no winner, no Confirm, the reason in the window, and the item is not lost", function()
		local b = bench({ items = { "mantle" } })
		b.open()
		b.nobody()
		local p = b.item().proposal
		eq(p.kind, "BANK"); isNil(p.winner)
		truthy(has(p.flags, "NO_BANK_CHARACTER"))
		falsy(ui().main:IsShown(), "nothing to confirm")
		contains(ui().card.strip.sub:GetText(), L("RC_FLAG_NO_BANK_CHARACTER"))
		local ok, why = SC():Command("CONFIRM")
		falsy(ok); eq(why, "NO_BANK_CHARACTER")
		eq(#b.awards(), 0)
		-- the master looter may still give it to a player
		assert(SC():Command("MODIFY", { winner = full("Aurel"), reason = "OTHER" }))
		falsy(has(b.item().proposal.flags, "NO_BANK_CHARACTER"), "the award goes to a player: nothing is missing")
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.target, "member"); eq(b.awards()[1].payload.member, full("Aurel"))
	end)

	it("the automatic award waits, and goes on once somebody is chosen", function()
		local b = bench({ items = { "mantle" }, rules = function(r) r.session.awardMode = "auto" end })
		b.open()
		b.nobody()
		Mock.Advance(120)
		eq(b.s().state, "PROPOSAL"); eq(#b.awards(), 0, "no recipient is invented")
		b.choose("bank", "Corin")
		eq(b.item().proposal.winner, full("Corin"))
		eq(#b.awards(), 0, "the master looter has the usual time to step in")
		Mock.Advance(40)
		eq(#b.awards(), 1)
		eq(b.awards()[1].payload.member, full("Corin")); truthy(b.awards()[1].payload.auto)
		b.unpaid()
	end)

	it("nobody wants an item and the rules say disenchant: the same", function()
		local b = bench({ rules = function(r) r.priority.fallback = "disenchant" end })
		b.open()
		b.nobody()
		eq(b.item().proposal.kind, "DISENCHANT"); isNil(b.item().proposal.winner)
		truthy(has(b.item().proposal.flags, "NO_DISENCHANTER"))
		local ok, why = SC():Command("CONFIRM")
		falsy(ok); eq(why, "NO_DISENCHANTER")
		b.choose("disenchant", "Edda")
		falsy(has(b.item().proposal.flags, "NO_DISENCHANTER"))
		ui().main:Click()
		local e = b.awards()[1]
		eq(e.payload.target, "disenchant"); eq(e.payload.member, full("Edda")); eq(e.payload.cost, 0)
		falsy(e.payload.intervention, "it is what the rules say")
		b.unpaid()
	end)
end)

describe("with somebody chosen for the night", function()
	before_boot(setup)

	it("Modify to the bank: the award goes there at no cost, by master loot, and the raid reads the name", function()
		local b = bench()
		b.choose("bank", "Corin")   -- before the first boss; Corin is not in the roster
		eq(buttonText("bank"), "Corin")
		b.open()
		b.bryn()
		local d, picked = modifyTo("@bank")
		truthy(picked)
		contains(d.preview:GetText(), "Corin")
		d.save:Click()
		falsy(W():DialogOpen())
		eq(b.item().proposal.winner, full("Corin")); eq(b.item().proposal.cost, 0)
		ui().main:Click()
		local e = b.awards()[1]
		eq(e.payload.target, "bank"); eq(e.payload.member, full("Corin")); eq(e.payload.cost, 0)
		eq(e.payload.ruleWinner, full("Bryn")); truthy(e.payload.intervention)
		b.unpaid()
		eq(#Mock.loot.given, 1); eq(Mock.loot.given[1].candidate, 3, "Corin is the third candidate")
		contains(FDCP.Announcer:ResultLines(b.s(), 1, { winner = full("Corin"), target = "bank", cost = 0 })[1], "Corin")
		eq(#FDCP.GuildBank.Items(b.L, "S1"), 1); eq(FDCP.GuildBank.Items(b.L, "S1")[1].member, full("Corin"))
	end)

	it("the cost typed with the bank counts for nothing", function()
		local b = bench()
		b.choose("bank", "Corin")
		b.open()
		b.bryn()
		assert(SC():Command("MODIFY", { target = "bank", cost = 3, reason = "OTHER" }))
		eq(b.item().proposal.cost, 0)
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.cost, 0)
		b.unpaid()
	end)

	it("in council mode a bank proposal goes on with a Modify, at no cost (Confirm waits for a vote: issue 124)", function()
		local b = bench({ items = { "mantle" }, rules = function(r) r.session.awardMode = "council" end })
		b.choose("bank", "Corin")
		b.open()
		b.nobody()
		eq(b.item().proposal.winner, full("Corin"))
		local d = modifyTo("@bank")
		d.cost:SetText("1")   -- the card wants a change; the cost stays 0
		d.save:Click()
		falsy(W():DialogOpen())
		eq(b.item().proposal.cost, 0)
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.member, full("Corin")); eq(b.awards()[1].payload.cost, 0)
		b.unpaid()
	end)

	it("a raider who is also the bank may be the winner instead, and then pays", function()
		local b = bench({ items = { "mantle" } })
		b.choose("bank", "Aurel")
		b.open()
		b.nobody()
		eq(b.item().proposal.winner, full("Aurel"))
		for _, c in ipairs(SC():Board().candidates) do falsy(c.proposed, "the bank's item has no winner among the candidates") end
		local d = modifyTo(full("Aurel"))
		d.save:Click()
		eq(b.item().proposal.target, "member"); truthy(b.item().proposal.cost > 0)
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.target, "member")
		eq(Lg().Credits(b.L, "S1")[full("Aurel")], b.awards()[1].payload.cost)
	end)

	it("the master looter may be the one; changed with a proposal open it follows, and a confirmed item does not", function()
		local b = bench({ items = { "mantle", "ring" }, rules = function(r) r.priority.fallback = "disenchant" end })
		b.choose("bank", "Dara")
		b.choose("disenchant", "Dara")
		b.open()
		b.nobody()
		eq(b.item().proposal.winner, full("Dara"))
		assert(SC():Command("CONFIRM"))
		b.nobody()
		eq(b.item().proposal.winner, full("Dara")); eq(b.item().proposal.kind, "DISENCHANT")
		b.choose("bank", "Corin")
		b.choose("disenchant", "Edda")
		eq(b.item(1).award.member, full("Dara"), "the first item keeps whom it was given to")
		eq(FDCP.SessionFSM.Recipient(b.s(), 1), full("Dara"))
		eq(b.item(2).proposal.winner, full("Edda"))
		contains(ui().card.strip.main:GetText(), "Edda")
		b.choose("disenchant", nil)
		isNil(b.item(2).proposal.winner)
		falsy(ui().main:IsShown())
		eq(#b.awards(), 1)
	end)
end)

describe("the choice of the night", function()
	before_boot(setup)

	local function ids()
		local out = {}
		for i, c in ipairs(pick().list.choices) do out[i] = c.id end
		return out
	end

	it("lists who is in the raid, the master looter too, and only them", function()
		bench()
		ui().receivers.bank.button:Click()
		deepEq(ids(), { full("Aurel"), full("Bryn"), full("Corin"), full("Dara"), full("Edda") })
		falsy(pick().ok:IsEnabled(), "nothing is chosen alone")
		pick().cancel:Click()
		falsy(pick():IsShown())
		eq(buttonText("bank"), L("ML_RECEIVER_NONE"))
		local ok, why = NR():Choose("bank", full("Fenn"))
		falsy(ok); eq(why, "NOT_IN_RAID")
		local config = FDCP.Rules.Current(SC():Ledger())
		isNil(config.priority.bankCharacter); isNil(config.priority.disenchanter)
	end)

	it("survives a /reload of the master looter, with a session open and before the raid is read again", function()
		local b = bench({ items = { "mantle" } })
		b.choose("bank", "Corin")
		b.open()
		b.nobody()
		b.reload()
		eq(NR():Names().bank, full("Corin"))
		Mock.Advance(3)
		eq(b.item().proposal.winner, full("Corin"))
		W():Refresh()
		eq(buttonText("bank"), "Corin")
		isNil(NR():Names().disenchant)
	end)

	it("is kept when the night opens; the next night starts empty and offers it first", function()
		local b = bench()
		b.choose("bank", "Edda")
		local first = assert(FDCP.NightController:Open({}))
		eq(NR():Names().bank, full("Edda"), "chosen before the night was opened")
		assert(FDCP.NightController:Close())
		eq(NR():Names().bank, full("Edda"), "the last items may still be handed out")
		Mock.Advance(60)
		local second = assert(FDCP.NightController:Open({}))
		ne(first.id, second.id)
		isNil(NR():Names().bank)
		eq(buttonText("bank"), L("ML_RECEIVER_NONE"))
		ui().receivers.bank.button:Click()
		eq(ids()[1], full("Edda"), "last time's choice is the first of the list")
		eq(#ids(), 5, "and is there once")
		isNil(pick().list:Selected())
		contains(pick().list.choices[1].text, L("ML_RECEIVER_LAST"))
		pick().cancel:Click()
		raid({ "Aurel", "Bryn", "Corin" })
		ui().receivers.bank.button:Click()
		falsy(has(ids(), full("Edda")), "only who is in the raid")
	end)

	it("without official nights it lasts that evening", function()
		local b = bench()
		b.choose("bank", "Edda")
		Mock.Advance(5 * 3600)
		eq(NR():Names().bank, full("Edda"))
		Mock.Advance(19 * 3600)
		isNil(NR():Names().bank)
	end)

	it("another character of the same player chooses again", function()
		local b = bench()
		b.choose("bank", "Edda")
		b.store.tonight.bank.ml = full("Fenn")
		isNil(NR():Names().bank)
	end)

	it("the character leaves the raid: the master looter is told, it counts as not set, and is back with them", function()
		local b = bench({ items = { "mantle" } })
		b.choose("bank", "Corin")
		b.open()
		b.nobody()
		eq(b.item().proposal.winner, full("Corin"))
		Mock.ClearOutput()
		raid({ "Aurel", "Bryn", "Edda" })
		isNil(b.item().proposal.winner)
		truthy(has(b.item().proposal.flags, "NO_BANK_CHARACTER"))
		local _, why = SC():Command("CONFIRM")
		eq(why, "NO_BANK_CHARACTER")
		eq(#b.awards(), 0)
		local said = table.concat(Mock.PlainOutput(), "\n")
		contains(said, L("ML_RECEIVER_LEFT_BANK"):format("Corin"))
		contains(buttonText("bank"), "Corin")
		contains(buttonText("bank"), L("ML_RECEIVER_AWAY"))
		raid(RAID)
		eq(b.item().proposal.winner, full("Corin"))
		eq(buttonText("bank"), "Corin")
		assert(SC():Command("CONFIRM"))
		eq(b.awards()[1].payload.member, full("Corin"))
	end)

	it("is not offered to who is not the master looter", function()
		bench()
		truthy(ui().receivers.bank.button:IsVisible())
		Mock.loot.Set{ masterLooter = false }
		W():Refresh()
		falsy(ui().receivers.bank.button:IsVisible())
		local ok, why = NR():Choose("bank", full("Corin"))
		falsy(ok); eq(why, "NOT_MASTER_LOOTER")
	end)
end)
