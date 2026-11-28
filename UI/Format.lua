local _, ns = ...

---@class ElixiraLine
---@field text string
---@field color "good"|"muted"|"bad"|"info"

---@class ElixiraNames
---@field item fun(itemId: number): string Nombre traducido del objeto.
---@field profession fun(key: string): string Nombre traducido de la profesión.

local Format = {}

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
local function addCraftLines(lines, craft, names)
  local L = ns.L
  if craft.kind == "availableForSkill" then
    lines[#lines + 1] = { text = L.CRAFT_AVAILABLE:format(names.profession(craft.profession)), color = "info" }
    return
  end
  lines[#lines + 1] = { text = L.CRAFT_CAN, color = "info" }
  if #craft.missing > 0 then
    lines[#lines + 1] = { text = L.CRAFT_MISSING:format(reagentList(craft.missing, names)), color = "info" }
  end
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
  local slots = {}
  for slot in pairs(recommendations) do
    slots[#slots + 1] = slot
  end
  if #slots == 0 then
    return { ns.L.SUMMARY_EMPTY }
  end
  table.sort(slots)
  local items = {}
  for index, slot in ipairs(slots) do
    items[index] = recommendations[slot].item
  end
  return itemList(ns.L.SUMMARY_HEADER, items, names)
end

ns.Format = Format
