local _, ns = ...

if GetLocale() ~= "esMX" then
  return
end

local L = ns.L
L.SLASH_HELP = "Elixira: usa /elixira o /elx para ver tus consumibles recomendados."
L.TOOLTIP_RECOMMENDED = "Elixira: recomendado para ti"
L.TOOLTIP_OUTCLASSED = "Elixira: superado por %s"
L.TOOLTIP_NOT_USEFUL = "Elixira: no sirve para tu especialización"
L.TOOLTIP_UNUSABLE = "Elixira: no lo puedes usar"
L.CRAFT_CAN = "Lo puedes fabricar"
L.CRAFT_MISSING = "Te falta: %s"
L.CRAFT_AVAILABLE = "Disponible para tu nivel de %s"
L.REAGENT = "%dx %s"
L.LIST_ITEM = "  %s"
L.UPGRADES_HEADER = "Elixira: nuevas recomendaciones en el nivel %d:"
L.SUMMARY_HEADER = "Elixira: tus recomendaciones:"
L.SUMMARY_EMPTY = "Elixira: todavía no hay nada que recomendar."
L.ITEM_FALLBACK = "objeto #%d"
