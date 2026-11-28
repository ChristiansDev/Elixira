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
  "GetActiveTalentGroup",
  "GetCraftDisplaySkillLine",
  "GetCraftInfo",
  "GetCraftItemLink",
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
  "Item",
  "NUM_BAG_SLOTS",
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
