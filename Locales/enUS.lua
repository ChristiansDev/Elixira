local _, ns = ...

ns.L = setmetatable({
  SLASH_HELP = "Elixira: consumable recommendations are coming soon. Use /elixira or /elx.",
}, {
  __index = function(_, key)
    return key
  end,
})
