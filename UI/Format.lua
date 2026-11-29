local _, ns = ...

---@class ElixiraLine
---@field text string
---@field color "good"|"muted"|"bad"|"info"

---@class ElixiraNames
---@field item fun(itemId: number): string Nombre traducido del objeto.
---@field profession fun(key: string): string Nombre traducido de la profesión.
---@field zone fun(mapId: number): string|nil Nombre traducido de la zona.

local Format = {}

local MAX_VENDORS = 3

Format.COLORS = {
  good = { 0.25, 1, 0.25 },
  muted = { 0.6, 0.6, 0.6 },
  bad = { 1, 0.35, 0.35 },
  info = { 1, 0.82, 0 },
}

---Devuelve la línea principal del tooltip según el veredicto.
---@param verdict ElixiraVerdict
---@param names ElixiraNames
---@return ElixiraLine
local function verdictLine(verdict, names)
  local L = ns.L
  if verdict.kind == "recommended" then
    return { text = L.TOOLTIP_RECOMMENDED, color = "good" }
  end
  if verdict.kind == "outclassed" then
    return { text = L.TOOLTIP_OUTCLASSED:format(names.item(verdict.by.id)), color = "muted" }
  end
  if verdict.kind == "notUseful" then
    return { text = L.TOOLTIP_NOT_USEFUL, color = "muted" }
  end
  return { text = L.TOOLTIP_UNUSABLE, color = "bad" }
end

---Escribe la lista de materiales que faltan, por ejemplo "2x Hojaplata, 1x Flor de paz".
---@param missing ElixiraReagent[]
---@param names ElixiraNames
---@return string
local function reagentList(missing, names)
  local parts = {}
  for index, reagent in ipairs(missing) do
    parts[index] = ns.L.REAGENT:format(reagent.count, names.item(reagent.id))
  end
  return table.concat(parts, ", ")
end

