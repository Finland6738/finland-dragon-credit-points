-- RosterForms: the dialogs of Roster > Pool (docs/ANALISI.md §6, §6.1, fix/roster-join). Lua 5.1; unprotected frames.
--
--   * the declaration form: "Join the roster" (a player outside the pool) and "Declare your specs" (a member added without
--     a declaration). The class is the client's; MS1 is required, MS2 and OS optional (the specs of the class, Data/
--     Specs.lua), the weekdays and a short note optional. "Send" sends the request to the officers (RosterController:
--     SendJoin). The other-faction twin is not asked: the two factions are two guilds with two ledgers in game, so a twin
--     can never be in the same pool.
--   * the officers' "Add a player": the same form with the list of the raid's and the guild's characters not in the pool
--     (RosterController:Candidates, the class read from the game) on the left. "Add" asks for a confirmation that shows the
--     credits the player starts with (the late-joiner rule), then writes the MEMBER_JOINED (RosterController:AddMember).
--   * the officers' "Edit" (M11-2b, ADR 0018): the same form with the season's members on the left, who is out of the roster
--     last; it opens with what the chosen member declares and "Save" writes only what changed (RosterController:EditMember).
--     Its other buttons take the member out and back in, unlink one of their alts and change their main: each asks or
--     confirms first, the change of main with the credits before and after.
--   * "Link as alt": the list of the season's mains; "Send" sends the request (RosterController:SendAlt).
--   * a confirmation (title, text, Confirm / Cancel), also used by "Add the raid group" (UI/Windows/Roster.lua).
-- Reads and writes through App/RosterController.lua only; every refusal is RosterWindow.ErrorText's sentence.
local ADDON_NAME, ns = ...
ns = ns or {}
local RosterForms = {}
ns.RosterForms = RosterForms
if ns.addon then ns.addon.RosterForms = RosterForms end   -- also reachable from tests

local Theme, Widgets = ns.Theme, ns.Widgets
local L = ns.L

RosterForms.JOIN_W, RosterForms.ADD_W, RosterForms.H = 560, 800, 476   -- inside the window at its smallest
RosterForms.LIST_W, RosterForms.LIST_ROWS = 240, 13
RosterForms.MAX_SPECS = 4          -- a class has at most four specs (the druid)

local function RC() return ns.RosterController end
local function RW() return ns.RosterWindow end
local function short(name) return ns.Names.Display(name) end
-- What happened, or why not, on the window's own line.
local function say(text, isError)
	if RW() then RW():SetMessage(text, isError); RW():Refresh() end
end
local function num(n)
	if type(n) ~= "number" then return "?" end
	return (("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", ""))
end

-- The parent of the dialogs: the Roster tab when it is built, else the screen.
local function host() return (RW() and RW().root) or UIParent end

-- locale-key: DAY_MON DAY_TUE DAY_WED DAY_THU DAY_FRI DAY_SAT DAY_SUN
local function dayName(d) return L["DAY_" .. d] end

---------------------------------------------------------------------------------------------------------------------
-- Confirmation

function RosterForms:Confirm(opts)
	local d = self.confirm
	if not d then
		d = Widgets.Dialog(host(), "FDCPRosterConfirm", { width = 520, height = 300 })
		local c = d.card
		d.title = Theme.NewText(c, "H2", "text-1")
		d.title:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -20)
		d.title:SetPoint("TOPRIGHT", c, "TOPRIGHT", -20, -20)
		d.title:SetJustifyH("LEFT")
		d.body = Theme.NewText(c, "Body", "text-2")
		d.body:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -60)
		d.body:SetWidth(480)
		d.body:SetJustifyH("LEFT")
		d.body:SetJustifyV("TOP")
		d.ok = Widgets.Button(c, { text = L["ROSTER_CONFIRM"], style = "primary", width = 150, height = 30,
			onClick = function() RosterForms:OnConfirm() end })
		d.ok:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 20)
		d.cancel = Widgets.Button(c, { text = L["ROSTER_CANCEL"], style = "ghost", width = 110, height = 30,
			onClick = function() RosterForms:OnCancelConfirm() end })
		d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -8, 0)
		self.confirm = d
	end
	self.pending = opts
	d.title:SetText(opts.title or "")
	d.body:SetText(opts.body or "")
	d.card:SetHeight(math.max(300, 60 + (d.body:GetStringHeight() or 0) + 20 + 30 + 20))   -- a long list of names never reaches the buttons
	d.ok:SetLabel(opts.confirm or L["ROSTER_CONFIRM"])
	d.cancel:SetLabel(opts.cancel or L["ROSTER_CANCEL"])
	d:Open()
	return d
