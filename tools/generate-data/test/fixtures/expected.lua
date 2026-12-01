local _, ns = ...

ns.Consumables = {
  { id = 118, category = "potion", group = "health", minLevel = 1, restore = { health = 80 }, crafts = { { profession = "alchemy", skill = 1, reagents = { { id = 765, count = 1 }, { id = 2447, count = 1 }, { id = 3371, count = 1 } } } } },
  { id = 2454, category = "elixir", group = "strength", minLevel = 2, effects = { strength = 4 }, buff = 2367 },
  { id = 2862, category = "weaponBuff", group = "sharpening", minLevel = 1, classes = { ROGUE = true, WARRIOR = true }, effects = { weaponDamage = 2 } },
  { id = 4540, category = "food", group = "health", minLevel = 1, restore = { health = 36 } },
}