---Añade las líneas de fabricación (RF9) al final de una lista.
---@param lines ElixiraLine[] Se modifica.
---@param craft ElixiraCraftStatus
---@param names ElixiraNames
---@return ElixiraLine[] lines La misma lista.
local function addCraftLines(lines, craft, names)
  local L = ns.L
  if craft.kind == "availableForSkill" then
    lines[#lines + 1] = { text = L.CRAFT_AVAILABLE:format(names.profession(craft.profession)), color = "info" }
    return lines
  end
  lines[#lines + 1] = { text = L.CRAFT_CAN, color = "info" }
  if #craft.missing > 0 then
    lines[#lines + 1] = { text = L.CRAFT_MISSING:format(reagentList(craft.missing, names)), color = "info" }
  end
  return lines
end

---Construye las líneas que Elixira añade al tooltip de un objeto (RF4, RF9).
---@param verdict ElixiraVerdict|nil
---@param craft ElixiraCraftStatus|nil
---@param names ElixiraNames
---@return ElixiraLine[] lines Vacía si no hay veredicto.
function Format.verdictLines(verdict, craft, names)
  if not verdict then
    return {}
  end
  local lines = { verdictLine(verdict, names) }
  if craft then
    addCraftLines(lines, craft, names)
  end
  return lines
end

---Ordena las claves de las recomendaciones por slot.
---@param recommendations table<string, ElixiraRecommendation>
---@return string[]
local function sortedSlots(recommendations)
  local slots = {}
  for slot in pairs(recommendations) do
    slots[#slots + 1] = slot
  end
  table.sort(slots)
  return slots
end

---Escribe una cabecera seguida de un objeto por línea, en el orden recibido.
---@param header string
---@param items ElixiraConsumable[]
---@param names ElixiraNames
---@return string[]
local function itemList(header, items, names)
  local lines = { header }
  for _, item in ipairs(items) do
    lines[#lines + 1] = ns.L.LIST_ITEM:format(names.item(item.id))
  end
  return lines
end

---Construye el aviso de chat al subir de nivel (RF6).
---@param upgrades ElixiraUpgrade[]
---@param level number Nivel nuevo.
---@param names ElixiraNames
---@return string[] lines Vacía si no hay mejoras.
function Format.upgradeLines(upgrades, level, names)
  if #upgrades == 0 then
    return {}
  end
  local items = {}
  for index, upgrade in ipairs(upgrades) do
    items[index] = upgrade.item
  end
  return itemList(ns.L.UPGRADES_HEADER:format(level), items, names)
end

---Construye el resumen de recomendaciones del comando /elixira, ordenado por slot.
---@param recommendations table<string, ElixiraRecommendation>
---@param names ElixiraNames
---@return string[]
function Format.summaryLines(recommendations, names)
  local slots = sortedSlots(recommendations)
  if #slots == 0 then
    return { ns.L.SUMMARY_EMPTY }
  end
  local items = {}
  for index, slot in ipairs(slots) do
    items[index] = recommendations[slot].item
  end
  return itemList(ns.L.SUMMARY_HEADER, items, names)
end

---Escribe dónde se vende una receta: vendedor, zona y coordenadas si se conocen (RV6).
---@param vendor { name: string, mapId: number|nil, x: number|nil, y: number|nil }
---@param names ElixiraNames
---@return string
local function vendorText(vendor, names)
  local L = ns.L
  local zone = (vendor.mapId and names.zone(vendor.mapId)) or L.ZONE_UNKNOWN
  if vendor.x and vendor.y then
    return L.DETAIL_VENDOR_AT:format(vendor.name, zone, ("%.1f"):format(vendor.x), ("%.1f"):format(vendor.y))
  end
  return L.DETAIL_VENDOR:format(vendor.name, zone)
end

---Añade las líneas de los primeros vendedores conocidos de una receta.
---@param lines ElixiraDetailLine[] Se modifica.
---@param vendors table[]|nil
---@param names ElixiraNames
local function addVendorLines(lines, vendors, names)
  for index = 1, math.min(#(vendors or {}), MAX_VENDORS) do
    lines[#lines + 1] = { text = vendorText(vendors[index], names), color = "muted" }
  end
end

---@class ElixiraDetailLine: ElixiraLine
---@field itemId number|nil Objeto de la línea, para su tooltip y su enlace.

---Construye las líneas de detalle de fabricación: profesión, origen de la receta con sus vendedores conocidos
---y materiales (tengo/necesito).
---@param details ElixiraCraftDetail[]
---@param names ElixiraNames
---@return ElixiraDetailLine[] lines Una línea que lo dice si el consumible no se fabrica.
function Format.detailLines(details, names)
  local L = ns.L
  if #details == 0 then
    return { { text = L.DETAIL_NOT_CRAFTED, color = "muted" } }
  end
  local lines = {}
  for _, detail in ipairs(details) do
    lines[#lines + 1] = {
      text = L.DETAIL_PROFESSION:format(names.profession(detail.profession), detail.skill),
      color = "info",
    }
    if detail.recipe then
      lines[#lines + 1] = {
        text = L.DETAIL_RECIPE_ITEM:format(names.item(detail.recipe)),
        color = "muted",
        itemId = detail.recipe,
      }
      addVendorLines(lines, detail.vendors, names)
    else
      lines[#lines + 1] = { text = L.DETAIL_RECIPE_TRAINER, color = "muted" }
    end
    for _, reagent in ipairs(detail.reagents) do
      local enough = reagent.owned >= reagent.count
      lines[#lines + 1] = {
        text = L.DETAIL_REAGENT:format(math.min(reagent.owned, reagent.count), reagent.count, names.item(reagent.id)),
        color = enough and "good" or "bad",
        itemId = reagent.id,
      }
    end
  end
  return lines
end

---@class ElixiraPanelRow
---@field itemId number
---@field name string
---@field category string Categoría del consumible, para las pestañas del panel.
---@field best boolean true si es el mejor de su slot para el jugador.
---@field level string Nivel requerido ya formateado.
---@field owned string Cantidad en bolsas ya formateada.
---@field ownedCount number Cantidad en bolsas, para el filtro.
---@field craftable boolean true si el jugador ya sabe fabricarlo.
---@field craft string Estado de fabricación (RF9), o texto vacío.
---@field details ElixiraDetailLine[] Líneas que se despliegan al hacer clic en la fila.

---Construye las filas del panel en el orden recibido: todo lo útil, por slot y de mejor a peor (RF5).
---@param ranked ElixiraRecommendation[]
---@param inventory table<number, number> Cantidad por id de objeto en las bolsas.
---@param craftFor fun(item: ElixiraConsumable): ElixiraCraftStatus|nil
---@param names ElixiraNames
---@param detailsFor fun(item: ElixiraConsumable): ElixiraCraftDetail[]
---@return ElixiraPanelRow[]
function Format.panelRows(ranked, inventory, craftFor, names, detailsFor)
  local L = ns.L
  local rows = {}
  for index, entry in ipairs(ranked) do
    local item = entry.item
    local craft = craftFor(item)
    local texts = {}
    for position, line in ipairs(craft and addCraftLines({}, craft, names) or {}) do
      texts[position] = line.text
    end
    local owned = inventory[item.id] or 0
    rows[index] = {
      itemId = item.id,
      name = names.item(item.id),
      category = item.category,
      best = entry.best == true,
      level = L.PANEL_LEVEL:format(item.minLevel),
      owned = L.PANEL_OWNED:format(owned),
      ownedCount = owned,
      craftable = craft ~= nil and craft.kind == "canCraft",
      craft = table.concat(texts, " · "),
      details = Format.detailLines(detailsFor(item), names),
    }
  end
  return rows
end

ns.Format = Format