end

function RosterForms:OnConfirm()
	local p = self.pending
	self.pending = nil
	if self.confirm then self.confirm:Close() end
	if p and p.onConfirm then p.onConfirm() end
end

function RosterForms:OnCancelConfirm()
	local p = self.pending
	self.pending = nil
	if self.confirm then self.confirm:Close() end
	if p and p.onCancel then p.onCancel() end
end

---------------------------------------------------------------------------------------------------------------------
-- The declaration form

-- A row of chips: `n` chips, single choice (or several with `multi`); :Set(items, selected), :Value().
local function chipRow(parent, n, multi, onChange)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(28)
	row.chips, row.items = {}, {}
	for i = 1, n do
		local chip = Widgets.Chip(row, { text = "", onClick = function(ch)
			if multi then
				ch:SetSelected(not ch:IsSelected())
			else
				for _, other in ipairs(row.chips) do other:SetSelected(other == ch) end
			end
			if onChange then onChange() end
		end })
		row.chips[i] = chip
	end
	function row:Set(items, selected)
		self.items = items
		local x = 0
		for i, chip in ipairs(self.chips) do
			local it = items[i]
			chip:ClearAllPoints()
			if it then
				chip.value = it.id
				chip:SetLabel(it.text)
				chip:SetPoint("LEFT", self, "LEFT", x, 0)
				x = x + chip:GetWidth() + 6
				local on
				if multi then on = type(selected) == "table" and selected[it.id] == true else on = selected == it.id end
				chip:SetSelected(on)
				chip:Show()
			else
				chip.value = nil
				chip:SetSelected(false)
				chip:Hide()
			end
		end
	end
	-- the chosen id (single), or the list of chosen ids in the items' order (multi; nil when none)
	function row:Value()
		if multi then
			local out = {}
			for _, chip in ipairs(self.chips) do
				if chip:IsShown() and chip:IsSelected() then out[#out + 1] = chip.value end
			end
			return #out > 0 and out or nil
		end
		for _, chip in ipairs(self.chips) do
			if chip:IsShown() and chip:IsSelected() then return chip.value end
		end
		return nil
	end
	-- a click on the chip of `id` (tests, and the keyboardless flow)
	function row:Pick(id)
		for _, chip in ipairs(self.chips) do
			if chip:IsShown() and chip.value == id then chip:Click() return true end
		end
		return false
	end
	return row
end
RosterForms.ChipRow = chipRow

local NONE = 0   -- the "—" chip of an optional spec

local function label(parent, key)
	local t = Theme.NewText(parent, "Eyebrow", "text-3")
	t:SetText(L[key]:upper())
	t:SetJustifyH("LEFT")
	return t
end

function RosterForms:BuildForm()
	if self.form then return self.form end
	local d = Widgets.Dialog(host(), "FDCPRosterForm", { width = self.JOIN_W, height = self.H })
	local c = d.card
	d.title = Theme.NewText(c, "H2", "text-1")
	d.title:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -20)
	d.title:SetJustifyH("LEFT")

	-- the officers' list of candidates (Add a player only)
	d.listLabel = label(c, "ROSTER_FORM_CANDIDATES")
	d.listLabel:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -60)
	d.list = Widgets.ChoiceList(c, { rows = self.LIST_ROWS, rowHeight = 24, width = self.LIST_W,
		onSelect = function(id) RosterForms:OnCandidate(id) end })
	d.list:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -80)

	-- the fields, in a frame that moves right when the list is there
	local f = CreateFrame("Frame", nil, c)
	f:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -56)
	f:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 60)
	d.fields = f
	d.class = Theme.NewText(f, "BodyMedium", "text-1")
	d.class:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	d.class:SetJustifyH("LEFT")
	-- an officer who edits may correct the class: its specs are then to choose again
	d.classPick = Widgets.Select(f, { width = 220, rows = 9, placeholder = L["ROSTER_FORM_PICK"],
		onSelect = function(class) RosterForms:SetClass(class); RosterForms:UpdateForm() end })
	d.classPick:SetHeight(24)
	d.classPick:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 4)
	d.classPick.popup:SetFrameStrata("FULLSCREEN_DIALOG")   -- over the card, which is on the DIALOG strata itself
	d.classPick.catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	d.classPick.catcher:SetFrameLevel(math.max(d.classPick.popup:GetFrameLevel() - 1, 0))
	local y = -28
	local function section(key, row)
		local t = label(f, key)
		t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
		row:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y - 18)
		row:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, y - 18)
		y = y - 58
		return t
	end
	local changed = function() RosterForms:UpdateForm() end
	d.ms1 = chipRow(f, self.MAX_SPECS, false, changed)
	d.ms1Label = section("ROSTER_FORM_MS1", d.ms1)
	d.ms2 = chipRow(f, self.MAX_SPECS + 1, false, changed)
	d.ms2Label = section("ROSTER_FORM_MS2", d.ms2)
	d.os = chipRow(f, self.MAX_SPECS + 1, false, changed)
	d.osLabel = section("ROSTER_FORM_OS", d.os)
	d.days = chipRow(f, 7, true, changed)
	d.daysLabel = section("ROSTER_FORM_DAYS", d.days)
	d.noteLabel = label(f, "ROSTER_FORM_NOTE")
	d.noteLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
	d.note = Widgets.EditBox(f, { width = 300, height = 28, maxLetters = ns.Roster.NOTE_MAX or 80 })
	d.note:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y - 18)

	-- the line above the buttons: what will happen, or why not
	d.info = Theme.NewText(c, "Small", "text-2")
	d.info:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 20, 62)
	d.info:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 62)
	d.info:SetJustifyH("LEFT")
	d.ok = Widgets.Button(c, { text = L["ROSTER_FORM_SEND"], style = "primary", width = 150, height = 30,
		onClick = function() RosterForms:OnSubmit() end })
	d.ok:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 20)
	d.cancel = Widgets.Button(c, { text = L["ROSTER_CANCEL"], style = "ghost", width = 110, height = 30,
		onClick = function() d:Close() end })
	d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -8, 0)
	-- what else an officer may do to the member (the edit form only)
	d.status = Widgets.Button(c, { text = L["ROSTER_TAKE_OUT"], style = "secondary", width = 110, height = 30,
		onClick = function() RosterForms:OnStatus() end })
	d.status:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 20, 20)
	d.unlink = Widgets.Button(c, { text = L["ROSTER_UNLINK"], style = "secondary", width = 110, height = 30,
		onClick = function() RosterForms:OpenUnlink() end })
	d.unlink:SetPoint("LEFT", d.status, "RIGHT", 8, 0)
	d.main = Widgets.Button(c, { text = L["ROSTER_MAIN"], style = "secondary", width = 110, height = 30,
		onClick = function() RosterForms:OpenMain() end })
	d.main:SetPoint("LEFT", d.unlink, "RIGHT", 8, 0)
	self.form = d
	return d
