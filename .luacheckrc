std = "lua51"
max_line_length = 120
exclude_files = { "Libs/", "tools/", ".release/", "lua_modules/", ".luarocks/" }

globals = {
  "SLASH_ELIXIRA1",
  "SLASH_ELIXIRA2",
  "SlashCmdList",
  "ElixiraDB",
}

read_globals = {
  "C_Container",
  "C_Item",
  "C_Spell",
  "C_SpecializationInfo",
  "C_TradeSkillUI",
  "GetNumSpecializations",
  "GetProfessions",
  "GetProfessionInfo",
  "CreateFrame",
  "Enum",
  "GameTooltip",
  "GetActiveTalentGroup",
  "GetCraftDisplaySkillLine",
  "GetCraftInfo",
  "GetCraftItemLink",
  "GetItemIcon",
  "GetLocale",
  "GetNumCrafts",
  "GetNumSkillLines",
  "GetNumTalentTabs",
  "GetNumTradeSkills",
  "GetSkillLineInfo",
  "GetSpellInfo",
  "GetTalentTabInfo",
  "GetTradeSkillInfo",
  "GetTradeSkillItemLink",
  "GetTradeSkillLine",
  "HandleModifiedItemClick",
  "InCombatLockdown",
  "InterfaceOptions_AddCategory",
  "InterfaceOptionsFrame_OpenToCategory",
  "Item",
  "ItemRefTooltip",
  "LibStub",
  "NUM_BAG_SLOTS",
  "Settings",
  "TooltipDataProcessor",
  "UIParent",
  "UISpecialFrames",
  "UnitClass",
  "UnitFactionGroup",
  "UnitLevel",
}

files["spec/"] = {
  std = "+busted",
}

files["Data/Consumables.lua"] = {
  max_line_length = false,
}

files["Locales/"] = {
  max_line_length = false,
}
