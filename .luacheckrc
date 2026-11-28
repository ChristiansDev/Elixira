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
  "GetLocale",
}

files["spec/"] = {
  std = "+busted",
}

files["Data/Consumables.lua"] = {
  max_line_length = false,
}
