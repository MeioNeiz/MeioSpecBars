-- MeioSpecBars: a saved copy of each spec's action bars, kept as you change them. Forever's
-- dual spec bug can empty the bars after a login or a spec swap. The addon asks before
-- putting them back: bars only change on the player's click. Never in combat, and
-- only into empty buttons. Optional gear set per spec.
local ADDON, ns = ...

local PREFIX = "|cffb090ffMeioSpecBars:|r "
ns.ON, ns.OFF = "|cff80ff80on|r", "|cffff8080off|r"
ns.MUTED = "|cff999999"
ns.DEFAULTS = { save = true }
ns.LAST_SLOT = 180
ns.HISTORY = 5
ns.WIPE_MIN = 5

function ns.Say(msg) DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg) end
function ns.Cmd(text) return "|cffffd100" .. text .. "|r" end
function ns.Buttons(n) return n == 1 and "1 button" or n .. " buttons" end

local frame = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    frame:RegisterEvent(event)
  end
  table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
  end
end)

ns.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  MeioSpecBarsDB = MeioSpecBarsDB or {}
  for k, v in pairs(ns.DEFAULTS) do
    if MeioSpecBarsDB[k] == nil then MeioSpecBarsDB[k] = v end
  end
  MeioSpecBarsCharDB = MeioSpecBarsCharDB or {}
  local char = MeioSpecBarsCharDB
  char.specs = char.specs or {}
  char.history = char.history or {}
  -- g1 / g2 -> equipment set name, "" for none (string keys: Settings binds to them)
  char.gear = char.gear or { g1 = "", g2 = "" }
  ns.db, ns.char = MeioSpecBarsDB, char
end)

local IsSecret = _G.issecretvalue or function() return false end
local GetSpellName = C_Spell.GetSpellName
local AB = C_ActionBar or {}
local HasAction = AB.HasAction or _G.HasAction
local GetActionText = AB.GetActionText or _G.GetActionText

function ns.Group()
  local S = C_SpecializationInfo
  local g = S and S.GetActiveSpecGroup and S.GetActiveSpecGroup()
    or (GetActiveTalentGroup and GetActiveTalentGroup(false, false))
  return g or 1
end

function ns.SpecLabel(g)
  return g == 2 and "secondary spec" or "primary spec"
end

------------------------------------------------------------------------------ Spellbook
-- spell name -> { id = highest known rank, rank, slot, bank }. Pet spells while the pet
-- is out. Cached until the book changes.
local BANKS = Enum and Enum.SpellBookSpellBank
ns.BANK, ns.PET_BANK = (BANKS and BANKS.Player) or 0, (BANKS and BANKS.Pet) or 1
local TYPE_SPELL = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
local TYPE_PET = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.PetAction
local RANK_PATTERNS = { "Rank (%d+)" }
if type(RANK) == "string" and RANK ~= "Rank" then
  RANK_PATTERNS[2] = RANK:gsub("%p", "%%%0") .. " (%d+)"
end
local function RankOf(sub)
  if type(sub) ~= "string" or IsSecret(sub) then return 0 end
  for _, p in ipairs(RANK_PATTERNS) do
    local n = tonumber(sub:match(p))
    if n then return n end
  end
  return 0
end

local known
local function ScanBank(bank, best)
  local book = C_SpellBook
  if not (book and book.GetSpellBookItemInfo) then return false end
  local trailing, any = 0, false
  for slot = 1, 2000 do
    local info = book.GetSpellBookItemInfo(slot, bank)
    if info and type(info.name) == "string" and not IsSecret(info.name) then
      trailing = 0
      local pet = bank == ns.PET_BANK
      local id = info.spellID or (not pet and info.actionID or nil)
      local learned = not info.isPassive and (TYPE_SPELL == nil
        or info.itemType == TYPE_SPELL or (pet and info.itemType == TYPE_PET))
      if learned and type(id) == "number" and not IsSecret(id) then
        local r = RankOf(info.subName)
        local cur = best[info.name]
        if not cur or r > cur.rank then
          best[info.name] = { id = id, rank = r, slot = slot, bank = bank }
        end
        any = true
      end
    else
      trailing = trailing + 1
      if trailing > 40 then break end
    end
  end
  return any
