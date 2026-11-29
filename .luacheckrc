std = "lua51"
max_line_length = 120
exclude_files = { "Libs/", "tools/", ".release/", "lua_modules/", ".luarocks/" }

globals = {
  "SLASH_ELIXIRA1",
  "SLASH_ELIXIRA2",
  "SlashCmdList",
  "ElixiraDB",
  "ElixiraVendors",
}

read_globals = {
  "C_ClassTalents",
  "C_Container",
  "C_Item",
  "C_Map",
  "C_Spell",
  "C_Timer",
  "C_TradeSkillUI",
  "C_Traits",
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
  "GetMerchantItemID",
  "GetMerchantItemLink",
  "GetMerchantNumItems",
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
  "IsModifiedClick",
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
  "UnitGUID",
  "UnitLevel",
  "UnitName",
}

files["spec/"] = {
  std = "+busted",
}

files["Data/RecipeVendors.lua"] = {
  max_line_length = false,
}

files["Data/Consumables.lua"] = {
  max_line_length = false,
}

files["Locales/"] = {
  max_line_length = false,
}
