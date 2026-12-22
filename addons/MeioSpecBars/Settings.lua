-- Esc > Options > AddOns > MeioSpecBars: the chat toggles, a gear set per spec, and buttons
local _, ns = ...

local category

local function GearOptions()
  local c = Settings.CreateControlTextContainer()
  c:Add("", "None")
  for _, name in ipairs(ns.GearSets()) do c:Add(name, name) end
  return c:GetData()
end

local function Register()
  if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
  local layout
  category, layout = Settings.RegisterVerticalLayoutCategory("MeioSpecBars")
  local function Header(text, tip)
    if CreateSettingsListSectionHeaderInitializer then
      layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text, tip))
    end
  end
  Header("Action bars", "Each spec's bars are kept separately and put back when emptied.")
  for _, t in ipairs(ns.TOGGLES) do
    local setting = Settings.RegisterAddOnSetting(category, "MEIOSPECBARS_" .. t.key:upper(),
      t.key, ns.db, Settings.VarType.Boolean, t.label, ns.DEFAULTS[t.key])
    Settings.CreateCheckbox(category, setting, t.tip .. " /specbars " .. t.key .. " on||off")
  end
  if Settings.CreateDropdown and Settings.CreateControlTextContainer then
    Header("Gear", "Equip a gear set when you swap to a spec (out of combat).")
    for g = 1, 2 do
      local label = (g == 1 and "Primary" or "Secondary") .. " gear"
      local setting = Settings.RegisterAddOnSetting(category, "MEIOSPECBARS_GEAR" .. g,
        "g" .. g, ns.char.gear, Settings.VarType.String, label, "")
      Settings.CreateDropdown(category, setting, GearOptions, ("The gear set equipped when "
        .. "you swap to your %s. Sets are made in the character window. /specbars gear "
        .. "%d <set>||none"):format(ns.SpecLabel(g), g))
    end
  end
  if CreateSettingsButtonInitializer then
    layout:AddInitializer(CreateSettingsButtonInitializer("", "Restore now",
      function() ns.Restore() end,
      "Puts this spec's saved buttons back into empty buttons (/specbars restore).", true))
    layout:AddInitializer(CreateSettingsButtonInitializer("", "Undo restore", ns.Undo,
      "Takes back the buttons the last restore put on (/specbars undo).", true))
    layout:AddInitializer(CreateSettingsButtonInitializer("", "Save now",
      function() SlashCmdList.MEIOSPECBARS("save") end,
      "Saves this spec's bars as they are now (/specbars save).", true))
  end
  Settings.RegisterAddOnCategory(category)
end

ns.On("PLAYER_LOGIN", function()
  local ok, err = pcall(Register)
  if not ok then geterrorhandler()(err) end
end)

function ns.OpenSettings()
  if not category then return false end
  Settings.OpenToCategory(category:GetID())
  return true
end
