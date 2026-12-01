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
  "C_ClassTalents",
  "C_Container",
  "C_Item",
  "C_PlayerInfo",
  "C_Secrets",
  "C_Spell",
  "C_Timer",
  "C_TradeSkillUI",
  "C_UnitAuras",
  "C_Traits",
  "GetProfessions",
  "GetProfessionInfo",
  "CreateFrame",
  "CreateMacro",
  "DeleteMacro",
  "EditMacro",
  "GetMacroIndexByName",
  "GetNumMacros",
  "InCombatLockdown",
  "MAX_CHARACTER_MACROS",
  "PickupMacro",
  "Enum",
  "GameTooltip",
  "GetActiveTalentGroup",
  "GetCraftDisplaySkillLine",
  "GetCraftInfo",
  "GetCraftItemLink",
  "GetItemIcon",
  "GetInventoryItemTexture",
  "GetLocale",
  "GetNumCrafts",
  "GetNumSkillLines",
  "GetNumTalentTabs",
  "GetNumTradeSkills",
  "GetSkillLineInfo",
  "GetSpellInfo",
  "GetTalentTabInfo",
  "GetTime",
  "GetTradeSkillInfo",
  "GetTradeSkillItemLink",
  "GetTradeSkillLine",
  "GetWeaponEnchantInfo",
  "HandleModifiedItemClick",
  "InCombatLockdown",
  "IsModifiedClick",
  "issecretvalue",
  "InterfaceOptions_AddCategory",
  "InterfaceOptionsFrame_OpenToCategory",
  "Item",
  "ItemRefTooltip",
  "LibStub",
  "NUM_BAG_SLOTS",
  "PlaySound",
  "RaidNotice_AddMessage",
  "RaidWarningFrame",
  "SOUNDKIT",
  "Settings",
  "TooltipDataProcessor",
  "UIErrorsFrame",
  "UIParent",
  "UISpecialFrames",
  "UnitClass",
  "UnitFactionGroup",
  "UnitLevel",
  "UnitName",
  "UnitPVPName",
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
