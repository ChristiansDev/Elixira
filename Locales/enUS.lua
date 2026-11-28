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
  PANEL_LEVEL = "Level %d",
  PANEL_OWNED = "In bags: %d",
  PANEL_TITLE = "Elixira",
  PANEL_EMPTY = "Nothing to recommend yet.",
  COMBAT_BLOCKED = "Elixira: the panel can't open in combat.",
  MINIMAP_HINT = "Click to open the panel.",
  HELP = "Elixira: /elx opens the panel, /elx list prints it, /elx config opens settings, /elx spec <name|auto> sets your spec.",
  SPEC_SET = "Elixira: recommendations now use the %s spec.",
  SPEC_AUTO = "Elixira: your spec is detected from your talents again.",
  SPEC_UNKNOWN = "Elixira: unknown spec for your class: %s",
  OPTION_TOOLTIP = "Show Elixira in item tooltips",
  OPTION_NOTIFIER = "Notify new recommendations when leveling up",
  OPTION_MINIMAP = "Show minimap icon",
}, {
  __index = function(_, key)
    return key
  end,
})
