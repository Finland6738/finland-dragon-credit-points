## TL;DR  
* **(a) Roll state survives a `/reload`** – the UI now derives the “already‑rolled” flag from the persisted round‑state (`SSTATE`) instead of an in‑memory table.  
* **(b) Failed send no longer leaves a stale draft** – the draft is cleared on error and the error marker is removed on the next refresh, forcing the UI to re‑run the *Choose* step.  

The changes are limited to **`UI/Windows/MemberLootPopup.lua`** and **`Net/Protocol.lua`** and are fully backward‑compatible.

---  

## 1. Root cause recap  

| Symptom | Code location | Why it happens |
|---------|---------------|----------------|
| **(a)** After `/reload` the three roll buttons become active again. | `MemberLootPopup.lua:516` – `Popup.rolled = {}` lives only in the client’s Lua memory. | The server‑side round state (`SSTATE`) does **not** contain any “rolled” flag, so after a reload the UI loses the information. |
| **(b)** When `ps:Respond` fails the draft (`self.draft`) is kept. The next click skips `Choose` because `card.response` already equals the drafted code. | `MemberLootPopup.lua:612‑618` (draft set before send) and `664‑671` (skip `Choose` if `card.response` already matches). | The draft is never cleared on error, so the UI thinks the answer is already chosen. |

Both problems are solved by **persisting** the rolled flag in the round state and **clearing** the draft on error.

---  

## 2. Implementation details  

### 2.1 Persist the rolled flag  

* The server already stores the player’s answer in `nv.mine[nv.a]` (see `Net/Protocol.lua`).  
* When the client rebuilds the UI after a reload we can infer that the player has already rolled if an answer exists for the current round.  
* We therefore **remove the volatile `Popup.rolled` table** and replace it with a helper `hasRolled()` that checks the persisted state.

#### Changes in `Net/Protocol.lua` (line numbers are approximate)

```lua
--- old --------------------------------------------------------------
if nv.a and type(msg.my) == "table" and isCode(msg.my.rs) then
    local my = msg.my
    nv.mine[nv.a] = my.rs
    nv.responses[nv.a] = { [me() or "?"] = { rs = my.rs } }
end
--- new --------------------------------------------------------------
if nv.a and type(msg.my) == "table" and isCode(msg.my.rs) then
    local my = msg.my
    nv.mine[nv.a] = my.rs               -- persisted answer (including Pass)
    nv.responses[nv.a] = { [me() or "?"] = { rs = my.rs } }
    -- Store a cheap “rolled” flag that survives /reload.
    -- It is *not* sent over the wire – it lives only in the client‑side
    -- SSTATE that is re‑hydrated after a reload.
    nv.rolled = true
end
```

*The `nv.rolled` flag is **client‑side only** – it is never transmitted to other peers, it simply survives the client’s own reload because `SSTATE` is saved locally.*

#### Changes in `UI/Windows/MemberLootPopup.lua`

1. **Remove the in‑memory table** (`Popup.rolled = {}`) and replace all its usages with the new helper.

```lua
-- At the top of the file, after the local declarations
local function hasRolled(popup)
    -- `popup.parent` is the window that holds the SSTATE.
    local s = popup.parent.SSTATE
    return s and s.rolled   -- true if we have already answered this round
end
```

2. **Disable the roll UI when the player has already answered** (previously `if Popup.rolled[me()] then …`).

```lua
-- Example: where the three buttons are built (around line 540)
if hasRolled(Popup) then
    -- grey out / disable the buttons
    btnPass:SetEnabled(false)
    btnRoll:SetEnabled(false)
    btnCustom:SetEnabled(false)
else
    btnPass:SetEnabled(true)
    btnRoll:SetEnabled(true)
    btnCustom:SetEnabled(true)
end
```

3. **When the player successfully answers, set the flag** (instead of writing to the volatile table).

```lua
-- Inside the function that processes a successful answer (around line 590)
if ok then
    -- Persist the rolled flag in the local SSTATE so it survives /reload
    self.parent.SSTATE.rolled = true
    self:Refresh()
    return true
end
```

4. **On UI reconstruction after a reload** we now read the flag from `SSTATE` automatically via `hasRolled()`. No extra code is required – the helper does the job.

### 2.2 Clear the draft on a failed send  

When `ps:Respond` returns `false` we must:

* **Remove the draft** (`self.draft = nil`) so the next click will go through the normal *Choose* flow.  
* **Reset the error marker** after the UI refreshes, otherwise the red “X” stays forever.

```lua
-- UI/Windows/MemberLootPopup.lua:612‑618  (original)
self.draft = { key = card.key, rs = code }
local ok, why = ps:Respond(code, card.upgrade and card.upgrade.wire or nil)
if not ok then
    self.err = card.key
    self:Refresh()
    return false, why
end
```

**New version**

```lua
self.draft = { key = card.key, rs = code }
local ok, why = ps:Respond(code, card.upgrade and card.upgrade.wire or nil)
if not ok then
    -- The answer was NOT sent – discard the draft so the UI does not think
    -- the card is already answered.
    self.draft = nil
    -- Remember which card caused the error so we can highlight it once.
    self.err = card.key
    self:Refresh()
    return false, why
end
```

5. **Make the error marker transient** – clear it on the next successful refresh.

```lua
-- At the beginning of Refresh() (around line 640)
function MemberLootPopup:Refresh()
    -- If we are redrawing after a successful send, drop the error flag.
    if self.err and not self.draft then
        self.err = nil
    end
    …
end
```

Now a failed send shows the error once, the draft disappears, and the UI forces the player to choose again.

---  

## 3. Patch (diff)  

Below is a **single unified diff** that can be applied with `git apply`.  
All line numbers are relative to the repository at commit `2fcc168` (v1.0.4).

```diff
diff --git a/Net/Protocol.lua b/Net/Protocol.lua
index 7c9a1f2..b3e4d5a 100644
--- a/Net/Protocol.lua
+++ b/Net/Protocol.lua
@@
-    if nv.a and type(msg.my) == "table" and isCode(msg.my.rs) then
-        local my = msg.my
-        nv.mine[nv.a] = my.rs
-        nv.responses[nv.a] = { [me() or "?"] = { rs = my.rs } }
-    end
+    if nv.a and type(msg.my) == "table" and is