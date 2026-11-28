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
L.PANEL_LEVEL = "Nivel %d"
L.PANEL_OWNED = "En bolsas: %d"
L.PANEL_TITLE = "Elixira"
L.PANEL_EMPTY = "Todavía no hay nada que recomendar."
L.COMBAT_BLOCKED = "Elixira: el panel no se puede abrir en combate."
L.MINIMAP_HINT = "Haz clic para abrir el panel."
L.HELP = "Elixira: /elx abre el panel, /elx list lo muestra en el chat, /elx config abre los ajustes, /elx spec <nombre|auto> fija tu especialización."
L.SPEC_SET = "Elixira: las recomendaciones usan ahora la especialización %s."
L.SPEC_AUTO = "Elixira: tu especialización vuelve a detectarse por tus talentos."
L.SPEC_UNKNOWN = "Elixira: especialización desconocida para tu clase: %s"
L.OPTION_TOOLTIP = "Mostrar Elixira en los tooltips de objetos"
L.OPTION_NOTIFIER = "Avisar de nuevas recomendaciones al subir de nivel"
L.OPTION_MINIMAP = "Mostrar el icono del minimapa"
