-- The one door for the writes (M11-1, App/LedgerWriter.lua, ADR 0016): what it fills by itself, the time it refuses, and the
-- rule that no other file of App/ builds a gate or stamps an event.
local function LW() return FDCP.LedgerWriter end
local REALM = "TestRealm"
local function full(n) return n .. "-" .. REALM end
local ME = full("Testchar")

local function guild(rank)
	return function(M)
		M.guild.Set({ name = "Keepers", myRank = rank, members = { { name = "Aurel", rank = 0 }, { name = "Bryn", rank = 3 } } })
	end
end

local function season()
	Mock.Advance(3)   -- the guild roster is read: the gate knows the ranks
	local L = FDCP.Ledger.New()
	FDCP.NightController:Bind(L)
	assert(FDCP.SeasonController:Open({ confirmed = true, instances = { { id = 409, size = 40 } } }))
	return L
end

describe("the ledger's writer", function()
	before_boot(guild(0))

	it("fills the author, the time of the server and the open season, whatever the caller says", function()
		local L = season()
		Mock.Advance(10)
		assert(FDCP.RosterController:AddMember(full("Bryn"), { class = "PALADIN", ms1 = 65 }))
		local fields = { author = full("Mallory"), ts = 5, season = "S9", member = full("Bryn"), delta = 2, reason = "MISTAKE" }
		local e = assert(LW().Adjust(L, fields))
		eq(e.author, ME); eq(e.ts, FDCP.Compat.ServerTime()); eq(e.season, "S1")
		eq(fields.ts, 5, "the caller's table is left alone")
	end)

	it("says why it cannot write: no ledger, no open season, no right", function()
		Mock.Advance(3)
		local L = FDCP.Ledger.New()
		eq(select(2, LW().Ready(nil, "night.run")), "NOT_READY")
		eq(select(2, LW().Ready(L, "night.run")), "NO_SEASON")
		truthy(LW().Ready(L, "season.manage", true) == L, "what the guild writes outside a season")
		eq(select(2, LW().Adjust(nil, {})), "NOT_READY")
		eq(select(2, LW().Adjust(L, {})), "NO_SEASON")
		L = season()
		local ledger, id = LW().Ready(L, "night.run")
		truthy(ledger == L); eq(id, "S1")
		Mock.guild.SetMyRank(3)
		Mock.Advance(3)
		eq(select(2, LW().Ready(L, "night.run")), "RANK_TOO_LOW")
	end)

	it("refuses a time that is not a date, and a merge still takes what others wrote", function()
		local L = season()
		local n = FDCP.Ledger.Count(L)
		Mock.SetServerTime(5000)   -- the seconds since the client started, in place of a date
		local night, code = FDCP.NightController:Open({ instanceID = 409, difficulty = "normal" })
		isNil(night); eq(code, "ts")
		local env = LW().SessionEnv(L)
		local e, why = FDCP.Ledger.Append(L, { author = ME, ts = 5000, season = "S1", type = "ITEM_AWARDED",
			payload = { member = ME, item = 19003, cost = 1 } }, env.opts)
		isNil(e); eq(why, "ts", "the session's gate is the same")
		eq(FDCP.Ledger.Count(L), n)
		local other = FDCP.Ledger.New()
		assert(FDCP.Ledger.Append(other, { author = full("Aurel"), ts = 5000, season = "S1", type = "ITEM_AWARDED",
			payload = { member = ME, item = 19003, cost = 1 } }))
		eq(FDCP.PermissionService:Merge(L, FDCP.Ledger.Since(other)).added, 1)
	end)
end)

describe("no other door", function()
	-- The files of App/ and UI/, without their comments.
	local function sources()
		local out = {}
		for _, name in ipairs(Mock.loadedFiles) do
			if name:match("^FinlandDragonCreditPoints/App/") or name:match("^FinlandDragonCreditPoints/UI/") then
				out[name:match("([^/]+)%.lua$")] = Mock.ReadSource(name):gsub("%-%-[^\n]*", "")
			end
		end
		return out
	end

	it("only the writer builds the gate, and nobody else appends or signs an event", function()
		local files, n = sources(), 0
		for file, text in pairs(files) do
			n = n + 1
			if file ~= "LedgerWriter" then
				if file ~= "PermissionService" then   -- it defines the gate, and merges through it
					-- a restore is a merge: it takes the gate of the officers' sync, never one for a write
					local code = text:gsub("ns%.Sync:Gate%(", "")
					falsy(code:find("Gate%s*%("), file .. " builds a gate")
					falsy(code:find("accept%s*="), file .. " builds a gate")
				end
				falsy(text:find("%.Append%s*%("), file .. " appends to the ledger")
				-- every draft of the domain needs an author and a time: only the writer gives them
				falsy(text:find("[{,%s]author%s*=%s*[^=%s]"), file .. " signs an event")
			end
		end
		truthy(n > 40, "the sources were read: " .. n)
		truthy(files.LedgerWriter:find("Gate%s*%("), "the patterns find what they look for")
		truthy(files.LedgerWriter:find("%.author"))
	end)
end)