end

-- Fills the spec rows for `class` (keeping what is still valid).
function RosterForms:SetClass(class)
	local d = self.form
	d.classFile = class
	if class then
		d.class:SetText(L["ROSTER_FORM_CLASS"]:format(RW().ClassName(class)))
		Theme.Text(d.class, "text-1")
	else
		d.class:SetText(L["ROSTER_FORM_PICK"])
		Theme.Text(d.class, "text-3")
	end
	local specs = class and ns.Specs and ns.Specs.OfClass(class) or {}
	local main, opt = {}, { { id = NONE, text = L["ROSTER_FORM_NONE"] } }
	for _, s in ipairs(specs) do
		main[#main + 1] = { id = s.id, text = s.name }
		opt[#opt + 1] = { id = s.id, text = s.name }
	end
	d.ms1:Set(main, nil)
	d.ms2:Set(class and opt or {}, NONE)
	d.os:Set(class and opt or {}, NONE)
end

-- The declaration the form holds: { ms1, ms2?, os?, avail?, note? }.
function RosterForms:Fields()
	local d = self.form
	if not d then return {} end
	local out = { ms1 = d.ms1:Value() }
	local ms2, os = d.ms2:Value(), d.os:Value()
	if ms2 and ms2 ~= NONE then out.ms2 = ms2 end
	if os and os ~= NONE then out.os = os end
	out.avail = d.days:Value()
	local note = d.note:GetText()
	note = note and note:gsub("^%s+", ""):gsub("%s+$", "")
	if note and note ~= "" then out.note = note end
	return out
end

-- The info line and the state of the main button, after every change.
function RosterForms:UpdateForm()
	local d = self.form
	if not d then return end
	local f = self:Fields()
	local pick = d.mode == "add" or d.mode == "edit"   -- the form of a player chosen in the list
	local ok = f.ms1 ~= nil and d.classFile ~= nil and (not pick or d.member ~= nil)
	d.ok:SetEnabled(ok)
	if d.error then
		d.info:SetText(d.error)
		Theme.Text(d.info, "warn")
		return
	end
	Theme.Text(d.info, "text-2")
	if pick and not d.member then d.info:SetText(L["ROSTER_FORM_PICK"]) return end
	if d.mode == "edit" then
		local m, alts = d.members[d.member], {}
		for i, alt in ipairs(m.alts) do alts[i] = short(alt) end
		d.info:SetText(#alts > 0 and L["ROSTER_EDIT_CREDITS_ALTS"]:format(short(m.member), num(m.credits), table.concat(alts, ", "))
			or L["ROSTER_EDIT_CREDITS"]:format(short(m.member), num(m.credits)))
	elseif d.mode == "add" then
		local value = RC():JoinCredits(d.member)
		d.info:SetText(value and L["ROSTER_FORM_CREDITS"]:format(short(d.member), num(value)) or "")
	else
		d.info:SetText(L[d.mode == "declare" and "ROSTER_FORM_DECLARE_INFO" or "ROSTER_FORM_JOIN_INFO"])
	end
end

local function layout(self, mode)
	local d = self.form
	local edit = mode == "edit"
	local withList = mode == "add" or edit
	d.listLabel:SetText(L[edit and "ROSTER_EDIT_LIST" or "ROSTER_FORM_CANDIDATES"]:upper())
	d.class:SetShown(not edit)
	d.classPick:SetShown(edit)
	for _, b in ipairs({ d.status, d.unlink, d.main }) do b:SetShown(edit) end
	d.card:SetWidth(withList and self.ADD_W or self.JOIN_W)
	d.list:SetShown(withList)
	d.listLabel:SetShown(withList)
	d.fields:ClearAllPoints()
	d.fields:SetPoint("TOPLEFT", d.card, "TOPLEFT", withList and (40 + self.LIST_W) or 20, -56)
	d.fields:SetPoint("BOTTOMRIGHT", d.card, "BOTTOMRIGHT", -20, 60)
end

local function dayItems()
	local out = {}
	for i, day in ipairs(ns.Roster.DAYS) do out[i] = { id = day, text = dayName(day) } end
	return out
end

local function reset(d)
	d.error, d.member, d.candidates, d.members = nil, nil, nil, nil
	d.days:Set(dayItems(), {})
	d.note:SetText("")
end

-- The player's form: "Join the roster", or "Declare your specs" when already in the pool without a declaration.
function RosterForms:OpenJoin()
	local status, code = RC():MyStatus()
	if not status then if RW() then RW():SetMessage(RW().ErrorText(code), true) end return nil end
	local d = self:BuildForm()
	reset(d)
	d.mode = status.state == "UNDECLARED" and "declare" or "join"
	layout(self, d.mode)
	d.title:SetText(L[d.mode == "declare" and "ROSTER_DECLARE" or "ROSTER_JOIN"])
	d.ok:SetLabel(L["ROSTER_FORM_SEND"])
	self:SetClass(ns.Compat.Player.ClassFile())
	self:UpdateForm()
	d:Open()
	return d
end

-- The officers' form: a candidate from the raid or the guild, then the declaration.
function RosterForms:OpenAdd()
	local list, code = RC():Candidates()
	if not list then if RW() then RW():SetMessage(RW().ErrorText(code), true) end return nil end
	local d = self:BuildForm()
	reset(d)
	d.mode = "add"
	layout(self, "add")
	d.title:SetText(L["ROSTER_ADD_PLAYER"])
	d.ok:SetLabel(L["ROSTER_FORM_ADD"])
	d.candidates = {}
	local choices = {}
	for i, m in ipairs(list) do
		d.candidates[m.name] = m
		-- locale-key: ROSTER_FORM_IN_RAID ROSTER_FORM_ONLINE ROSTER_FORM_OFFLINE
		local where = L[m.inRaid and "ROSTER_FORM_IN_RAID" or (m.online and "ROSTER_FORM_ONLINE" or "ROSTER_FORM_OFFLINE")]
		choices[i] = { id = m.name, text = short(m.name) .. "  ·  " .. RW().ClassName(m.class) .. "  ·  " .. where,
			token = m.inRaid and "text-1" or (m.online and "text-2" or "text-3") }
	end
	d.list:SetChoices(choices)
	d.list:Clear()
	self:SetClass(nil)
	if #choices == 0 then d.error = L["ROSTER_FORM_NOBODY"] end
	self:UpdateForm()
	d:Open()
	return d
end

function RosterForms:OnCandidate(name)
	local d = self.form
	if d and d.mode == "edit" then return self:OnMember(name) end
	local m = d and d.candidates and d.candidates[name]
	if not m then return end
	d.member, d.error = m.name, nil
	self:SetClass(m.class)
	self:UpdateForm()
end

-- The main button: the player's request goes out, or the officer's addition asks for its confirmation.
function RosterForms:OnSubmit()
	local d = self.form
	if not d then return end
	local fields = self:Fields()
	if d.mode == "edit" then
		local name = d.member
		if not name then return end
		fields.class = d.classFile
		local e, code = RC():EditMember(name, fields)
		if not e then
			d.error = RW().ErrorText(code)
			self:UpdateForm()
			d.error = nil
			return
		end
		d:Close()
		say(L["ROSTER_STATUS_DONE"]:format(short(name)))
		return
	end
	if d.mode == "add" then
		local name, class = d.member, d.classFile
		if not name then return end
		fields.class = class
		local s = fields.ms1 and ns.Specs and ns.Specs.Get(fields.ms1)
		local value = RC():JoinCredits(name)
		d:Close()
		self:Confirm({
			title = L["ROSTER_ADD_CONFIRM_TITLE"],
			body = L["ROSTER_ADD_CONFIRM_BODY"]:format(short(name), RW().ClassName(class) .. (s and (" " .. s.name) or ""),
				num(value)),
			confirm = L["ROSTER_FORM_ADD"],
			onConfirm = function()
				local e, code = RC():AddMember(name, fields)
				if RW() then
					if e then RW():SetMessage(L["ROSTER_ADDED"]:format(short(name))) else RW():SetMessage(RW().ErrorText(code), true) end
					RW():Refresh()
				end
			end,
			onCancel = function() d:Open() end,
		})
		return
	end
	local rec, code, wait = RC():SendJoin(fields)
	if not rec then
		d.error = code == "TOO_SOON" and L["ROSTER_ERR_TOO_SOON"]:format(math.ceil(wait or 0)) or RW().ErrorText(code)
		self:UpdateForm()
		d.error = nil
		return
	end
	d:Close()
	if RW() then RW():SetMessage(L["ROSTER_REQUEST_SENT"]); RW():Refresh() end
end

---------------------------------------------------------------------------------------------------------------------
-- The officers' "Edit" (M11-2b): a member of the season, in the same form

-- The list of the classes with `class` chosen, or none.
local function setClassPick(d, class)
	local classes = {}
	for id in pairs(ns.Roster.CLASSES) do classes[#classes + 1] = { id = id, text = RW().ClassName(id) } end
	table.sort(classes, function(a, b) return a.text < b.text end)
	d.classPick:SetChoices({})   -- forgets the last choice
	d.classPick:SetChoices(classes)
	if class then d.classPick:Select(class, true) end
end

-- The form on the season's members, on `name` when it is given.
function RosterForms:OpenEdit(name)
	local list, code = RC():Members()
	if not list then say(RW().ErrorText(code), true) return nil end
	local d = self:BuildForm()
	reset(d)
	d.mode, d.members = "edit", {}
	layout(self, "edit")
	d.title:SetText(L["ROSTER_EDIT_TITLE"])
	d.ok:SetLabel(L["ROSTER_EDIT_SAVE"])
	local choices = {}
	for i, m in ipairs(list) do
		d.members[m.member] = m
		local text = short(m.member) .. "  ·  " .. (m.class and RW().ClassName(m.class) or "?")
		choices[i] = { id = m.member, text = m.out and (text .. "  ·  " .. L["ROSTER_EDIT_OUT"]) or text,
			token = m.out and "text-3" or "text-2" }
	end
	setClassPick(d, nil)
	d.classPick:SetEnabled(false)
	d.list:Clear()
	d.list:SetChoices(choices)
	self:SetClass(nil)
	if #choices == 0 then d.error = L["ROSTER_EMPTY"] end
	self:UpdateMember()
	self:UpdateForm()
	d:Open()
	if name and d.list:Select(name) then d.list:Reveal(name) end
	return d
end

-- The form shows what the chosen member declares today.
function RosterForms:OnMember(name)
	local d = self.form
	local m = d.members and d.members[name]
	if not m then return end
	d.member, d.error = name, nil
	d.classPick:SetEnabled(true)
	setClassPick(d, m.class)
	self:SetClass(m.class)
	if m.ms1 then d.ms1:Pick(m.ms1) end
	if m.ms2 then d.ms2:Pick(m.ms2) end
	if m.os then d.os:Pick(m.os) end
	local days = {}
	for _, day in ipairs(m.avail or {}) do days[day] = true end
	d.days:Set(dayItems(), days)
	d.note:SetText(m.note or "")
	self:UpdateMember()
	self:UpdateForm()
end

-- The three buttons, for the member chosen.
function RosterForms:UpdateMember()
	local d = self.form
	local m = d.member and d.members[d.member]
	d.status:SetEnabled(m ~= nil)
	d.status:SetLabel(L[m and m.out and "ROSTER_TAKE_BACK" or "ROSTER_TAKE_OUT"])
	d.unlink:SetEnabled(m ~= nil and #m.alts > 0)
	d.main:SetEnabled(m ~= nil and not m.out)
end

function RosterForms:OnStatus()
	local d = self.form
	local m = d and d.member and d.members[d.member]
	if not m then return end
	d:Close()
	self:Confirm({
		title = L[m.out and "ROSTER_TAKE_BACK_TITLE" or "ROSTER_TAKE_OUT_TITLE"],
		body = L[m.out and "ROSTER_TAKE_BACK_BODY" or "ROSTER_TAKE_OUT_BODY"]:format(short(m.member), num(m.credits)),
		confirm = L[m.out and "ROSTER_TAKE_BACK" or "ROSTER_TAKE_OUT"],
		onConfirm = function()
			local e, code = RC():SetStatus(m.member, m.out and "ACTIVE" or "INACTIVE")
			if e then say(L["ROSTER_STATUS_DONE"]:format(short(m.member))) else say(RW().ErrorText(code), true) end
		end,
		onCancel = function() d:Open() end,
	})
end

---------------------------------------------------------------------------------------------------------------------
-- A dialog with a list to choose one character from: "Link as alt", "Unlink an alt", "Change main"

local function listDialog(name, opts)
	local d = Widgets.Dialog(opts.host or host(), name, { width = opts.width, height = opts.height })
	local c, w = d.card, opts.width - 40
	d.title = Theme.NewText(c, "H2", "text-1")
	d.title:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -20)
	d.body = Theme.NewText(c, "Body", "text-2")
	d.body:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -56)
	d.body:SetWidth(w)
	d.body:SetJustifyH("LEFT")
	d.list = Widgets.ChoiceList(c, { rows = opts.rows or 9, rowHeight = 24, width = w, onSelect = opts.onSelect })
	d.list:SetPoint("TOPLEFT", c, "TOPLEFT", 20, -opts.listTop)
	d.info = Theme.NewText(c, "Small", "warn")
	d.info:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 20, 62)
	d.info:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 62)
	d.info:SetJustifyH("LEFT")
	d.ok = Widgets.Button(c, { text = L["ROSTER_FORM_SEND"], style = "primary", width = 150, height = 30, onClick = opts.onOk })
	d.ok:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -20, 20)
	d.cancel = Widgets.Button(c, { text = L["ROSTER_CANCEL"], style = "ghost", width = 110, height = 30,
		onClick = opts.onCancel or function() d:Close() end })
	d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -8, 0)
	return d
