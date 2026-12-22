-- Putting buttons back, undo, the wipe prompt and the gear set per spec. Bars and gear are
-- only touched out of combat; a request in combat waits for PLAYER_REGEN_ENABLED.
local _, ns = ...

local PickupSpell = (C_Spell and C_Spell.PickupSpell) or _G.PickupSpell
local PickupItem = (C_Item and C_Item.PickupItem) or _G.PickupItem
local PickupBookItem = C_SpellBook and C_SpellBook.PickupSpellBookItem
local IsPlayerSpell = _G.IsPlayerSpell or function() return false end
local ES = C_EquipmentSet

local function CursorBusy() return GetCursorInfo() ~= nil end

local function MountIndex(mountID)
  local MJ = C_MountJournal
  if not (MJ and MJ.GetNumDisplayedMounts and MJ.GetDisplayedMountID) then return end
  for i = 1, MJ.GetNumDisplayedMounts() do
    if MJ.GetDisplayedMountID(i) == mountID then return i end
  end
end

-- A saved highest rank comes back as today's highest rank (FlareUI and MeioAutoRank would
-- otherwise see an old rank placed and fight over it); a lower rank kept on purpose comes
-- back as itself while it is still known.
local function SpellFor(e)
  local k = e.name and ns.Known()[e.name]
  if k and (e.top or not IsPlayerSpell(e.id)) then return k.id, k end
  if IsPlayerSpell(e.id) or k then return e.id end
end

function ns.CanPlace(e)
  if e.k == "spell" then return SpellFor(e) ~= nil end
  if e.k == "macro" and GetMacroIndexByName then
    return (GetMacroIndexByName(e.name) or 0) > 0
  end
  if e.k == "set" and ES and ES.GetEquipmentSetID then
    return ES.GetEquipmentSetID(e.name)
  end
  if e.k == "mount" then return MountIndex(e.id) end
end

local PICKUP = {
  spell = function(e)
    local id, k = SpellFor(e)
    if not id then return end
    if k and k.bank == ns.PET_BANK and PickupBookItem then
      PickupBookItem(k.slot, ns.PET_BANK)
    else
      PickupSpell(id)
    end
  end,
  macro = function(e)
    local i = GetMacroIndexByName(e.name)
    if i and i > 0 then PickupMacro(i) end
  end,
  item = function(e) PickupItem(e.id) end,
  mount = function(e)
    local i = MountIndex(e.id)
    if i then C_MountJournal.Pickup(i) end
  end,
  pet = function(e) if C_PetJournal then C_PetJournal.PickupPet(e.id) end end,
  set = function(e)
    local id = ES and ES.GetEquipmentSetID(e.name)
    if id then ES.PickupEquipmentSet(id) end
  end,
}

local function Place(slot, e)
  local pickup = PICKUP[e.k]
  if not pickup or not ns.IsEmpty(slot) then return false end
  local ok = pcall(pickup, e)
  if not ok or not CursorBusy() then
    ClearCursor()
    return false
  end
  ok = pcall(PlaceAction, slot)
  ClearCursor()
  return ok and not ns.IsEmpty(slot)
end

local queued, retry, gearQueued
local tries = 0

function ns.CancelRestore()
  if retry then retry:Cancel() end
  queued, retry, tries = nil, nil, 0
end

