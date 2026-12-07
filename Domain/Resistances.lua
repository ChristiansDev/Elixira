local _, ns = ...

---@class ElixiraProtection
---@field element string "fire", "nature", "frost", "shadow", "arcane" o "holy".
---@field kind "resistance"|"absorb" Puntos de resistencia o daño que absorbe.
---@field amount number

---@class ElixiraResistanceEntry: ElixiraProtection
---@field item ElixiraConsumable
---@field best boolean true si es el primero de su elemento y tipo.

local Resistances = {}

Resistances.ELEMENTS = { "fire", "nature", "frost", "shadow", "arcane", "holy" }

local SUFFIX_BY_KIND = { resistance = "Resistance", absorb = "Absorb" }
local KINDS = { "resistance", "absorb" }

local ELEMENT_ORDER, PROTECTION_STATS = {}, {}
for index, element in ipairs(Resistances.ELEMENTS) do
  ELEMENT_ORDER[element] = index
  for _, kind in ipairs(KINDS) do
    PROTECTION_STATS[element .. SUFFIX_BY_KIND[kind]] = true
  end
end

---Lee la protección de cada elemento de un consumible, en el orden de los elementos y con la resistencia
---antes que la absorción (CA20.5).
---@param consumable ElixiraConsumable
---@return ElixiraProtection[]
function Resistances.of(consumable)
  local effects = consumable.effects or {}
  local result = {}
  for _, element in ipairs(Resistances.ELEMENTS) do
    for _, kind in ipairs(KINDS) do
      local amount = effects[element .. SUFFIX_BY_KIND[kind]]
      if amount and amount > 0 then
        result[#result + 1] = { element = element, kind = kind, amount = amount }
      end
    end
  end
  return result
end

---Indica si un consumible solo protege de los elementos: todos sus efectos son de resistencia o absorción (CA20.8).
---@param consumable ElixiraConsumable
---@return boolean
function Resistances.isOnly(consumable)
  local any = false
  for stat in pairs(consumable.effects or {}) do
    if not PROTECTION_STATS[stat] then
      return false
    end
    any = true
  end
  return any
end

---Indica si a va antes que b: elemento, resistencia antes que absorción, más cantidad, menos nivel, menor id.
---@param a ElixiraResistanceEntry
---@param b ElixiraResistanceEntry
---@return boolean
local function before(a, b)
  if a.element ~= b.element then
    return ELEMENT_ORDER[a.element] < ELEMENT_ORDER[b.element]
  end
  if a.kind ~= b.kind then
    return a.kind == "resistance"
  end
  if a.amount ~= b.amount then
    return a.amount > b.amount
  end
  if a.item.minLevel ~= b.item.minLevel then
    return a.item.minLevel < b.item.minLevel
  end
  return a.item.id < b.item.id
end

---Lista los consumibles de protección elemental que el personaje puede usar ya, uno por elemento que protege,
---ordenados y con el mejor de cada elemento y tipo marcado (CA20.6, CA20.7).
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@return ElixiraResistanceEntry[]
function Resistances.list(profile, catalog)
  local entries = {}
  for _, consumable in ipairs(ns.Catalog.recommendable(catalog, profile)) do
    for _, protection in ipairs(Resistances.of(consumable)) do
      protection.item = consumable
      entries[#entries + 1] = protection
    end
  end
  table.sort(entries, before)
  for index, entry in ipairs(entries) do
    local previous = entries[index - 1]
    entry.best = not previous or previous.element ~= entry.element or previous.kind ~= entry.kind
  end
  return entries
end

ns.Resistances = Resistances