end

RosterForms.ListDialog = listDialog   -- also the master looter's "who receives the bank's items" (UI/Windows/MLSession.lua)

-- The officers' list over the edit form: `ask` = { member, title, body, ok, choices, switch? = text, onSelect(id), onOk(id) }.
function RosterForms:OpenPick(ask)
	local d = self.pick
	if not d then
		d = listDialog("FDCPRosterPick", { width = 520, height = 460, listTop = 108, rows = 8,
			onSelect = function(id) RosterForms:OnPick(id) end,
			onOk = function()
				local id = d.list:Selected()
				if d.ask and id then d.ask.onOk(id) end
			end,
			onCancel = function() d:Close(); RosterForms.form:Open() end })
		d.switch = Widgets.Switch(d.card, { on = true })
		d.switch:SetPoint("TOPLEFT", d.card, "TOPLEFT", 20, -318)
		d.switchText = Theme.NewText(d.card, "Body", "text-1")
		d.switchText:SetPoint("LEFT", d.switch, "RIGHT", 10, 0)
		d.switchText:SetWidth(420)
		d.switchText:SetJustifyH("LEFT")
		self.pick = d
	end
	d.ask = ask
	d.title:SetText(ask.title)
	d.body:SetText(ask.body)
	d.ok:SetLabel(ask.ok)
	d.switch:SetShown(ask.switch ~= nil)
	d.switchText:SetShown(ask.switch ~= nil)
	d.switchText:SetText(ask.switch or "")
	d.switch:SetOn(true, true)
	d.list:Clear()
	d.list:SetChoices(ask.choices)
	self:OnPick(nil)
	if self.form then self.form:Close() end
	d:Open()
	return d
