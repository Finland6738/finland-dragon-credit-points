-- The wire format did not change with AzerothLib-Comm (ADR 0012): 1.0.5 and this version understand each other, in both
-- directions. The old side is the real Net/Transport.lua of 1.0.5 (Tests/fixtures/v1.0.5/, a copy of the tag, never edited)
-- on the real AceComm-3.0, the new side is this addon on the real AzerothLib-Comm; both send through the real
-- ChatThrottleLib, and what one put on the wire is handed piece by piece to the other. Net/Codec.lua is the same in both.
local LIMIT = 250   -- 255 minus "FDCP1"

local old   -- { Transport, seen }

-- 1.0.5's transport in the same client, with its own queue and its own receiver.
local function bootOld()
	LoadInGame("FinlandDragonCreditPoints/Libs/Ace3/AceComm-3.0/AceComm-3.0.lua")
	local seen = {}
	local compat = setmetatable({
		-- the two functions of Core/Compat.lua it used and this version no longer has
		NewTicker = function(seconds, fn) return C_Timer.NewTicker(seconds, fn) end,
		After = function(seconds, fn) C_Timer.After(seconds, fn) return true end,
	}, { __index = FDCP.Compat })
	local ns = { Compat = compat, Config = FDCP.Config, Codec = FDCP.Codec,
		Bus = { Emit = function(_, event, msg, sender, dist)
			if event == "NET_MESSAGE" then seen[#seen + 1] = { msg = msg, sender = sender, dist = dist } end
		end } }
	LoadInGame("Tests/fixtures/v1.0.5/Transport.lua", "FinlandDragonCreditPoints", ns)
	truthy(ns.Transport.registered, "1.0.5 listens through AceComm")
	old = { Transport = ns.Transport, seen = seen }
end

local function setup()
	bootOld()
	FDCP.Bus:OffOwner(FDCP.AddonCheck)   -- its HELLO in the raid would be one message more
	FDCP.Codec:RegisterType("REC", { s = "string" })
	Mock.guild.Set({ name = "G", myRank = 1 })
	Mock.group.Set{ raid = true, members = { { name = "Bryn" }, { name = "Corin" } } }
	Mock.Advance(6)   -- ChatThrottleLib clamps hard for five seconds after start-up
	Mock.chat.ClearSent()
end

local function noise(n, seed)
	local out = {}
	for i = 1, n do
		seed = (seed * 48271) % 2147483647
		out[i] = string.char(33 + math.floor(seed / 65536) % 90)
	end
	return table.concat(out)
end

local function pieces()
	local out = {}
	for i, e in ipairs(Mock.chat.SentWithPrefix("FDCP1")) do out[i] = e end
	return out
end

local MESSAGES = {
	short = function() return { t = "REC", s = "short" } end,
	long = function() return { t = "REC", s = noise(6000, 7), n = { 1, 2, { a = true } } } end,
}

describe("1.0.5 and this version on the wire", function()
	for _, dist in ipairs({ "RAID", "GUILD", "OFFICER", "WHISPER" }) do
		for _, size in ipairs({ "short", "long" }) do
			it(("%s, %s: each reads what the other sends"):format(dist, size), function()
				setup()
				local new = { Transport = FDCP.Transport, seen = {} }
				FDCP.Bus:On("NET_MESSAGE", function(_, msg, sender, d) new.seen[#new.seen + 1] = { msg = msg, sender = sender, dist = d } end)
				local wires = {}
				for name, pair in pairs({ ["old to new"] = { old, new }, ["new to old"] = { new, old } }) do
					local from, to = pair[1], pair[2]
					local sent = 0
					Mock.chat.ClearSent()
					truthy(from.Transport:Send(dist, MESSAGES[size](), { target = dist == "WHISPER" and "Friend-Realm" or nil,
						onSent = function() sent = sent + 1 end }))
					Mock.Advance(15)
					eq(sent, 1, name)
					local out = pieces()
					if size == "short" then eq(#out, 1, name) else truthy(#out > 20, name .. ": pieces " .. #out) end
					eq(#to.seen, 0, name .. ": nothing before the delivery")
					for _, e in ipairs(out) do
						eq(e.chatType, dist)
						Mock.chat.Receive("FDCP1", e.message, dist, "Other-Realm")
					end
					eq(#to.seen, 1, name)
					eq(to.seen[1].sender, "Other-Realm")
					eq(to.seen[1].dist, dist)
					local want = MESSAGES[size]()
					want.v = 1
					deepEq(to.seen[1].msg, want, name)
					old.seen[1], new.seen[1] = nil, nil   -- both hear the wire of this one client
					local texts = {}
					for i, e in ipairs(out) do texts[i] = e.message end
					wires[#wires + 1] = texts
				end
				deepEq(wires[1], wires[2], "the same pieces, byte for byte")
			end)
		end
	end

	it("cuts every length in the same pieces, also a text that begins with a control character", function()
		setup()
		local function onWire(transport, text)
			Mock.chat.ClearSent()
			local result
			transport.wire("ALERT", text, "GUILD", nil, function(r) result = r end)
			Mock.Advance(3)
			eq(result, 0)
			local out = {}
			for i, e in ipairs(pieces()) do out[i] = e.message end
			return out
		end
		local S = LIMIT - 1   -- bytes of text in each piece of a long message
		for _, n in ipairs({ 1, LIMIT - 1, LIMIT, LIMIT + 1, 2 * S - 1, 2 * S, 2 * S + 1, 3 * S, 3 * S + 1 }) do
			for _, first in ipairs({ "1", "\1", "\4", "\9" }) do
				local text = first .. noise(n - 1, n)
				local a, b = onWire(old.Transport, text), onWire(FDCP.Transport, text)
				deepEq(b, a, "length " .. n .. ", first byte " .. first:byte())
				eq(#b[1] <= LIMIT, true)
			end
		end
	end)

	it("long messages of both versions arriving mixed from two players both come out whole, on both sides", function()
		setup()
		local new = {}
		FDCP.Bus:On("NET_MESSAGE", function(_, msg, sender) new[sender] = msg.s end)
		local function wireOf(transport, s)
			Mock.chat.ClearSent()
			transport:Send("RAID", { t = "REC", s = s })
			Mock.Advance(15)
			return pieces()
		end
		local a, b = noise(3000, 5), noise(3000, 6)
		local fromOld, fromNew = wireOf(old.Transport, a), wireOf(FDCP.Transport, b)
		for i = 1, math.max(#fromOld, #fromNew) do
			if fromOld[i] then Mock.chat.Receive("FDCP1", fromOld[i].message, "RAID", "Bryn-Realm") end
			if fromNew[i] then Mock.chat.Receive("FDCP1", fromNew[i].message, "RAID", "Corin-Realm") end
		end
		deepEq(new, { ["Bryn-Realm"] = a, ["Corin-Realm"] = b })
		local seen = {}
		for _, e in ipairs(old.seen) do seen[e.sender] = e.msg.s end
		deepEq(seen, new)
	end)
end)

-- M11-2b (ADR 0018): an officer still on 1.0.5 gets an event type it does not know, MEMBER_UNLINKED_ALT. The old side is its
-- real Domain/Ledger.lua and Domain/Members.lua.
describe("the ledger of 1.0.5 and a changed roster", function()
	local A, S = "Aurel-Realm", "S1"
	local function oldDomain()
		local ns = {}
		LoadInGame("Tests/fixtures/v1.0.5/Ledger.lua", "FinlandDragonCreditPoints", ns)
		ns.Season = FDCP.Season
		LoadInGame("Tests/fixtures/v1.0.5/Members.lua", "FinlandDragonCreditPoints", ns)
		return ns
	end

	it("keeps the event, forwards it, and reads the same credits and the same new main", function()
		local L = FDCP.Ledger.New()
		assert(FDCP.Season.Open(L, { author = A, ts = 1, season = S, instances = { { id = 409, size = 40 } }, startCredits = 2 }))
		for i, n in ipairs({ "Bryn", "Corin" }) do assert(FDCP.Members.Join(L, { author = A, ts = 1 + i, season = S, member = n })) end
		for i, n in ipairs({ "Corinalt", "Dara" }) do
			assert(FDCP.Members.LinkAlt(L, { author = A, ts = 3 + i, season = S, alt = n, main = "Corin" }))
		end
		assert(FDCP.Council.Adjust(L, { author = A, ts = 7, season = S, member = "Corin", delta = 6, reason = "MISTAKE" }))
		assert(FDCP.Roster.UnlinkAlt(L, { author = A, ts = 8, season = S, alt = "Dara" }))
		assert(FDCP.Roster.ChangeMain(L, { author = A, ts = 9, season = S, old = "Corin", new = "Corinalt", link = true }))

		local old = oldDomain()
		local theirs = old.Ledger.New()
		local report = old.Ledger.Merge(theirs, FDCP.Ledger.Since(L))
		eq(report.added, FDCP.Ledger.Count(L)); eq(#report.invalid, 0)
		deepEq(old.Ledger.Heads(theirs), FDCP.Ledger.Heads(L), "no hole: the sync does not ask again")
		eq(old.Ledger.Stats(theirs).unreadable, 2, "the two unlinks")
		deepEq(old.Ledger.Credits(theirs, S), FDCP.Ledger.Credits(L, S))
		-- what it forwards is whole
		local back = FDCP.Ledger.New()
		eq(FDCP.Ledger.Merge(back, old.Ledger.Since(theirs)).added, FDCP.Ledger.Count(L))
		deepEq(FDCP.Roster.State(back, S).alts, { Corin = "Corinalt" })
		-- what it sees: the new main is right; an unlinked alt and the old main are as before the change (said in ADR 0018)
		local st = old.Members.State(theirs, S)
		truthy(st.members.Corinalt); isNil(st.alts.Corinalt)
		eq(st.alts.Dara, "Corin", "still linked there")
		isNil(st.alts.Corin, "not an alt there")
	end)
end)
