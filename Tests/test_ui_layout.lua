-- The layout of the Settings tab (fix/settings-layout): every sub-tab and every page of the rules, laid out by the mock's
-- anchor engine (Tests/mock/27_layout.lua) with text metrics close to the addon's font, at the minimum and the default size
-- of the window, in English and in Italian (the longer strings), as the Guild Master (the controls on) and as a raider
-- (read-only). What is checked, for every visible text and control:
--   * it is inside its pane (nothing spills out of the window's area or over the page list);
--   * no two of them overlap (a label never runs under a control, a value is never drawn over another row);
--   * a button's text fits in the button;
--   * in a form table (Widgets.FormList) every row has its description in the left column and its value in the right one,
--     inside the row, and only whole rows are shown;
--   * after a change of page only the rows of the new page are shown, each with the one control of its field.
-- The real client was not run: the font metrics are an approximation (0.55 of the size per character, a little wider than
-- Outfit), the same layout code runs in game.
local function SW() return FDCP.SettingsWindow end
local function RF() return FDCP.RuleFields end

local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Raider", "Initiate" }
local SIZES = { min = { 900, 560 }, default = { 960, 640 } }
local EPS = 0.5

local function setup(locale, myRank)
	return function(Mock)
		Mock.textScale = 0.55
		Mock.player.locale = locale
		Mock.guild.Set({ name = "Keepers", ranks = RANKS, myRank = myRank, members = {
			{ name = "Aurel", rank = 0 }, { name = "Bryn", rank = 1 }, { name = "Corin", rank = 3 },
		} })
	end
end

-- The client runs OnSizeChanged when a frame's size changes: the mock does not, so the test does it after a resize.
local function sized(frame)
	local fn = frame:GetScript("OnSizeChanged")
	if fn then fn(frame, frame:GetWidth(), frame:GetHeight()) end
	for _, child in ipairs(frame._children) do sized(child) end
end

local function openSettings(size)
	Mock.Slash("/fdcp")
	FDCP.MainWindow:SelectTab("settings")
	local f = FDCP.MainWindow.frame
	f:SetSize(size[1], size[2])
	sized(f)
	Mock.FinishAnimations()
	return SW().root
end

local function rect(w)
	local l, b, width, height = Mock.Rect(w)
	if not l then return nil end
	return { l = l, b = b, r = l + width, t = b + height, w = width, h = height }
end

local function describeWidget(w)
	if w._type == "FontString" then return "text '" .. tostring(w._text) .. "'" end
	local label = w.label and w.label._text
	return w._type .. (label and (" '" .. label .. "'") or "") .. (w.field and (" of " .. w.field.id) or "")
end

-- The visible texts and controls under `root`.
local CONTROL = { Button = true, CheckButton = true, EditBox = true }
local function content(root)
	local out = {}
	local function walk(w)
		if not w:IsVisible() then return end
		if CONTROL[w._type] then out[#out + 1] = w end
		for _, r in ipairs(w._regions) do
			if r._type == "FontString" and r:IsVisible() and (r._text or "") ~= "" then out[#out + 1] = r end
		end
		for _, c in ipairs(w._children) do walk(c) end
	end
	walk(root)
	return out
end

local function ancestor(a, b)
	local p = b._parent
	while p do
		if p == a then return true end
		p = p._parent
	end
	return false
end

local function inside(inner, outer) return inner.l >= outer.l - EPS and inner.r <= outer.r + EPS and inner.b >= outer.b - EPS and inner.t <= outer.t + EPS end
local function overlap(a, b) return math.min(a.r, b.r) - math.max(a.l, b.l) > EPS and math.min(a.t, b.t) - math.max(a.b, b.b) > EPS end

-- Every problem of the visible layout of `pane`, as lines.
local function problems(pane, where)
	local out = {}
	local box = rect(pane)
	local items = content(pane)
	local rects = {}
	for i, w in ipairs(items) do
		local r = rect(w)
		rects[i] = r
		if not r then
			out[#out + 1] = where .. ": " .. describeWidget(w) .. " has no position"
		elseif not inside(r, box) then
			out[#out + 1] = ("%s: %s is outside its pane (%.0f..%.0f x %.0f..%.0f)"):format(where, describeWidget(w), r.l - box.l, r.r - box.l, box.t - r.t, box.t - r.b)
		end
		-- the text of a button fits in it
		if r and w._type == "FontString" and w._parent and CONTROL[w._parent._type] and w._parent._type ~= "EditBox" then
			local pr = rect(w._parent)
			if pr and not inside(r, pr) then out[#out + 1] = where .. ": the " .. describeWidget(w) .. " does not fit in its button" end
		end
	end
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			if rects[i] and rects[j] and not ancestor(a, b) and not ancestor(b, a) and overlap(rects[i], rects[j]) then
				out[#out + 1] = where .. ": " .. describeWidget(a) .. " overlaps " .. describeWidget(b)
			end
		end
	end
	return out
end

-- The rows of a FormList: description left, value right, inside the row; rows inside the list; whole rows only.
local function formProblems(list, where)
	local out = {}
	local lr = rect(list)
	local _, valueX = list:Columns()
	for i = 1, list.count do
		local row = list.rows[i]
		if row:IsShown() then
			local rr, label = rect(row), rect(row.label)
			if not inside(rr, lr) then out[#out + 1] = where .. ": row " .. i .. " is not inside the table" end
			if not inside(label, rr) then out[#out + 1] = where .. ": the description of row " .. i .. " is taller or wider than its row" end
			local c = row.control and rect(row.control)
			if c then
				if not inside(c, rr) then out[#out + 1] = where .. ": the value of row " .. i .. " is not inside its row" end
				if math.abs(c.l - (lr.l + valueX)) > EPS then out[#out + 1] = where .. ": the value of row " .. i .. " is not in the value column" end
				if label.r > c.l + EPS then out[#out + 1] = where .. ": the description of row " .. i .. " runs under its value" end
			end
		end
	end
	return out
end

local function report(list)
	if #list > 0 then error(#list .. " layout problems:\n  " .. table.concat(list, "\n  "), 0) end
end

-- Every page of the rules, then every other sub-tab, at one size.
local function checkAll(size, label)
	local root = openSettings(SIZES[size])
	local found = {}
	local function add(list) for _, p in ipairs(list) do found[#found + 1] = p end end
	for _, sub in ipairs(SW().SUBTABS) do
		root.sub:Select(sub)
		SW():Refresh()
		Mock.FinishAnimations()
		local pane = root.panes[sub]
		if sub == "rules" or sub == "site" then
			local form = sub == "rules" and SW().rules or SW().site
			for _, page in ipairs(form.pages) do
				if form.list then form.list:Select(page) else form:SetPage(page) end
				local where = ("%s %s %s/%s"):format(label, size, sub, page)
				-- every row of the page, scrolled into view one screen at a time
				local seen, guard = {}, 0
				repeat
					add(problems(pane, where))
					add(formProblems(form.form, where))
					for i = 1, form.form.count do if form.form.rows[i]:IsShown() then seen[i] = true end end
					local before = form.form:Offset()
					form.form:Scroll(1)   -- a row at a time
					guard = guard + 1
				until form.form:Offset() == before or guard > 40
				for i = 1, #form.fields do
					if not seen[i] then found[#found + 1] = where .. ": row " .. i .. " (" .. form.fields[i].id .. ") can never be seen" end
				end
				form.form:ScrollTo(0)
			end
		else
			add(problems(pane, ("%s %s %s"):format(label, size, sub)))
			if pane.form then add(formProblems(pane.form, ("%s %s %s"):format(label, size, sub))) end
		end
	end
	report(found)
end

for _, locale in ipairs({ "enUS", "itIT" }) do
	for _, who in ipairs({ { "the Guild Master", 0 }, { "a raider", 3 } }) do
		describe("the Settings layout in " .. locale .. " for " .. who[1], function()
			before_boot(setup(locale, who[2]))
			for _, size in ipairs({ "min", "default" }) do
				it("has no overlap and nothing outside its pane at the " .. size .. " size", function()
					checkAll(size, locale .. " " .. who[1])
				end)
			end
		end)
	end
end

describe("the pages of the rules", function()
	before_boot(setup("enUS", 3))

	it("show only the rows of the page, each with the one control of its field, after any change of page", function()
		openSettings(SIZES.min)
		local root = SW().root
		root.sub:Select("rules")
		local form = SW().rules
		-- every page after every other one (the rows are pooled across the pages)
		for _, from in ipairs(form.pages) do
			for _, to in ipairs(form.pages) do
				form.list:Select(from)
				form.form:Scroll(1000)
				form.list:Select(to)
				if from ~= to then eq(form.form:Offset(), 0, to .. " starts at the top") end
				local fields = RF().Page(to)
				eq(form.form.count, #fields, to .. " has a row per field")
				for i, row in ipairs(form.form.rows) do
					if i > #fields then
						falsy(row:IsShown(), ("%s -> %s: row %d of the page before is hidden"):format(from, to, i))
					else
						local kind = fields[i].kind
						local want = (kind == "bool" and row.switch) or (kind == "choice" and row.select) or row.edit
						eq(row.field, fields[i], to .. " row " .. i .. " has its field")
						for _, c in ipairs({ row.switch, row.select, row.edit }) do
							if c then eq(c:IsShown(), c == want, ("%s -> %s: row %d shows only its own control"):format(from, to, i)) end
						end
						if kind ~= "bool" and not fields[i].wide then
							local expected = kind == "choice" and FDCP.RulesForm.CHOICE_W or FDCP.RulesForm.NUMBER_W
							eq(want:GetWidth(), expected, ("%s -> %s: row %d has the width of its kind"):format(from, to, i))
						end
					end
				end
			end
		end
	end)

	it("scroll with the mouse wheel, a whole row at a time, and say so with a bar", function()
		openSettings(SIZES.min)
		SW().root.sub:Select("rules")
		local form = SW().rules
		form.list:Select("readiness")
		local list = form.form
		truthy(list:ContentHeight() > list:GetHeight(), "the readiness page is longer than the view")
		truthy(list.thumb:IsShown(), "the scroll bar shows")
		falsy(list.rows[#form.fields]:IsShown(), "the last row is below the view")
		list:GetScript("OnMouseWheel")(list, -1)
		truthy(list:Offset() > 0, "the wheel scrolls")
		eq(list:Offset(), list.places[2].y, "a notch moves a row")
		for _ = 1, 30 do list:GetScript("OnMouseWheel")(list, -1) end
		truthy(list.rows[#form.fields]:IsShown(), "the last row can be reached")
		form.list:Select("upgrade")
		falsy(list.thumb:IsShown(), "a short page has no bar")
	end)
end)

describe("the disabled look of the buttons", function()
	before_boot(setup("enUS", 3))

	it("draws a primary button that is off flat and readable, and gives it its colours back", function()
		local b = FDCP.Widgets.Button(UIParent, { text = "Apply", style = "primary" })
		b:SetEnabled(false)
		eq(b:GetAlpha(), 1, "not faded: its text stays readable")
		local r, g, bl = FDCP.Theme.Color("text-3")
		local tr, tg, tb = b.label:GetTextColor()
		deepEq({ tr, tg, tb }, { r, g, bl }, "the text is text-3")
		r, g, bl = FDCP.Theme.Color("surface-3")
		tr, tg, tb = b.fill:GetVertexColor()
		deepEq({ tr, tg, tb }, { r, g, bl }, "the shape is surface-3")
		b:SetEnabled(true)
		r, g, bl = FDCP.Theme.Color("on-accent")
		tr, tg, tb = b.label:GetTextColor()
		deepEq({ tr, tg, tb }, { r, g, bl }, "on again: the text of the accent")
	end)

	it("widens a button whose text is longer than its width", function()
		local b = FDCP.Widgets.Button(UIParent, { text = "A very long caption for a small button", style = "secondary", width = 80 })
		truthy(b:GetWidth() >= b.label:GetStringWidth() + 28)
		b:SetLabel("Ok")
		eq(b:GetWidth(), 80, "back to its width with a short text")
	end)
end)

-- The player's loot popup (UI/Windows/MemberLootPopup.lua): every hint, with and without the upgrade badge and the
-- player's place in the queue, two cards stacked, at the narrowest and the default width, in English and in Italian.
-- The board is stubbed (App/PopupBoard.lua is tested in test_ui_popup.lua): the cards are the ones it can give.
local function P() return FDCP.MemberLootPopup end

local LONG_ITEM = { id = 19501, link = "|cffa335ee|Hitem:19501::::::::70:::::|h[Stormrider's Eternal Crown of the Burning Legion]|h|r", name = "Stormrider's Eternal Crown of the Burning Legion", quality = 4,
	equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 4, type = "Armor", subType = "Plate", level = 76 }
local SHORT_ITEM = { id = 19502, link = "|cff0070dd|Hitem:19502::::::::70:::::|h[Band]|h|r", name = "Band", quality = 3, equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0,
	type = "Armor", subType = "Miscellaneous", level = 60 }

local function popupCard(over)
	local d = { key = "1:1", itemID = LONG_ITEM.id, kind = "ROLL", stage = "TIER", boss = "High Priestess Arlokk of the Old Ones",
		hint = "CHOOSE", rollMin = 1, rollMax = 100, credits = 12.5, position = 3, cost = 2, category = "weapon",
		remaining = 27, upgrade = { ms = { verdict = "MAJOR", code = "EMPTY_SLOT" } },
		buttons = { { code = "PASS", enabled = true }, { code = "MS", roll = true, enabled = true },
			{ code = "OS", roll = true, enabled = true } } }
	for k, v in pairs(over or {}) do d[k] = v end
	return d
end

local function showPopup(cards, width)
	FDCP.PopupBoard.Build = function() return { cards = cards } end
	P():Refresh()
	local f = P().frame
	f:SetWidth(width)
	sized(f)
	P():Layout()
	return f
end

-- The popup's grip sticks out of its right edge on purpose: it is not content.
local function popupProblems(f, where)
	f.grip:Hide()
	local out = problems(f, where)
	f.grip:Show()
	for i, c in ipairs(P().cards) do
		if c:IsShown() then
			-- the buttons stay on the card, side by side or one under the other, never on one another
			for _, b in pairs(c.buttons) do
				if b:IsShown() then
					local br, cr = rect(b), rect(c)
					if br.r > cr.r - 16 + EPS or br.l < cr.l + 16 - EPS then out[#out + 1] = where .. ": card " .. i .. " button " .. b.code .. " is outside the card's padding" end
				end
			end
		end
	end
	return out
end

for _, locale in ipairs({ "enUS", "itIT" }) do
	describe("the loot popup layout in " .. locale, function()
		before_boot(function(M)
			setup(locale, 3)(M)
			M.items.Add(LONG_ITEM)
			M.items.Add(SHORT_ITEM)
			_G.INVTYPE_HEAD, _G.INVTYPE_FINGER = "Head", "Finger"
		end)

		it("has no overlap and nothing outside the card, for every hint, at the narrowest and the default width", function()
			local found = {}
			local function add(list) for _, p in ipairs(list) do found[#found + 1] = p end end
			local variants = {}
			for code in pairs(P().HINTS) do
				variants[#variants + 1] = { name = code, card = popupCard({ hint = code }) }
			end
			table.sort(variants, function(a, b) return a.name < b.name end)
			variants[#variants + 1] = { name = "rolled", card = popupCard({ hint = "ROLLED", rolled = true,
				buttons = { { code = "PASS" }, { code = "MS", roll = true, selected = true }, { code = "OS", roll = true } } }) }
			variants[#variants + 1] = { name = "short", card = popupCard({ itemID = SHORT_ITEM.id, boss = nil, upgrade = nil,
				credits = nil, position = nil, council = true, category = nil }) }
			variants[#variants + 1] = { name = "paused reroll", card = popupCard({ kind = "REROLL", hint = "REROLL", paused = true,
				buttons = { { code = "MS", roll = true, enabled = true } } }) }
			for _, width in ipairs({ P().MIN_W, P().DEFAULT_W, P().MAX_W }) do
				for _, v in ipairs(variants) do
					local f = showPopup({ v.card }, width)
					add(popupProblems(f, ("%s %d %s"):format(locale, width, v.name)))
				end
				-- two rounds open: the cards are stacked, the second one under the first
				local f = showPopup({ popupCard(), popupCard({ key = "1:2", itemID = SHORT_ITEM.id, hint = "LATER" }) }, width)
				add(popupProblems(f, ("%s %d two cards"):format(locale, width)))
			end
			-- the timer turns into "Paused" without a new layout: the eyebrow still stops before it
			local f = showPopup({ popupCard() }, P().MIN_W)
			P().board.cards[1].paused = true
			FDCP.PopupBoard.Build = function() return { cards = { popupCard({ paused = true }) } } end
			P():RefreshTimer()
			add(popupProblems(f, locale .. " paused by the ticker"))
			report(found)
		end)

		it("shares the row among the buttons by what their texts need, and stacks them when even that is too wide", function()
			local function fake(text)
				local b = CreateFrame("Button", nil, UIParent)
				b.label = b:CreateFontString(nil, "OVERLAY")
				b.label:SetText(text)
				return b
			end
			local widths, rows = P().ButtonWidths({ fake("Pass"), fake("Roll"), fake("Roll") }, 348)
			eq(rows, 1); eq(widths[1], widths[2], "short texts: the same share")
			widths, rows = P().ButtonWidths({ fake("Pass"), fake("Tira Main-spec"), fake("Tira Off-spec") }, 348)
			eq(rows, 1)
			truthy(widths[2] > widths[1], "the long text gets more room")
			truthy(widths[1] + widths[2] + widths[3] + 16 <= 348, "the row is not wider than the card")
			widths, rows = P().ButtonWidths({ fake(("x"):rep(40)), fake(("y"):rep(40)), fake("Pass") }, 348)
			eq(rows, 3, "too long for one row: one button a row")
			eq(widths[3], 348)
		end)
	end)
end

-- The master looter's window (UI/Windows/MLSession.lua, Loot > Session and Deliver, and the Modify dialog): a boss run from
-- the window's buttons, laid out at every step, at the minimum and the default size, in English and in Italian; with realms,
-- and without (WoW Forever, ADR 0014) with long names of which three share the first one.
local ML_REALM = "Camelot"
local ML_LONG = { Aurel = "Thunderhoof Wintermane", Bryn = "Thunderhoof Winterborn", Corin = "Thunderhoof Oak", Dara = "Dara Stormhammers",
	Edda = "Eddastormwin Greathammers" }
local mlNoRealms = false
local function mlSays(name) return mlNoRealms and ML_LONG[name] or name end   -- the sender as the client writes it
local function mlFull(name) return mlNoRealms and (ML_LONG[name]:gsub(" ", "-") .. "-Forever") or (name .. "-" .. ML_REALM) end
local ML_PLAYERS = { "Aurel", "Bryn", "Corin", "Dara" }
local ML_RAID = { "Aurel", "Bryn", "Corin", "Edda" }   -- without the player
local ML_BOSS = "Creature-0-3-2000-1-11502-0000A1B2C3"
local function mlLink(id, name) return "|cffa335ee|Hitem:" .. id .. "::::::::70:::::|h[" .. name .. "]|h|r" end
local ML_ITEMS = {
	{ id = 19601, name = "Stormrider's Eternal Crown of the Burning Legion", equipLoc = "INVTYPE_HEAD", classID = 4, subclassID = 4 },
	{ id = 19602, name = "Ring", equipLoc = "INVTYPE_FINGER", classID = 4, subclassID = 0 },
	{ id = 19603, name = "Blade of the Ancient Twilight Dragonflight", equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7 },
}

local function mlBench()
	local SC, PS, Codec = FDCP.SessionController, FDCP.Protocol.Session, FDCP.Codec
	local L1 = FDCP.Ledger.New()
	assert(FDCP.Season.Open(L1, { author = mlFull("Dara"), ts = 1, season = "S1", instances = { { id = 9001, size = 20 } } }))
	SC:Bind(L1, {})
	FDCP.SessionContext.Env = function(L) return { ledger = L, receivers = function() return FDCP.NightReceivers:Names() end } end
	local group = {}   -- the raid: who can receive the bank's items and those to disenchant tonight (M11-3)
	for _, p in ipairs(ML_RAID) do group[#group + 1] = { name = mlSays(p), inGuild = true } end
	Mock.group.Set({ raid = true, members = group })
	Mock.Advance(2)
	local slots = {}
	for i, def in ipairs(ML_ITEMS) do slots[i] = { link = mlLink(def.id, def.name), name = def.name, quality = 4, sources = { ML_BOSS, 1 } } end
	Mock.loot.Set{ method = "master", masterLooter = true, threshold = 3, slots = slots }
	Mock.encounter.Start(601, "Boss")
	Mock.encounter.End(601, "Boss", true)
	if SC.session then SC.session.rules.session.buttonRollsOnly = false end
	Mock.loot.Open()
	local present, with = {}, {}
	for _, p in ipairs(ML_PLAYERS) do present[mlFull(p)] = true; with[mlFull(p)] = true end
	present[mlFull("Edda")] = true   -- no addon: the warning button shows
	assert(SC:Step({ type = "SET_RAID", present = present, addon = with }))
	local b = {}
	function b.respond(name, rs)
		local s = SC.session
		if mlFull(name) == mlFull("Dara") then return assert(PS:Respond(rs)) end
		Mock.chat.Receive("FDCP1", Codec:Encode("SRESP", { s = s.id, i = s.active, r = s.net.rounds[s.active], rs = rs }), "RAID", mlSays(name))
	end
	function b.roll(name, value) Mock.loot.Roll(mlSays(name), value, 1, 100) end
	return b
end

for _, case in ipairs({ { "enUS" }, { "itIT" }, { "enUS", true }, { "itIT", true } }) do
	local locale, noRealms = case[1], case[2]
	describe("the master looter's window layout in " .. locale .. (noRealms and " without realms" or ""), function()
		before_boot(function(M)
			setup(locale, 0)(M)
			mlNoRealms = noRealms or false
			M.player.name, M.player.realm, M.player.surname = "Dara", noRealms and "" or ML_REALM, noRealms and "Stormhammers" or nil
			for _, def in ipairs(ML_ITEMS) do
				M.items.Add{ id = def.id, link = mlLink(def.id, def.name), name = def.name, quality = 4, equipLoc = def.equipLoc,
					classID = def.classID, subclassID = def.subclassID, level = 70 }
			end
			_G.INVTYPE_HEAD, _G.INVTYPE_FINGER, _G.INVTYPE_WEAPON = "Head", "Finger", "One-Hand"
		end)

		for _, size in ipairs({ "min", "default" }) do
			it("has no overlap and nothing outside its pane at every step of a boss, at the " .. size .. " size", function()
				local W, SC = FDCP.MLSession, FDCP.SessionController
				local b = mlBench()
				FDCP.AddonCheck.CanManage = function() return true end
				local f = FDCP.MainWindow.frame
				FDCP.MainWindow:Open("loot")
				f:SetSize(SIZES[size][1], SIZES[size][2])
				sized(f)
				Mock.FinishAnimations()
				local found = {}
				local function check(step)
					W:Refresh()
					local where = ("%s %s %s"):format(locale, size, step)
					for _, p in ipairs(problems(W.root, where)) do found[#found + 1] = p end
					if W:DialogOpen() then
						for _, p in ipairs(problems(W.dlg.frame, where .. " dialog")) do found[#found + 1] = p end
					end
					if W.pick and W.pick:IsShown() then
						for _, p in ipairs(problems(W.pick, where .. " dialog")) do found[#found + 1] = p end
					end
				end
				-- who receives the bank's items and those to disenchant (M11-3)
				local function receivers(step)
					for _, kind in ipairs({ "bank", "disenchant" }) do
						local r = W.ui.receivers[kind]
						truthy(r.button:IsVisible() and r.label:IsVisible(), step .. ": the choice of " .. kind .. " is there")
						truthy(r.button.label:GetStringWidth() <= r.button:GetWidth(), step .. ": the name fits in its button")
					end
				end
				-- a vote open on an item with a possible penalty, and more to say than the page has room for
				local realBoard, me, first = SC.Board, FDCP.GuildRanks.Me(), mlFull("Aurel")
				local CheatS, CouncilS = FDCP.CheatService, FDCP.CouncilService
				local mayPenalize = CheatS.CanPenalize
				local function penaltyBoard(actions, amount)
					CheatS.CanPenalize = function() return true end
					SC.Board = function(self, selected)
						local bd = assert(realBoard(self, selected))
						bd.selectedItem = bd.selectedItem or { itemID = 19601, quality = 4 }
						bd.actions = actions or bd.actions
						bd.proposal = { winner = first, cost = 1, reasons = { "MAIN_SPEC_TIER", "HIGHER_ROLL" }, flags = {} }
						bd.cheat = { member = first, player = first, cause = "GEAR_SWAP", item = 19601, sid = "S", amount = amount or 2 }
						bd.flags = { { code = "CHEAT", player = first, cause = "GEAR_SWAP", fightItem = 19601, fight = 226, nowItem = 19603, now = 200, inspect = "MATCH" },
							{ code = "UPGRADE_IGNORED", player = mlFull("Bryn"), response = "PASS" } }
						bd.votes = FDCP.SessionBoard.VotesOf({ [me] = first, x = mlFull("Bryn"), y = mlFull("Edda") }, true)
						return bd
					end
				end
				local function plainBoard() SC.Board, CheatS.CanPenalize = realBoard, mayPenalize end
				-- the tooltip over a text of `card`
				local function tipOver(card, fs)
					GameTooltip:Hide()
					for _, c in ipairs(card._children) do
						if c._points[1] and c._points[1][2] == fs and c._type == "Frame" then Mock.RunScript(c, "OnEnter") end
					end
					return GameTooltip:IsShown() and GameTooltip:GetText() or nil
				end
				check("collecting")
				receivers("nobody chosen")
				for _, kind in ipairs({ "bank", "disenchant" }) do
					W.ui.receivers[kind].button:Click()
					Mock.FinishAnimations()
					check("who receives: " .. kind)
					W.pick.list:Select(mlFull(kind == "bank" and "Aurel" or "Bryn"))
					W.pick.ok:Click()
					falsy(W.pick:IsShown())
				end
				check("both chosen")
				receivers("both chosen")
				local bankText = W.ui.receivers.bank.button.label:GetText()
				truthy(bankText ~= W.ui.receivers.disenchant.button.label:GetText(), "two names that differ are shown differently")
				Mock.group.Set({ raid = true, members = { { name = mlSays("Corin"), inGuild = true } } })
				Mock.Advance(2)
				check("both away")
				receivers("both away")
				contains(W.ui.receivers.bank.button.label:GetText(), FDCP.L["ML_RECEIVER_AWAY"])
				W.ui.receivers.bank.button:Click()
				Mock.FinishAnimations()
				check("who receives, the chosen one away")
				W.pick:Close()
				local back, present, with = {}, {}, {}
				for _, p in ipairs(ML_RAID) do back[#back + 1] = { name = mlSays(p), inGuild = true } end
				Mock.group.Set({ raid = true, members = back })
				Mock.Advance(2)
				for _, p in ipairs(ML_PLAYERS) do present[mlFull(p)] = true; with[mlFull(p)] = true end
				present[mlFull("Edda")] = true
				assert(SC:Step({ type = "SET_RAID", present = present, addon = with }))
				W.ui.main:Click()
				check("rolling")
				b.respond("Aurel", "MS"); b.respond("Bryn", "MS"); b.respond("Corin", "OS"); b.respond("Dara", "PASS")
				b.roll("Edda", 77); b.roll("Aurel", 50)
				check("answers")
				b.roll("Bryn", 50)
				check("reroll")
				b.roll("Aurel", 80); b.roll("Bryn", 20)
				check("proposal")
				-- the penalty beside the buttons of a proposal, and of a round
				local ui, strip = W.ui, W.ui.card.strip
				for _, amount in ipairs({ 2, 2.5, 10 }) do
					penaltyBoard(nil, amount)
					check("proposal with a penalty of " .. amount)
					for _, id in ipairs({ "main", "modify", "reject", "penalize" }) do truthy(ui[id]:IsShown(), id .. " is there") end
				end
				penaltyBoard()
				check("proposal with a penalty")
				local rows = ui.card.table:Capacity()
				truthy(ui.card.table.list:GetHeight() >= W.MIN_ROWS * ui.card.table.rowH, rows .. " whole rows of candidates stay in the table")
				local main, sub = strip.main:GetText(), strip.sub:GetText()
				for _, fs in ipairs({ strip.main, strip.sub }) do
					local tip = tipOver(strip, fs)
					eq(tip, fs:IsTruncated() and fs:GetText() or nil, "a cut text is whole in the tooltip")
				end
				eq(strip.sub:IsTruncated(), size == "min", "the flags are cut in the low window only")
				truthy(main ~= "" and sub ~= "", "both texts are there")
				GameTooltip:Hide()
				W:OnPenalize()
				check("proposal with a penalty to confirm")
				contains(ui.message:GetText(), FDCP.Names.Display(first))
				CheatS.armed = nil
				W:SetMessage("")
				penaltyBoard({ closeRound = true, correct = true, pause = true })
				check("round with a penalty")
				truthy(ui.correct:IsShown() and ui.penalize:IsShown(), "both buttons are there")
				plainBoard()
				W:Refresh()
				falsy(ui.penalize:IsShown(), "no penalty, no button")
				-- the candidates' names keep a readable column, and a cut cell shows whole in the row's tooltip
				local t = W.ui.card.table
				truthy(t.pos[1].w >= 100, "the candidate column is " .. t.pos[1].w .. " points wide")
				for i, c in ipairs(t.columns) do truthy(t.pos[i].w >= 40, c.id .. " is " .. t.pos[i].w .. " points wide") end
				if noRealms then
					local shown = {}
					for _, r in ipairs(t:VisibleRows()) do
						local fs = r.cells[1]
						truthy(fs:GetStringWidth() <= fs:GetWidth(), fs:GetText() .. " fits in its column")
						falsy(shown[fs:GetText()], fs:GetText() .. " is shown once")
						shown[fs:GetText()] = true
					end
				end
				local row = t.rows[1]
				row.cells[4]:SetText(("Medium upgrade · ilvl +26 "):rep(3))
				Mock.RunScript(row, "OnEnter")
				truthy(GameTooltip:IsShown(), "a cut cell shows in the row's tooltip")
				Mock.RunScript(row, "OnLeave")
				W.ui.modify:Click()
				check("modify")
				W:CloseDialog()
				-- with nobody chosen: the two choices are off, and a click says where to choose
				for _, kind in ipairs({ "bank", "disenchant" }) do assert(FDCP.NightReceivers:Choose(kind, nil)) end
				for _, open in ipairs({ { "modify", "@bank", "@disenchant" }, { "reject", "BANK", "DISENCHANT" } }) do
					W.ui[open[1]]:Click()
					Mock.FinishAnimations()
					for i, code in ipairs({ "NO_BANK_CHARACTER", "NO_DISENCHANTER" }) do
						W.dlg.list:Reveal(open[i + 1])
						for _, row in ipairs(W.dlg.list.rows) do
							if row:IsShown() and row.choice and row.choice.id == open[i + 1] then row:Click() end
						end
						contains(W.dlg.error:GetText() or "", FDCP.L["RC_REFUSAL_" .. code])
						check(open[1] .. ", " .. code)
					end
					W:CloseDialog()
				end
				W.ui.main:Click()
				check("next item")
				SC:Command("PAUSE")
				check("paused")
				W.root.sub:Select("deliver")
				check("deliver")
				W.root.sub:Select("council")
				check("council")
				penaltyBoard()
				CouncilS.CanVote = function() return true end
				CouncilS.IsMember = function() return true end
				check("council with a penalty")
				local card = FDCP.CouncilWindow.card
				truthy(card.penalize:IsShown() and card.vote:IsShown(), "both buttons are there")
				for _, fs in ipairs({ card.item, card.proposal, card.flags, card.votes }) do truthy((fs:GetText() or "") ~= "", "every text is there") end
				if size == "min" then truthy(card.flags:IsTruncated(), "the flags are cut in the low window") end
				eq(tipOver(card, card.flags), card.flags:IsTruncated() and card.flags:GetText() or nil, "the tooltip has them whole")
				GameTooltip:Hide()
				FDCP.CouncilWindow:OnPenalize()
				check("council with a penalty to confirm")
				contains(FDCP.CouncilWindow.root.message:GetText(), FDCP.Names.Display(first))
				report(found)
			end)
		end
	end)
end

-- The windows that list players, on a client without realms (ADR 0014): forty members with names as long as the game allows,
-- in groups that share the first name and the start of the surname. A name never runs over what is next to it or out of its
-- column, and no two rows show the same one. (Only the names are checked here: what else is on these pages is not.)
local FIRST = { "Thunderhoofs", "Stormbringer", "Ánduíniëllar", "Wildhammerer" }
local LAST = { "Wintermantle", "Winterhammer", "Oak", "Bell", "Greathammers", "Greatmantles", "Moor", "Moorlandaise", "Ashenvalleys", "Ash" }
local CLASSES = { "WARRIOR", "PRIEST", "MAGE", "HUNTER" }
local SPECS = { 73, 257, 64, 253 }
local DPS = "DAMAGER"

local function crowd()
	local out = {}
	for i, first in ipairs(FIRST) do
		for _, last in ipairs(LAST) do out[#out + 1] = { name = first .. " " .. last, class = CLASSES[i], ms1 = SPECS[i] } end
	end
	return out
end

-- What is wrong with the names under `pane`: a text of one name over another text or button, or wider than its column.
local function nameProblems(pane, where)
	local out, items = {}, content(pane)
	local function isName(w)
		if w._type ~= "FontString" or #w._text > 40 then return false end
		for _, last in ipairs(LAST) do if w._text:find(" " .. last, 1, true) then return true end end
		return w._text:find("^%S+… %S+…") ~= nil
	end
	local seen = 0
	for _, a in ipairs(items) do
		if a._type == "FontString" and a._text:find("-Forever", 1, true) then out[#out + 1] = where .. ": the ledger's form in " .. describeWidget(a) end
		if isName(a) then
			seen = seen + 1
			if a:IsTruncated() then out[#out + 1] = where .. ": " .. describeWidget(a) .. " is cut by its column" end
			for _, b in ipairs(items) do
				if a ~= b and not ancestor(b, a) and rect(a) and rect(b) and overlap(rect(a), rect(b)) then
					out[#out + 1] = where .. ": " .. describeWidget(a) .. " overlaps " .. describeWidget(b)
				end
			end
		end
	end
	return out, seen
end

local function twice(texts, where)
	local out, shown = {}, {}
	for _, text in ipairs(texts) do
		if shown[text] then out[#out + 1] = where .. ": two rows show " .. text end
		shown[text] = true
	end
	if #texts < 3 then out[#out + 1] = where .. ": only " .. #texts .. " names" end
	return out
end
local function textsOf(rows, get)
	local out = {}
	for _, r in ipairs(rows) do if r:IsShown() then out[#out + 1] = get(r):GetText() end end
	return out
end

local function guildEvening()
	Mock.Advance(20)
	assert(FDCP.SeasonController:Open({ confirmed = true, label = "Forever 1", instances = { { id = 409, size = 40 } } }))
	local raid = {}
	for i, p in ipairs(crowd()) do
		assert(FDCP.RosterController:AddMember(p.name, { class = p.class, ms1 = p.ms1 }))
		if i % 2 == 0 then raid[#raid + 1] = { name = p.name, inGuild = true } end
	end
	Mock.encounter.Set({ instance = { name = "Molten Core", type = "raid", difficultyID = 14, difficultyName = "Normal",
		maxPlayers = 40, instanceID = 409 } })
	Mock.group.Set({ raid = true, members = raid })
	Mock.Advance(3)
	local night = assert(FDCP.NightController:Open({}))
	local L = FDCP.NightController:Ledger()
	for i, p in ipairs(raid) do
		assert(FDCP.Ledger.Append(L, { author = FDCP.GuildRanks.Me(), ts = Mock.serverTime or 100 + i, season = FDCP.NightController:Season().id, type = "ITEM_AWARDED",
			payload = { night = night.id, target = "member", member = FDCP.Compat.FullName(p.name), item = 19500 + i, cost = 2, reasons = { "ONLY_CANDIDATE" }, flags = {} } }))
	end
	return night
end

-- The three pages of the Roster an officer works on, whole: a full raid of forty in one role, some on trial, with requests to
-- approve and members without a declaration.
for _, case in ipairs({ { "enUS" }, { "itIT" }, { "enUS", true }, { "itIT", true } }) do
	local locale, noRealms = case[1], case[2]
	describe("the Roster pages in " .. locale .. (noRealms and " without realms" or ""), function()
		local members
		before_boot(function(M)
			setup(locale, 0)(M)
			if noRealms then M.player.realm, M.player.surname = "", "Wintermantle" end
			members = {}
			for i, p in ipairs(crowd()) do
				members[i] = { name = noRealms and p.name or ("Raider" .. string.char(97 + i % 26, 97 + math.floor(i / 26), 109, 109)), rank = 3, class = "HUNTER" }
			end
			M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = members })
		end)

		it("have no overlap and nothing outside them, and every row can be read", function()
			Mock.Advance(20)
			local MW, RW, RC, found = FDCP.MainWindow, FDCP.RosterWindow, FDCP.RosterController, {}
			assert(FDCP.SeasonController:Open({ confirmed = true, label = "S 1", instances = { { id = 409, size = 40 } } }))
			local raid = {}
			for i, m in ipairs(members) do
				if i <= 30 then assert(RC:AddMember(m.name, { class = "HUNTER", ms1 = 253 })) end      -- "Beast Mastery"
				if i % 3 == 0 and i <= 30 then assert(RC:SetStatus(FDCP.Compat.FullName(m.name), "TRIAL")) end
				if i < 40 then raid[i] = { name = m.name, inGuild = true, class = "HUNTER" } end
			end
			Mock.group.Set({ raid = true, members = { raid[37], raid[38], raid[39] } })
			Mock.Advance(3)
			assert(RC:AddRaid({}))   -- without a declaration
			Mock.group.Set({ raid = true, members = raid })
			Mock.Advance(3)
			local function visit(size, sub, step)
				MW:Open("roster")
				MW.frame:SetSize(SIZES[size][1], SIZES[size][2])
				RW.root.sub:Select(sub)
				sized(MW.frame)
				RW:Refresh()
				Mock.FinishAnimations()
				for _, p in ipairs(problems(RW.root, ("%s %s %s%s"):format(locale, size, sub, step or ""))) do found[#found + 1] = p end
			end
			local function pool(size, step)
				visit(size, "pool", step)
				local card, shown = RW.pool.cards[DPS], RW.pool.rowsShown
				truthy(shown >= 3, "at least three rows")
				eq(card.range:GetText(), ("1-%d / 30"):format(shown))
				for i, r in ipairs(card.rows) do
					eq(r:IsShown(), i <= shown)
					if r:IsShown() then
						truthy(r.name:GetText():len() >= 8, "the name can be read: " .. r.name:GetText())
						if not r.trial:IsShown() then eq(r.spec:GetText(), "Beast Mastery") else contains(r.spec:GetText(), "Beast") end
					end
				end
				RW:Scroll(DPS, 100)
				eq(card.range:GetText(), ("%d-30 / 30"):format(31 - shown))
				truthy(card.rows[shown]:IsShown(), "the last player can be reached")
				RW:Scroll(DPS, -100)
			end
			for _, size in ipairs({ "min", "default" }) do
				pool(size)
				visit(size, "night")
				visit(size, "addon")
				for i = 1, 39 do truthy(FDCP.AddonPanel.root.rows[i]:IsShown(), "the whole raid is there") end
			end
			assert(FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" }))
			visit("min", "night", " open")
			for i = 31, 33 do
				assert(RC:RequestJoin({ member = FDCP.Compat.FullName(members[i].name), faction = RC:Faction(), ms1 = 253 }))
			end
			pool("min", " with requests")
			-- the arrow says what it does
			local row = RW.pool.cards[DPS].rows[1]
			Mock.RunScript(row.status, "OnEnter")
			eq(GameTooltip:GetText(), FDCP.L[row.trial:IsShown() and "ROSTER_MAKE_RAIDER" or "ROSTER_MAKE_TRIAL"])
			Mock.RunScript(row.status, "OnLeave")
			eq(#Mock.errors, 0)
			report(found)
		end)
	end)
end

-- The officers' dialogs that change the roster (M11-2b): the edit form on a druid (four specs), the lists and the confirmations.
for _, case in ipairs({ { "enUS" }, { "itIT" }, { "enUS", true }, { "itIT", true } }) do
	local locale, noRealms = case[1], case[2]
	describe("the dialogs that change the roster in " .. locale .. (noRealms and " without realms" or ""), function()
		local function named(a, b) return noRealms and a .. " " .. b or a end
		local MAIN, ALT, OTHER = named("Wilhelmina", "Wintermantle"), named("Bartholomew", "Thunderstone"), named("Maximilian", "Silvermoon")
		before_boot(function(M)
			setup(locale, 0)(M)
			if noRealms then M.player.realm, M.player.surname = "", "Wintermantle" end
			M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = { { name = MAIN, rank = 3, class = "DRUID" },
				{ name = ALT, rank = 3, class = "WARLOCK" }, { name = OTHER, rank = 3, class = "PALADIN" } } })
		end)

		it("have no overlap and nothing outside them", function()
			Mock.Advance(20)
			local MW, RW, RC, F, found = FDCP.MainWindow, FDCP.RosterWindow, FDCP.RosterController, FDCP.RosterForms, {}
			local fullName = FDCP.Compat.FullName
			assert(FDCP.SeasonController:Open({ confirmed = true, label = "S 1", instances = { { id = 409, size = 40 } } }))
			assert(RC:AddMember(MAIN, { class = "DRUID", ms1 = 102, ms2 = 103, os = 105, avail = { "MON", "WED", "SUN" }, note = "late" }))
			assert(RC:AddMember(OTHER, { class = "PALADIN", ms1 = 65 }))
			assert(RC:Approve(assert(RC:RequestAlt({ alt = fullName(ALT), main = fullName(MAIN) })).id))
			assert(RC:SetStatus(fullName(OTHER), "INACTIVE"))
			for _, size in ipairs({ "min", "default" }) do
				MW:Open("roster")
				MW.frame:SetSize(SIZES[size][1], SIZES[size][2])
				RW.root.sub:Select("pool")
				sized(MW.frame)
				local function check(d, what)
					Mock.FinishAnimations()
					local where = ("%s %s %s"):format(locale, size, what)
					truthy(d:IsShown(), where)
					local page, card = rect(MW.frame), rect(d.card)
					if not inside(card, page) then found[#found + 1] = where .. ": the card is outside the window" end
					for _, p in ipairs(problems(d.card, where)) do found[#found + 1] = p end
				end
				check(assert(F:OpenEdit()), "edit, nobody chosen")
				check(assert(F:OpenEdit(fullName(OTHER))), "edit, who is out")
				F.form.status:Click()
				check(F.confirm, "bring back")
				F.confirm.cancel:Click(); Mock.FinishAnimations()
				check(assert(F:OpenEdit(fullName(MAIN))), "edit")
				F.form.error = RW.ErrorText("DUPLICATE_SPEC"); F:UpdateForm(); F.form.error = nil
				check(F.form, "edit, refused")
				F.form.status:Click()
				check(F.confirm, "take out")
				F.confirm.cancel:Click(); Mock.FinishAnimations()
				F.form.unlink:Click()
				check(F.pick, "unlink")
				F.pick.cancel:Click(); Mock.FinishAnimations()
				truthy(F.form:IsShown(), "back to the member")
				F.form.main:Click()
				for _, new in ipairs({ ALT, OTHER }) do
					truthy(F.pick.list:Select(fullName(new)))
					check(F.pick, "change main")
					F.pick.ok:Click()
					check(F.confirm, "change main, confirmation")
					F.confirm.cancel:Click(); Mock.FinishAnimations()
				end
				F.pick:Close()
			end
			eq(#Mock.errors, 0)
			report(found)
		end)
	end)
end

for _, locale in ipairs({ "enUS", "itIT" }) do
	describe("the lists of players without realms in " .. locale, function()
		before_boot(function(M)
			setup(locale, 0)(M)
			M.player.realm, M.player.surname = "", "Wintermantle"
			local members = {}
			for i, p in ipairs(crowd()) do members[i] = { name = p.name, rank = 3, class = p.class } end
			M.guild.Set({ name = "Keepers", ranks = RANKS, myRank = 0, members = members })
		end)

		for _, size in ipairs({ "min", "default" }) do
			it("show whole or shortened names that differ and fit, at the " .. size .. " size", function()
				guildEvening()
				local MW = FDCP.MainWindow
				local found = {}
				local function add(list) for _, p in ipairs(list) do found[#found + 1] = p end end
				local function rowsDiffer(rows, get, where) add(twice(textsOf(rows, get), locale .. " " .. size .. " " .. where)) end
				local function name(r) return r.name end
				local function visit(tab, sub)
					MW:Open(tab)
					MW.frame:SetSize(SIZES[size][1], SIZES[size][2])
					local win = ({ roster = FDCP.RosterWindow, history = FDCP.HistoryWindow, credits = FDCP.CreditsWindow, loot = FDCP.MLSession })[tab]
					if sub then win.root.sub:Select(sub) end
					sized(MW.frame)
					win:Refresh()
					Mock.FinishAnimations()
					local where = ("%s %s %s/%s"):format(locale, size, tab, sub or "")
					local list, seen = nameProblems(win.root, where)
					add(list)
					truthy(seen > 2, where .. " shows names")
				end
				visit("credits")
				rowsDiffer(FDCP.CreditsWindow.root.cards[FDCP.CreditsWindow.root.openId].table:VisibleRows(), function(r) return r.cells[2] end, "credits")
				visit("roster", "pool")
				rowsDiffer(FDCP.RosterWindow.pool.cards[DPS].rows, name, "pool")
				-- a shortened name is whole in the tooltip
				for _, r in ipairs(FDCP.RosterWindow.pool.cards[DPS].rows) do
					Mock.RunScript(r, "OnEnter")
					local whole = {}
					for _, fs in ipairs({ r.name, r.spec }) do whole[#whole + 1] = fs.wholeName end
					eq(GameTooltip:IsShown() and GameTooltip:GetText() or nil, whole[1] and table.concat(whole, "\n") or nil)
					Mock.RunScript(r, "OnLeave")
					falsy(GameTooltip:IsShown())
				end
				visit("roster", "night")
				rowsDiffer(FDCP.NightsWindow.root.cols.raid.rows, name, "night")
				visit("roster", "addon")
				rowsDiffer(FDCP.AddonPanel.root.rows, name, "addon")
				visit("history", "log")
				visit("history", "nights")
				local h = FDCP.HistoryWindow.nights
				truthy(inside(rect(h.raid), rect(h.detail)), "the names are inside the card")
				truthy(rect(h.drops).t <= rect(h.bench).b, "what dropped starts under the names")
				truthy(h.drops:GetHeight() >= 28 + 3 * 26, "room for three rows of what dropped")
				rowsDiffer(h.drops:VisibleRows(), function(r) return r.cells[2] end, "drops")
				visit("loot", "council")
				rowsDiffer(FDCP.CouncilWindow.awards.table:VisibleRows(), function(r) return r.cells[2] end, "awards")
				report(found)
			end)
		end

		it("keep long lines of names away from the buttons, whole in the tooltip", function()
			guildEvening()
			local MW, RW, NW = FDCP.MainWindow, FDCP.RosterWindow, FDCP.NightsWindow
			local everybody, bench = {}, {}
			for i, p in ipairs(crowd()) do
				everybody[i] = { name = FDCP.Compat.FullName(p.name), class = p.class }
				if i <= 12 then bench[i] = everybody[i].name end
			end
			-- the tooltip of a line: the hit frame over it is the one with the same place
			local function tipOf(parent, fs)
				for _, c in ipairs(parent._children) do
					local a, b = rect(c), rect(fs)
					if a and c._type == "Frame" and inside(a, b) and inside(b, a) then
						Mock.RunScript(c, "OnEnter")
						local text = GameTooltip:IsShown() and GameTooltip:GetText() or nil
						Mock.RunScript(c, "OnLeave")
						return text
					end
				end
			end
			MW:Open("roster")
			MW.frame:SetSize(SIZES.min[1], SIZES.min[2]); sized(MW.frame)

			-- "Add the raid group" with forty names
			RW.root.sub:Select("pool")
			FDCP.RosterController.RaidMissing = function() return everybody end
			RW:OnAddRaid()
			local d = FDCP.RosterForms.confirm
			Mock.FinishAnimations()
			contains(d.body:GetText(), "Wildhammerer Winterhammer")
			truthy(rect(d.body).b >= rect(d.ok).t, "the names end above the buttons")
			truthy(inside(rect(d.ok), rect(d.card)))
			d:Close()

			-- the members without a declaration
			local names = {}
			for i = 1, 12 do names[i] = FDCP.Names.Display(everybody[i].name) end
			local text = table.concat(names, ", ")
			RW.pool.inbox:Show()
			RW.pool.inbox.undeclared:SetText(text)
			RW:LayoutPool()
			truthy(inside(rect(RW.pool.inbox.undeclared), rect(RW.pool.inbox)), "inside the card")
			eq(tipOf(RW.pool.inbox, RW.pool.inbox.undeclared), text)

			-- the proposed bench and the proposed penalties, with and without an open night
			FDCP.NightController.ProposeBench = function() return { bench = bench } end
			RW.root.sub:Select("night")
			for _, open in ipairs({ true, false }) do
				if not open then
					assert(FDCP.NightController:Close())
					FDCP.NightController.AbsenceProposal = function()
						local e = {}
						for i, n in ipairs(bench) do e[i] = { member = n, cause = "NO_SHOW" } end
						return { entries = e, amount = 1 }
					end
				end
				NW:OnPropose()
				local root = NW.root
				for _, fs in ipairs(open and { root.message } or { root.message, root.absence }) do
					truthy((fs:GetText() or ""):find("Thunderhoofs Wintermantle", 1, true), "the line has the names")
					truthy(inside(rect(fs), rect(root)), "the line is inside the page")
					for _, b in ipairs({ "open", "close", "propose", "apply", "confirmAbsence", "selfBench" }) do
						if root[b]:IsShown() then falsy(overlap(rect(fs), rect(root[b])), "over the button " .. b) end
					end
					eq(tipOf(root, fs), fs:GetText())
				end
			end

			-- a line of the council's audit
			MW:Open("loot")
			FDCP.MLSession.root.sub:Select("council")
			FDCP.CouncilWindow:SelectView("audit")
			local audit = FDCP.CouncilWindow.audit.table
			audit:SetData({ { text = text } })
			local row = audit:VisibleRows()[1]
			Mock.RunScript(row, "OnEnter")
			eq(GameTooltip:GetText(), text)
			Mock.RunScript(row, "OnLeave")
			falsy(GameTooltip:IsShown())
			eq(#Mock.errors, 0)
		end)
	end)
end