end

-- The line under the list says what the choice does, or why it cannot be.
function RosterForms:OnPick(id)
	local d = self.pick
	local text, bad = "", false
	if id and d.ask.onSelect then text, bad = d.ask.onSelect(id) end
	d.info:SetText(text or "")
	Theme.Text(d.info, bad and "warn" or "text-2")
	d.ok:SetEnabled(id ~= nil and not bad)
end

function RosterForms:OpenUnlink()
	local f = self.form
	local m = f and f.member and f.members[f.member]
	if not m then return end
	local choices = {}
	for i, alt in ipairs(m.alts) do choices[i] = { id = alt, text = short(alt) } end
	return self:OpenPick({ title = L["ROSTER_UNLINK_TITLE"], body = L["ROSTER_UNLINK_BODY"]:format(short(m.member)),
		ok = L["ROSTER_UNLINK_OK"], choices = choices,
		onOk = function(alt)
			self.pick.ask = nil   -- a second click finds nothing to do
			self.pick:Close()
			local e, code = RC():UnlinkAlt(alt, m.member)
			if e then say(L["ROSTER_UNLINK_DONE"]:format(short(alt), short(m.member))) else say(RW().ErrorText(code), true) end
		end })
end

-- locale-key: ROSTER_MAIN_ALT ROSTER_EDIT_OUT ROSTER_FORM_IN_RAID ROSTER_FORM_ONLINE ROSTER_FORM_OFFLINE
local function choiceWhere(c)
	if c.kind == "ALT" then return L["ROSTER_MAIN_ALT"] end
	if c.kind == "OUT" then return L["ROSTER_EDIT_OUT"] end
	return L[c.inRaid and "ROSTER_FORM_IN_RAID" or (c.online and "ROSTER_FORM_ONLINE" or "ROSTER_FORM_OFFLINE")]