function ns.Restore(g, older)
  g = g or ns.Group()
  if g ~= ns.Group() then
    return ns.Say(("you swapped spec, use %s for your %s"):format(
      ns.Cmd("/specbars restore"), ns.SpecLabel(ns.Group())))
  end
  local source = older or ns.char.specs[g]
  if not source or source.n == 0 then
    return ns.Say(("nothing saved for your %s yet"):format(ns.SpecLabel(g)))
  end
  if retry then
    retry:Cancel()
    retry = nil
  end
  if InCombatLockdown() then
    if not queued then ns.Say("putting your bars back when combat ends") end
    queued = { g = g, older = older }
    return
  end
  -- something on the cursor is the player dragging: wait rather than drop it on a button
  if CursorBusy() then
    tries = tries + 1
    if tries <= 20 then
      retry = C_Timer.NewTimer(0.5, function()
        retry = nil
        ns.Restore(g, older)
      end)
    else
      tries = 0
      ns.Say("couldn't put your bars back while something is on the cursor, use "
        .. ns.Cmd("/specbars restore") .. " to try again")
    end
    return
  end
  tries = 0
  -- Failure marks belong to the chosen layout, never to the copy in history.
  if older then source = ns.Copy(older) end
  ns.failed = {}
  ns.restoring = true
  local placed, failed, taken = {}, 0, 0
  local ok, err = pcall(function()
    for slot = 1, ns.LAST_SLOT do
      local e = source.slots[slot]
      if e and ns.BarSlot(slot) and ns.IsEmpty(slot) then
        if Place(slot, e) then
          e.gone = nil
          placed[#placed + 1] = { slot = slot, e = ns.ReadSlot(slot) }
        else
          e.gone = true
          ns.failed[slot] = ns.CanPlace(e)
          failed = failed + 1
        end
      elseif older and e and ns.BarSlot(slot) and ns.Differs(slot, e) then
        taken = taken + 1
      end
    end
  end)
  ns.restoring = false
  if not ok then geterrorhandler()(err) end
  ns.ClearWipe()
  if ok and older and ns.db.save then ns.Save(g, ns.Snapshot(), true, source) end
  if #placed > 0 then ns.last = { g = g, placed = placed } end
  local msg
  if #placed > 0 then
    msg = ("put back %s on your %s"):format(ns.Buttons(#placed), ns.SpecLabel(g))
    if failed > 0 then
      msg = msg .. (", %s can't go back yet (spell not known, pet away, macro or set gone)"):format(
        ns.Buttons(failed))
    end
  elseif failed > 0 then
    msg = "nothing could go back on your " .. ns.SpecLabel(g)
  else
    msg = "no empty buttons to fill"
  end
  ns.Say(msg)
  if taken > 0 then
    ns.Say(("%s of that copy left alone, other things are there now. Take those off and "
      .. "restore it again to get the old ones back"):format(ns.Buttons(taken)))
  end
  ns.Schedule(1)
end

function ns.Undo()
  local last = ns.last
  if not last then return ns.Say("no restore to undo") end
  if InCombatLockdown() then return ns.Say("bars can't be changed in combat; try again after") end
  if CursorBusy() then return ns.Say("put down what's on the cursor first") end
  if last.g ~= ns.Group() then return ns.Say("that restore was on your other spec") end
  ns.restoring = true
  local n = 0
  local ok, err = pcall(function()
    for _, p in ipairs(last.placed) do
      local now = ns.ReadSlot(p.slot)
      if now and p.e and now.k == p.e.k and now.id == p.e.id and now.name == p.e.name then
        PickupAction(p.slot)
        ClearCursor()
        n = n + 1
      end
    end
  end)
  ns.restoring = false
  if not ok then geterrorhandler()(err) end
  ns.last = nil
  -- the emptied bars are what the player wants now; the restored copy stays in history
  ns.Accept(last.g)
  ns.Say(("took back %s, %s brings them back"):format(ns.Buttons(n),
    ns.Cmd("/specbars restore 1")))
end

------------------------------------------------------------------------------ Prompt
StaticPopupDialogs.MEIOSPECBARS_WIPE = {
  text = "MeioSpecBars: %s",
  button1 = "Restore my bars",
  button2 = "Keep them empty",
  -- by index, so Esc only closes the prompt and never counts as "Keep them empty"
  selectCallbackByIndex = true,
  OnButton1 = function(_, g) ns.Restore(g) end,
  OnButton2 = function(_, g) ns.Accept(g) end,
  timeout = 0,
  whileDead = 1,
  hideOnEscape = 1,
  preferredIndex = 3,
}

function ns.ShowPrompt(g, n)
  local question = n == 1 and "is empty.\n\nPut it back?" or "are empty.\n\nPut them back?"
  local text = ("%s saved for your %s %s"):format(ns.Buttons(n), ns.SpecLabel(g), question)
  StaticPopup_Show("MEIOSPECBARS_WIPE", text, nil, g)
end

function ns.HidePrompt()
  if StaticPopup_Hide then StaticPopup_Hide("MEIOSPECBARS_WIPE") end
end

------------------------------------------------------------------------------ Gear
function ns.GearName(g)
  local name = ns.char and ns.char.gear["g" .. g]
  return (name and name ~= "") and name or "none"
end

function ns.GearSets()
  local list = {}
  if not (ES and ES.GetEquipmentSetIDs) then return list end
  for _, id in ipairs(ES.GetEquipmentSetIDs() or {}) do
    local name = ES.GetEquipmentSetInfo(id)
    if name then list[#list + 1] = name end
  end
  table.sort(list)
  return list
end

function ns.SetGear(g, name)
  if name == "" or name:lower() == "none" then
    ns.char.gear["g" .. g] = ""
    return ns.Say(("no gear set for your %s"):format(ns.SpecLabel(g)))
  end
  for _, set in ipairs(ns.GearSets()) do
    if set:lower() == name:lower() then
      ns.char.gear["g" .. g] = set
      return ns.Say(("gear set %s for your %s"):format(set, ns.SpecLabel(g)))
    end
  end
  local sets = ns.GearSets()
  ns.Say(('no gear set called "%s"; yours: %s'):format(name,
    #sets > 0 and table.concat(sets, ", ") or "none (make one at the character window)"))
end

function ns.GearFor(g)
  local name = ns.char.gear["g" .. g]
  if not name or name == "" or not ES then return end
  local id = ES.GetEquipmentSetID(name)
  if not id then return ns.Say(('gear set "%s" is gone'):format(name)) end
  if select(4, ES.GetEquipmentSetInfo(id)) then return end
  if InCombatLockdown() then
    gearQueued = g
    return ns.Say(("equipping %s when combat ends"):format(name))
  end
  gearQueued = nil
  ES.UseEquipmentSet(id)
  ns.Say("equipped " .. name)
end

ns.On("PLAYER_REGEN_ENABLED", function()
  if gearQueued then
    local g = gearQueued
    gearQueued = nil
    if g == ns.Group() then ns.GearFor(g) end
  end
  if queued then
    local q = queued
    queued = nil
    ns.Restore(q.g, q.older)
  end
end)
