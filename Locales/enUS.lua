local _, ns = ...

ns.L = setmetatable({
  SLASH_HELP = "Elixira: use /elixira or /elx to list your recommended consumables.",
  TOOLTIP_RECOMMENDED = "Elixira: recommended for you",
  TOOLTIP_OUTCLASSED = "Elixira: outclassed by %s",
  TOOLTIP_NOT_USEFUL = "Elixira: not useful for your spec",
  TOOLTIP_UNUSABLE = "Elixira: you can't use this",
  CRAFT_CAN = "You can craft it",
  CRAFT_MISSING = "Missing: %s",
  CRAFT_AVAILABLE = "Available for your %s skill",
  REAGENT = "%dx %s",
  LIST_ITEM = "  %s",
  UPGRADES_HEADER = "Elixira: new recommendations at level %d:",
  SUMMARY_HEADER = "Elixira: your recommendations:",
  SUMMARY_EMPTY = "Elixira: nothing to recommend yet.",
  ITEM_FALLBACK = "item #%d",
}, {
  __index = function(_, key)
    return key
  end,
})