end

-- "Change main": the new character, then one confirmation with the credits before and after.
function RosterForms:OpenMain()
	local f = self.form
	local old = f and f.member
	if not old then return end
	local list, why = RC():MainChoices(old)
	if not list then say(RW().ErrorText(why), true) return end
	local choices = {}
	for i, c in ipairs(list) do
		choices[i] = { id = c.name, text = short(c.name) .. (c.class and ("  ·  " .. RW().ClassName(c.class)) or "") .. "  ·  "
			.. choiceWhere(c), token = c.kind == "ALT" and "text-1" or "text-2" }
	end
	return self:OpenPick({ title = L["ROSTER_MAIN_TITLE"], body = L["ROSTER_MAIN_BODY"]:format(short(old)),
		ok = L["ROSTER_MAIN_NEXT"], choices = choices, switch = L["ROSTER_MAIN_SWITCH"]:format(short(old)),
		onSelect = function(new)
			local plan, code = RC():MainChange(old, new)
			if not plan then return RW().ErrorText(code), true end
			return L[plan.returning and "ROSTER_MAIN_INFO_BACK" or "ROSTER_MAIN_INFO"]:format(short(old), num(plan.before),
				short(new), num(plan.after))
		end,
		onOk = function(new) self:ConfirmMain(old, new, self.pick.switch:IsOn()) end })