end

function ns.Known()
  if known then return known end
  local best = {}
  local any = ScanBank(ns.BANK, best)
  if UnitExists("pet") then ScanBank(ns.PET_BANK, best) end
  -- an empty book is the client not ready yet: ask again next time
  if any then known = best end
  return best
end
local function Forget() known = nil end
ns.On("SPELLS_CHANGED", Forget)
ns.On("UNIT_PET", function(unit) if unit == "player" then Forget() end end)

------------------------------------------------------------------------------ Snapshot
-- Page 11 belongs to the creature the player is controlling.
function ns.BarSlot(slot) return slot < 121 or slot > 132 end

local function CopyEntry(e)
  local copy = {}
  for k, v in pairs(e) do copy[k] = v end
  return copy
end

function ns.Copy(snap)
  local slots = {}
  for slot, e in pairs(snap.slots) do slots[slot] = CopyEntry(e) end
  return { slots = slots, n = snap.n, at = snap.at }
end

-- both must agree: a button the client can't describe is not an empty one
function ns.IsEmpty(slot) return GetActionInfo(slot) == nil and not HasAction(slot) end

-- one button -> what to put back: { k = kind, id, name, top = was the highest known rank }
function ns.ReadSlot(slot)
  local kind, id, sub = GetActionInfo(slot)
  if kind == nil then return nil end
  if IsSecret(kind) or IsSecret(id) then return { k = "?" } end
  if kind == "spell" then
    local name = GetSpellName(id)
    local k = name and ns.Known()[name]
    return { k = "spell", id = id, name = name, top = (k and k.id == id) or nil }
  elseif kind == "macro" then
    -- for a macro that casts a spell this client gives the spell's ID, not the macro's
    -- index; the button text is the macro's name either way
    local name = GetActionText(slot)
    if (not name or name == "") and (not sub or sub == "") and GetMacroInfo then
      name = GetMacroInfo(id)
    end
    if type(name) ~= "string" or IsSecret(name) or name == "" then return { k = "?" } end
    return { k = "macro", name = name }
  elseif kind == "item" then
    return { k = "item", id = id }
  elseif kind == "summonmount" then
    return { k = "mount", id = id }
  elseif kind == "summonpet" then
    return { k = "pet", id = id }
  elseif kind == "equipmentset" then
    return { k = "set", name = id }
  end
  return { k = kind, id = id }
end

function ns.Snapshot()
  local saved = ns.char.specs[ns.Group()]
  local slots, n = {}, 0
  for slot = 1, ns.LAST_SLOT do
    local e = ns.BarSlot(slot) and ns.ReadSlot(slot)
    if e and e.k == "?" and saved and saved.slots[slot] then
      e = CopyEntry(saved.slots[slot])
      e.gone = nil
    end
    if e then slots[slot], n = e, n + 1 end
  end
  return { slots = slots, n = n, at = time() }
end

local function SameEntry(a, b)
  return a.k == b.k and a.id == b.id and a.name == b.name
end
-- a different rank of the same spell is the same button
function ns.Differs(slot, e)
  local now = ns.ReadSlot(slot)
  if not now or now.k == "?" then return false end
  return now.k ~= e.k or now.name ~= e.name or (not e.name and now.id ~= e.id)
end
local function Same(a, b)
  if not (a and b) or a.n ~= b.n then return false end
  for slot, e in pairs(a.slots) do
    if not (b.slots[slot] and SameEntry(e, b.slots[slot])) then return false end
  end
  return true
end

