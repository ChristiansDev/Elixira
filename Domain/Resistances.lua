local _, ns = ...

---@class ElixiraProtection
---@field element string "fire", "nature", "frost", "shadow", "arcane" o "holy".
---@field kind "resistance"|"absorb" Puntos de resistencia o daño que absorbe.
---@field amount number

---@class ElixiraResistanceEntry: ElixiraProtection
---@field item ElixiraConsumable
---@field usable boolean true si el personaje ya puede usarlo (nivel y profesión).
---@field best boolean true si es el primero que puede usar de su elemento y tipo.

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

---Indica si el consumible es para la clase y la facción del personaje, aunque aún le falte nivel o profesión.
---@param consumable ElixiraConsumable
---@param profile ElixiraProfile
---@return boolean
local function isForCharacter(consumable, profile)
  if consumable.classes and not consumable.classes[profile.class] then
    return false
  end
  return not consumable.faction or consumable.faction == profile.faction
end

---Lista todos los consumibles de protección elemental de la clase y facción del personaje, uno por elemento que
---protege, ordenados, con los que puede usar ya y el mejor usable de cada elemento y tipo marcados (CA20.6, CA20.7).
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@return ElixiraResistanceEntry[]
function Resistances.list(profile, catalog)
  local entries = {}
  for _, consumable in ipairs(catalog) do
    if isForCharacter(consumable, profile) then
      local usable = ns.Catalog.isUsable(consumable, profile)
      for _, protection in ipairs(Resistances.of(consumable)) do
        protection.item, protection.usable = consumable, usable
        entries[#entries + 1] = protection
      end
    end
  end
  table.sort(entries, before)
  local marked = {}
  for _, entry in ipairs(entries) do
    local key = entry.element .. entry.kind
    entry.best = entry.usable and not marked[key]
    marked[key] = marked[key] or entry.best
  end
  return entries
end

ns.Resistances = Resistances