end

function RosterForms:ConfirmMain(old, new, link)
	local plan, why = RC():MainChange(old, new)
	local d = self.pick
	if not plan then
		d.info:SetText(RW().ErrorText(why))
		Theme.Text(d.info, "warn")
		return
	end
	d:Close()
	self:Confirm({
		title = L["ROSTER_MAIN_CONFIRM_TITLE"],
		body = table.concat({
			L["ROSTER_MAIN_CONFIRM_BODY"]:format(short(old), short(new), num(plan.before), num(plan.after)),
			L[plan.returning and "ROSTER_MAIN_CONFIRM_BACK" or "ROSTER_MAIN_CONFIRM_NEW"]:format(short(new)),
			L[link and "ROSTER_MAIN_CONFIRM_LINK" or "ROSTER_MAIN_CONFIRM_OUT"]:format(short(old)),
		}, "\n\n"),
		confirm = L["ROSTER_MAIN_OK"],
		onConfirm = function()
			local list, code = RC():ChangeMain(old, new, link)
			if list then say(L["ROSTER_MAIN_DONE"]:format(short(old), short(new))) else say(RW().ErrorText(code), true) end
		end,
		onCancel = function() d:Open() end,
	})
end

---------------------------------------------------------------------------------------------------------------------
-- Link as alt