-- Even a known spell can fail to place. Don't loop on it in the same strict window.
ns.failed = {}
function ns.Missing(saved, strict)
  local list = {}
  for slot, e in pairs(saved and saved.slots or {}) do
    if ns.BarSlot(slot) and ns.IsEmpty(slot)
      and (not e.gone or (strict and not ns.failed[slot] and ns.CanPlace(e))) then
      list[#list + 1] = slot
    end
  end
  table.sort(list)
  return list
end

function ns.LooksWiped(saved, missing, seen)
  if #missing < 3 then return false end
  local bars, n = {}, 0
  for _, slot in ipairs(missing) do
    if not (seen and seen[slot]) and not saved.slots[slot].gone then
      n = n + 1
      if n >= ns.WIPE_MIN then return true end
      local first = slot - (slot - 1) % 12
      bars[first] = (bars[first] or 0) + 1
    end
  end
  for first, empty in pairs(bars) do
    if empty >= 3 then
      local total = 0
      for slot = first, first + 11 do
        local e = saved.slots[slot]
        if e and not e.gone then total = total + 1 end
      end
      if total == empty then return true end
    end
  end
  return false
end

local settleUntil, strictUntil = math.huge, 0
local timer, suspect, strictChange
local lastPush = {}

local function Push(g, snap)
  local h = ns.char.history[g] or {}
  ns.char.history[g] = h
  if not Same(h[1], snap) then table.insert(h, 1, ns.Copy(snap)) end
  lastPush[g] = GetTime()
  while #h > ns.HISTORY do
    local fullest = 1
    for i = 2, #h do
      if h[i].n > h[fullest].n then fullest = i end
    end
    table.remove(h, fullest == #h and #h - 1 or #h)
  end
end

function ns.Save(g, snap, force, source)
  local old = ns.char.specs[g]
  -- An explicit save accepts the empty slots. An older restore brings its own failures.
  if not force then source = old end
  if source then
    for slot, e in pairs(source.slots) do
      if e.gone and ns.BarSlot(slot) and not snap.slots[slot] then
        snap.slots[slot], snap.n = CopyEntry(e), snap.n + 1
      end
    end
  end
  if Same(old, snap) then
    old.slots = snap.slots -- a button may have returned with the same name and ID
    return false
  end
  if old and old.n > 0 then
    local lost = 0
    for slot, e in pairs(old.slots) do
      if not snap.slots[slot] or not SameEntry(e, snap.slots[slot]) then lost = lost + 1 end
    end
    local now = GetTime()
    if force or not lastPush[g] or lost >= ns.WIPE_MIN
      or (lost > 0 and (now < strictUntil or now - lastPush[g] > 600)) then
      Push(g, old)
    end
  end
  ns.char.specs[g] = snap
  return true
end

function ns.ClearWipe()
  suspect, strictChange, ns.wipe = nil, nil, nil
  ns.HidePrompt()
end

-- the empty buttons are wanted: save the bars as they are now
function ns.Accept(g)
  g = g or ns.Group()
  if g ~= ns.Group() then return ns.Say("you swapped spec, so nothing was saved") end
  ns.ClearWipe()
  ns.CancelRestore()
  local snap = ns.Snapshot()
  ns.Save(g, snap, true)
  return snap
end

------------------------------------------------------------------------------ Watching
-- Saves wait for the bars to settle: after a login or spec swap the client fills them
-- over a few seconds. A wipe must be seen twice, two seconds apart, before it counts.
ns.restoring = false

local function Schedule(delay)
  if timer then timer:Cancel() end
  timer = C_Timer.NewTimer(delay, function() timer = nil; ns.Check() end)
end
ns.Schedule = Schedule

function ns.Check()
  if ns.restoring or not ns.char then return end
  local now = GetTime()
  if now < settleUntil then return Schedule(settleUntil - now) end
  local g = ns.Group()
  local saved = ns.char.specs[g]
  local wipe = ns.wipe
  if wipe and wipe.g ~= g then wipe = nil end
  local strict = ns.db.save and (now < strictUntil or strictChange or wipe ~= nil
    or (suspect and suspect.g == g))
  strictChange = nil
  local missing = ns.Missing(saved, strict)
  -- Esc leaves the copy protected. Only a further bar loss merits another prompt.
  if (strict and not wipe and #missing > 0)
    or ns.LooksWiped(saved, missing, wipe and wipe.seen) then
    if not suspect or suspect.g ~= g then
      suspect = { g = g, at = now }
      return Schedule(2)
    end
    if now - suspect.at < 2 then return Schedule(2 - (now - suspect.at)) end
    suspect = nil
    return ns.OnWipe(g, missing)
  end
  suspect = nil
  if wipe and #missing > 0 then return end
  if wipe then ns.ClearWipe() end
  if ns.db.save then
    local snap = ns.Snapshot()
    if snap.n > 0 or (saved and saved.n > 0) then ns.Save(g, snap) end
  end
end

function ns.OnWipe(g, missing)
  local seen = ns.wipe and ns.wipe.g == g and ns.wipe.seen or {}
  for _, slot in ipairs(missing) do seen[slot] = true end
  if ns.wipe then ns.HidePrompt() end
  ns.wipe = { g = g, n = #missing, seen = seen }
  ns.ShowPrompt(g, #missing)
end

ns.On("ACTIONBAR_SLOT_CHANGED", function()
  if ns.restoring then return end
  -- The delay can carry a change past the end of the strict window.
  if GetTime() < strictUntil then strictChange = true end
  Schedule(1)
end)

local function Settle(delay)
  local now = GetTime()
  settleUntil, strictUntil = now + delay, now + 15
  suspect, strictChange = nil, nil
  ns.failed = {}
  Schedule(delay)
end

-- a wipe left unanswered (Esc) is judged and asked again after every loading screen
ns.On("PLAYER_ENTERING_WORLD", function()
  ns.ClearWipe()
  Settle(4)
end)

local callbacks = {}
function ns.OnSpecChanged(fn) callbacks[#callbacks + 1] = fn end

local lastGroup
ns.On("PLAYER_LOGIN", function() lastGroup = ns.Group() end)
ns.On("ACTIVE_TALENT_GROUP_CHANGED", function(curr, prev)
  curr = curr or ns.Group()
  prev = prev or lastGroup
  lastGroup = curr
  ns.ClearWipe()
  Settle(3)
  if not prev or prev == curr or prev == 0 then return end
  ns.GearFor(curr)
  for _, fn in ipairs(callbacks) do
    local ok, err = pcall(fn, curr, prev)
    if not ok then geterrorhandler()(err) end
  end
end)

------------------------------------------------------------------------------ Slash
ns.TOGGLES = {
  { key = "save", label = "Auto save",
    help = "save each spec's bars whenever you change a button",
    tip = "Every change to your action bars is saved for the spec you are in, a couple of "
      .. "seconds after it. Off: the saved copy stays as it is until /specbars save." },
}
local byCmd = {}
for _, t in ipairs(ns.TOGGLES) do byCmd[t.key] = t end

function ns.Help()
  ns.Say("keeps each spec's action bars and puts them back when Forever empties them")
  local f = DEFAULT_CHAT_FRAME
  local function line(cmd, text) f:AddMessage("  " .. ns.Cmd(cmd) .. " - " .. text) end
  line("/specbars restore", "put this spec's saved buttons back into empty buttons")
  line("/specbars undo", "take back the buttons the last restore put on")
  line("/specbars status", "what is saved for each spec, and what is empty now")
  line("/specbars save", "save this spec's bars as they are now")
  line("/specbars restore <1-" .. ns.HISTORY .. ">",
    "put back an older copy (see /specbars status for numbers)")
  for _, t in ipairs(ns.TOGGLES) do
    line("/specbars " .. t.key .. " on||off", ("%s (now %s)"):format(t.help,
      ns.db[t.key] and ns.ON or ns.OFF))
  end
  line("/specbars gear 1||2 <set>||none", ("equip a gear set on swapping to that spec "
    .. "(now %s, %s)"):format(ns.GearName(1), ns.GearName(2)))
  f:AddMessage("  Settings: Esc > Options > AddOns > MeioSpecBars ("
    .. ns.Cmd("/specbars settings") .. ")")
end

local function Ago(t)
  local s = math.max(0, time() - (t or time()))
  if s < 90 then return "just now" end
  if s < 5400 then return ("%d min ago"):format(math.floor(s / 60 + 0.5)) end
  if s < 129600 then return ("%d h ago"):format(math.floor(s / 3600 + 0.5)) end
  return ("%d days ago"):format(math.floor(s / 86400 + 0.5))
end

function ns.Status()
  local active = ns.Group()
  for g = 1, 2 do
    local saved = ns.char.specs[g]
    local text
    if saved then
      text = ns.Buttons(saved.n) .. " saved " .. Ago(saved.at)
      local gone = 0
      for _, e in pairs(saved.slots) do
        if e.gone then gone = gone + 1 end
      end
      if gone > 0 then text = text .. ", " .. ns.Buttons(gone) .. " can't go back yet" end
      if g == active then
        local m = #ns.Missing(saved)
        if m > 0 then text = text .. (", %d empty now"):format(m)
        elseif gone == 0 then text = text .. ", all on your bars" end
        if ns.wipe then
          text = text .. ", auto save waits for " .. ns.Cmd("/specbars restore") .. " or "
            .. ns.Cmd("/specbars save")
        end
      end
    else
      text = ns.MUTED .. "nothing saved yet|r"
    end
    local h = ns.char.history[g]
    if h and #h > 0 then
      text = text .. (#h == 1 and ", 1 older copy" or (", %d older copies"):format(#h))
    end
    local gear = ns.char.gear["g" .. g]
    if gear ~= "" then text = text .. ", gear set " .. gear end
    ns.Say(("%s%s: %s"):format(ns.SpecLabel(g):gsub("^%l", string.upper),
      g == active and " (active)" or "", text))
    if g == active then
      for i, snap in ipairs(h or {}) do
        DEFAULT_CHAT_FRAME:AddMessage(ns.MUTED .. ("  %d: %s, %s|r"):format(
          i, ns.Buttons(snap.n), Ago(snap.at)))
      end
    end
  end
end

SLASH_MEIOSPECBARS1 = "/specbars"
SLASH_MEIOSPECBARS2 = "/meiospecbars"
SlashCmdList.MEIOSPECBARS = function(msg)
  msg = msg or ""
  local word, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  word = word:lower()
  local arg = rest:lower()
  if word == "" or word == "settings" or word == "options" then
    if not (ns.OpenSettings and ns.OpenSettings()) then ns.Help() end
  elseif word == "help" or word == "?" then
    ns.Help()
  elseif word == "restore" then
    local n = tonumber(arg)
    if n then
      local h = ns.char.history[ns.Group()] or {}
      if not h[n] then
        return ns.Say(("no older copy %d for your %s (%d kept)"):format(n,
          ns.SpecLabel(ns.Group()), #h))
      end
      ns.Restore(ns.Group(), h[n])
    else
      ns.Restore(ns.Group())
    end
  elseif word == "undo" then
    ns.Undo()
  elseif word == "status" then
    ns.Status()
  elseif word == "save" and arg == "" then
    local g = ns.Group()
    local snap = ns.Accept(g)
    ns.Say(("saved %s for your %s"):format(ns.Buttons(snap.n), ns.SpecLabel(g)))
  elseif word == "gear" then
    local g, name = rest:match("^([12])%s*(.-)$")
    if not g then return ns.Help() end
    ns.SetGear(tonumber(g), name)
  elseif byCmd[word] then
    local t = byCmd[word]
    if arg == "on" then ns.db[t.key] = true
    elseif arg == "off" then ns.db[t.key] = false
    else ns.db[t.key] = not ns.db[t.key] end
    ns.Say(t.label:lower() .. " " .. (ns.db[t.key] and ns.ON or ns.OFF))
  else
    ns.Say(('unknown command "%s"'):format(word))
    ns.Help()
  end
end

function MeioSpecBars_OnAddonCompartmentClick()
  if not (ns.OpenSettings and ns.OpenSettings()) then ns.Help() end
end

MeioSpecBars = {
  -- fn(newGroup, oldGroup) after a real spec swap (not at login)
  OnSpecChanged = function(fn) ns.OnSpecChanged(fn) end,
  ActiveGroup = function() return ns.Group() end,
  SavedCount = function(g) local s = ns.char and ns.char.specs[g]; return s and s.n or 0 end,
}
