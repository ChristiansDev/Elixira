local _, ns = ...

---@class ElixiraTalentTab
---@field key string Identificador de la especialización del árbol, por ejemplo "arms".
---@field points number Puntos gastados en el árbol.

---@class ElixiraProfile
---@field class string Clase en mayúsculas, como la devuelve UnitClass, por ejemplo "WARRIOR".
---@field spec string|nil Especialización activa, o nil si aún no hay puntos de talento.
---@field level number Nivel del personaje.
---@field faction string "Alliance" o "Horde".
---@field professions table<string, number> Nivel de habilidad por profesión.

---@class ElixiraProfileInput
---@field class string
---@field level number
---@field faction string
---@field tabs ElixiraTalentTab[]|nil Árboles de talentos del grupo activo.
---@field forcedSpec string|nil Especialización elegida a mano en los ajustes.
---@field professions table<string, number>|nil

local Profile = {}

Profile.SPECS = {
  WARRIOR = { "arms", "fury", "protection" },
  PALADIN = { "holy", "protection", "retribution" },
  HUNTER = { "beastMastery", "marksmanship", "survival" },
  ROGUE = { "assassination", "combat", "subtlety" },
  PRIEST = { "discipline", "holy", "shadow" },
  SHAMAN = { "elemental", "enhancement", "restoration" },
  MAGE = { "arcane", "fire", "frost" },
  WARLOCK = { "affliction", "demonology", "destruction" },
  DRUID = { "balance", "feral", "restoration" },
}

local CLASSES_WITHOUT_MANA = {
  WARRIOR = true,
  ROGUE = true,
}

---Devuelve la especialización del árbol con más puntos; en empate, la del primer árbol.
---@param tabs ElixiraTalentTab[]|nil Árboles en el orden del cliente.
---@return string|nil spec La especialización, o nil si no hay puntos gastados.
function Profile.specFromTabs(tabs)
  local bestKey, bestPoints = nil, 0
  for _, tab in ipairs(tabs or {}) do
    if tab.points > bestPoints then
      bestKey, bestPoints = tab.key, tab.points
    end
  end
  return bestKey
end

---Reparte los nodos de un árbol de talentos único en los árboles de la clase según su posición horizontal.
---WoW Forever dibuja los tres árboles uno al lado del otro en un solo árbol de C_Traits, de izquierda a derecha.
---@param keys string[] Especializaciones de la clase en el orden de sus árboles.
---@param nodes { posX: number, ranks: number }[] Nodos del árbol con los puntos comprados.
---@return ElixiraTalentTab[] tabs Vacía si no hay nodos o claves.
function Profile.tabsFromPositions(keys, nodes)
  if #keys == 0 or #nodes == 0 then
    return {}
  end
  local minX, maxX = math.huge, -math.huge
  for _, node in ipairs(nodes) do
    minX, maxX = math.min(minX, node.posX), math.max(maxX, node.posX)
  end
  local tabs = {}
  for index, key in ipairs(keys) do
    tabs[index] = { key = key, points = 0 }
  end
  local span = maxX - minX + 1
  for _, node in ipairs(nodes) do
    local tab = tabs[math.floor((node.posX - minX) * #keys / span) + 1]
    tab.points = tab.points + node.ranks
  end
  return tabs
end

---Crea el perfil del personaje a partir de datos ya leídos del cliente.
---@param input ElixiraProfileInput
---@return ElixiraProfile profile
function Profile.new(input)
  return {
    class = input.class,
    spec = input.forcedSpec or Profile.specFromTabs(input.tabs),
    level = input.level,
    faction = input.faction,
    professions = input.professions or {},
  }
end

---Indica si la clase del perfil usa maná.
---@param profile { class: string }
---@return boolean
function Profile.usesMana(profile)
  return not CLASSES_WITHOUT_MANA[profile.class]
end

---Devuelve una copia del perfil con otro nivel.
---@param profile ElixiraProfile
---@param level number
---@return ElixiraProfile
function Profile.atLevel(profile, level)
  local copy = {}
  for key, value in pairs(profile) do
    copy[key] = value
  end
  copy.level = level
  return copy
end

---Indica si la especialización existe para la clase.
---@param class string
---@param spec string|nil
---@return boolean
function Profile.isSpecOf(class, spec)
  for _, key in ipairs(Profile.SPECS[class] or {}) do
    if key == spec then
      return true
    end
  end
  return false
end

ns.Profile = Profile