function RosterForms:OpenAlt()
	local d = self.alt
	if not d then
		d = listDialog("FDCPRosterAlt", { width = 440, height = 420, listTop = 84,
			onSelect = function() RosterForms:UpdateAlt() end, onOk = function() RosterForms:OnSubmitAlt() end })
		d.title:SetText(L["ROSTER_LINK_ALT"])
		d.body:SetText(L["ROSTER_ALT_BODY"])
		self.alt = d
	end
	local choices = {}
	for i, name in ipairs(RC():Mains()) do choices[i] = { id = name, text = short(name) } end
	d.list:SetChoices(choices)
	d.list:Clear()
	d.info:SetText(#choices == 0 and L["ROSTER_ALT_NOBODY"] or "")
	self:UpdateAlt()
	d:Open()
	return d
end

function RosterForms:UpdateAlt()
	local d = self.alt
	if d then d.ok:SetEnabled(d.list:Selected() ~= nil) end
end

function RosterForms:OnSubmitAlt()
	local d = self.alt
	local main = d and d.list:Selected()
	if not main then return end
	local rec, code, wait = RC():SendAlt(main)
	if not rec then
		d.info:SetText(code == "TOO_SOON" and L["ROSTER_ERR_TOO_SOON"]:format(math.ceil(wait or 0)) or RW().ErrorText(code))
		return
	end
	d:Close()
	if RW() then RW():SetMessage(L["ROSTER_REQUEST_SENT"]); RW():Refresh() end
end
