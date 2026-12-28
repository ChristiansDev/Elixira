local _, ns = ...

---@class ElixiraConsumable
---@field id number Id del objeto; el nombre lo da el cliente ya traducido.
---@field category string "potion", "elixir", "flask", "scroll", "food", "bandage" o "weaponBuff".
---@field group string|nil Grupo de efectos que no se acumulan, por ejemplo "health" o "agility".
---@field minLevel number Nivel requerido.
---@field classes table<string, boolean>|nil Clases que pueden usarlo; nil significa todas.
---@field faction string|nil Facción que puede usarlo; nil significa ambas.
---@field requires { profession: string, skill: number }|nil Habilidad de profesión que pide para usarlo.
---@field effects table<string, number>|nil Estadísticas que sube y cuánto.
---@field restore table<string, number>|nil Vida o maná que recupera.
---@field buff number|nil Hechizo del buff que da sus estadísticas, para el aviso de expiración.
---@field crafts ElixiraCraft[]|nil Recetas que lo fabrican, una por profesión.

local Catalog = {}

Catalog.CATEGORIES = {
  potion = true,
  elixir = true,
  flask = true,
  scroll = true,
  food = true,
  bandage = true,
  weaponBuff = true,
}

Catalog.STATS = {
  strength = true,
  agility = true,
  stamina = true,
  intellect = true,
  spirit = true,
  attackPower = true,
  spellPower = true,
  holyPower = true,
  firePower = true,
  naturePower = true,
  frostPower = true,
  shadowPower = true,
  arcanePower = true,
  healingPower = true,
  mp5 = true,
  hp5 = true,
  maxMana = true,
  crit = true,
  health = true,
  armor = true,
  weaponDamage = true,
  fireResistance = true,
  natureResistance = true,
  frostResistance = true,
  shadowResistance = true,
  arcaneResistance = true,
  fireAbsorb = true,
  natureAbsorb = true,
  frostAbsorb = true,
  shadowAbsorb = true,
  arcaneAbsorb = true,
  holyAbsorb = true,
}

Catalog.RESTORES = {
  health = true,
  mana = true,
}

Catalog.CLASSES = {
  WARRIOR = true,
  PALADIN = true,
  HUNTER = true,
  ROGUE = true,
  PRIEST = true,
  SHAMAN = true,
  MAGE = true,
  WARLOCK = true,
  DRUID = true,
}

Catalog.FACTIONS = {
  Alliance = true,
  Horde = true,
}

---Devuelve el slot de un consumible: su categoría y, si tiene, su grupo.
---@param consumable ElixiraConsumable
---@return string slot Por ejemplo "potion/health".
function Catalog.slotOf(consumable)
  if consumable.group then
    return consumable.category .. "/" .. consumable.group
  end
  return consumable.category
end

---Indexa el catálogo por id de objeto.
---@param catalog ElixiraConsumable[]
---@return table<number, ElixiraConsumable>
function Catalog.byId(catalog)
  local index = {}
  for _, consumable in ipairs(catalog) do
    index[consumable.id] = consumable
  end
  return index
end

---Reúne los hechizos de buff del catálogo con el id del consumible que los da (RF13).
---@param catalog ElixiraConsumable[]
---@return table<number, number> items Id de objeto por id de hechizo.
function Catalog.buffSpells(catalog)
  local spells = {}
  for _, consumable in ipairs(catalog) do
    if consumable.buff then
      spells[consumable.buff] = consumable.id
    end
  end
  return spells
end

---Indica si el personaje puede usar el consumible por clase, facción, maná, nivel y habilidad de profesión (RF3).
---@param consumable ElixiraConsumable
---@param profile ElixiraProfile
---@return boolean
function Catalog.isUsable(consumable, profile)
  if consumable.minLevel > profile.level then
    return false
  end
  if consumable.classes and not consumable.classes[profile.class] then
    return false
  end
  if consumable.faction and consumable.faction ~= profile.faction then
    return false
  end
  local requires = consumable.requires
  if requires and (profile.professions[requires.profession] or 0) < requires.skill then
    return false
  end
  local onlyRestoresMana = consumable.restore and consumable.restore.mana and not consumable.restore.health
  if onlyRestoresMana and not ns.Profile.usesMana(profile) then
    return false
  end
  return true
end

---Filtra los consumibles que el personaje puede usar.
---@param catalog ElixiraConsumable[]
---@param profile ElixiraProfile
---@return ElixiraConsumable[]
function Catalog.eligible(catalog, profile)
  local result = {}
  for _, consumable in ipairs(catalog) do
    if Catalog.isUsable(consumable, profile) then
      result[#result + 1] = consumable
    end
  end
  return result
end

---Indica si un consumible que pide profesión está al alcance del personaje: solo si puede fabricarlo con su habilidad.
---Los que no piden profesión siempre lo están; así una venda de recompensa o avanzada no oculta la que puede hacer.
---@param consumable ElixiraConsumable
---@param profile ElixiraProfile
---@return boolean
function Catalog.inReach(consumable, profile)
  local requires = consumable.requires
  if not requires then
    return true
  end
  local skill = profile.professions[requires.profession] or 0
  for _, craft in ipairs(consumable.crafts or {}) do
    if craft.profession == requires.profession and craft.skill <= skill then
      return true
    end
  end
  return false
end

---Filtra los consumibles que el personaje puede usar y tiene a su alcance, los candidatos a recomendación.
---@param catalog ElixiraConsumable[]
---@param profile ElixiraProfile
---@return ElixiraConsumable[]
function Catalog.recommendable(catalog, profile)
  local result = {}
  for _, consumable in ipairs(Catalog.eligible(catalog, profile)) do
    if Catalog.inReach(consumable, profile) then
      result[#result + 1] = consumable
    end
  end
  return result
end

ns.Catalog = Catalog
