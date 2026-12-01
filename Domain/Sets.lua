local _, ns = ...

---@class ElixiraSet
---@field name string Nombre elegido por el jugador, de 1 a 12 bytes.
---@field items number[] Ids de objeto en el orden en que se usan.

local Sets = {}

Sets.MAX_ITEMS = 10
Sets.MAX_SETS = 10
Sets.MAX_NAME_BYTES = 12
Sets.MACRO_PREFIX = "ELX "

local DRINKABLE = { potion = true, elixir = true, flask = true }

---Indica si un consumible va en un set: elixir, frasco o poción de buff (CA17.1).
---Las pociones que recuperan vida o maná no, porque los sets se toman antes de empezar.
---@param consumable ElixiraConsumable
---@return boolean
function Sets.isDrinkable(consumable)
  return DRINKABLE[consumable.category] == true and consumable.restore == nil
end

---Posición donde va un objeto nuevo: las pociones al final y el resto antes de la primera poción.
---@param set ElixiraSet
---@param consumable ElixiraConsumable
---@param byId table<number, ElixiraConsumable>|nil
---@return number
local function insertPosition(set, consumable, byId)
  if consumable.category ~= "potion" then
    for index, itemId in ipairs(set.items) do
      local known = byId and byId[itemId]
      if known and known.category == "potion" then
        return index
      end
    end
  end
  return #set.items + 1
end

---Indica si el set contiene el id.
---@param set ElixiraSet
---@param itemId number
---@return boolean
local function contains(set, itemId)
  for _, existing in ipairs(set.items) do
    if existing == itemId then
      return true
    end
  end
  return false
end

---Añade un bebible a la cola del set (CA17.2).
---Las pociones van al final, así una poción en reutilización no frena a los elixires y frascos.
---@param set ElixiraSet
---@param consumable ElixiraConsumable
---@param byId table<number, ElixiraConsumable>|nil Catálogo por id para saber qué hay ya en el set.
---@return boolean ok
---@return string|nil reason notDrinkable, duplicate o full.
function Sets.add(set, consumable, byId)
  if not Sets.isDrinkable(consumable) then
    return false, "notDrinkable"
  end
  if contains(set, consumable.id) then
    return false, "duplicate"
  end
  if #set.items >= Sets.MAX_ITEMS then
    return false, "full"
  end
  table.insert(set.items, insertPosition(set, consumable, byId), consumable.id)
  return true
end

---Quita un objeto del set conservando el orden del resto (CA17.3).
---@param set ElixiraSet
---@param itemId number
function Sets.remove(set, itemId)
  for index, existing in ipairs(set.items) do
    if existing == itemId then
      table.remove(set.items, index)
      return
    end
  end
end

---Nombre de la macro de WoW del set (CA17.4).
---@param set ElixiraSet
---@return string
function Sets.macroName(set)
  return Sets.MACRO_PREFIX .. set.name
end

---Cuerpo de la macro: una cola /castsequence, un objeto por pulsación (CA17.5).
---Vuelve al principio al salir de combate. Si el siguiente objeto está en reutilización, el juego no avanza la cola.
---@param set ElixiraSet
---@return string
function Sets.macroBody(set)
  if #set.items == 0 then
    return "#showtooltip"
  end
  local entries = {}
  for index, itemId in ipairs(set.items) do
    entries[index] = "item:" .. itemId
  end
  return "#showtooltip\n/castsequence reset=combat " .. table.concat(entries, ", ")
end

---Valida el nombre de un set: texto de 1 a 12 bytes sin saltos de línea, sin espacios en los extremos (CA17.6).
---@param name any
---@return string|nil name nil si no es válido.
function Sets.validName(name)
  if type(name) ~= "string" then
    return nil
  end
  local trimmed = name:match("^%s*(.-)%s*$")
  if trimmed == "" or #trimmed > Sets.MAX_NAME_BYTES or trimmed:find("[\r\n]") then
    return nil
  end
  return trimmed
end

ns.Sets = Sets
