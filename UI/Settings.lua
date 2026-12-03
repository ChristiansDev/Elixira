local _, ns = ...

---@class ElixiraMinimapSettings
---@field hide boolean
---@field minimapPos number|nil Ángulo del icono alrededor del minimapa, lo gestiona LibDBIcon.

---@class ElixiraSettings
---@field version number
---@field tooltip boolean Muestra la línea de Elixira en los tooltips.
---@field notifier boolean Avisa en el chat al subir de nivel si hay mejoras.
---@field forcedSpec string|nil Especialización elegida a mano.
---@field minimap ElixiraMinimapSettings
---@field recipes table<string, table<number, boolean>> Objetos fabricables conocidos por profesión.
---@field collapsed table<string, boolean> Categorías plegadas en Recomendaciones (CA15.6).
---@field expiry ElixiraExpirySettings Aviso de buffs por expirar (RF13).
---@field sets ElixiraSet[] Sets de bebibles (RF17).
---@field updates ElixiraUpdateSettings Aviso de nuevas versiones (RF19).

---@class ElixiraUpdateSettings
---@field enabled boolean Avisa en el chat de una versión más nueva.
---@field latest string|nil Versión más nueva conocida, X.Y.Z.

---@class ElixiraExpirySettings
---@field enabled boolean
---@field seconds number Umbral en segundos, de 5 a 60.

local Settings = {}

Settings.VERSION = 1

local MAX_KEY_LENGTH = 32
local FULL_CIRCLE = 360
local EXPIRY_DEFAULT, EXPIRY_MIN, EXPIRY_MAX = 20, 5, 60

---Crea los ajustes por defecto en una tabla nueva.
---@return ElixiraSettings
function Settings.defaults()
  return {
    version = Settings.VERSION,
    tooltip = true,
    notifier = true,
    minimap = { hide = false },
    recipes = {},
    collapsed = {},
    expiry = { enabled = true, seconds = EXPIRY_DEFAULT },
    sets = {},
    updates = { enabled = true },
  }
end

---Devuelve el valor si es booleano, o el de defecto si no.
---@param value any
---@param default boolean
---@return boolean
local function boolean(value, default)
  if type(value) == "boolean" then
    return value
  end
  return default
end

---Acepta solo claves cortas y alfabéticas, como una especialización o una categoría.
---@param value any
---@return string|nil
local function alphaKey(value)
  if type(value) == "string" and #value <= MAX_KEY_LENGTH and value:match("^%a+$") then
    return value
  end
  return nil
end

---Limpia los ajustes del icono del minimapa.
---@param value any
---@return ElixiraMinimapSettings
local function minimap(value)
  local source = type(value) == "table" and value or {}
  local result = { hide = boolean(source.hide, false) }
  local position = source.minimapPos
  if type(position) == "number" and position >= 0 and position <= FULL_CIRCLE then
    result.minimapPos = position
  end
  return result
end

---Indica si un valor es un id de objeto válido.
---@param value any
---@return boolean
local function isItemId(value)
  return type(value) == "number" and value > 0 and value % 1 == 0
end

---Limpia las recetas guardadas, quedándose solo con profesiones de texto e ids enteros positivos.
---@param value any
---@return table<string, table<number, boolean>>
local function recipes(value)
  local result = {}
  for profession, known in pairs(type(value) == "table" and value or {}) do
    if type(profession) == "string" and type(known) == "table" then
      local clean = {}
      for itemId, flag in pairs(known) do
        if isItemId(itemId) and flag == true then
          clean[itemId] = true
        end
      end
      result[profession] = clean
    end
  end
  return result
end

---Acepta un umbral de aviso de expiración entero entre 5 y 60 segundos.
---@param value any
---@return number|nil seconds nil si no es válido.
function Settings.expirySeconds(value)
  if type(value) == "number" and value % 1 == 0 and value >= EXPIRY_MIN and value <= EXPIRY_MAX then
    return value
  end
  return nil
end

---Limpia los ajustes del aviso de expiración.
---@param value any
---@return ElixiraExpirySettings
local function expiry(value)
  local source = type(value) == "table" and value or {}
  return {
    enabled = boolean(source.enabled, true),
    seconds = Settings.expirySeconds(source.seconds) or EXPIRY_DEFAULT,
  }
end

---Limpia los ajustes del aviso de nuevas versiones; latest solo se conserva si es una versión válida (CA19.15).
---@param value any
---@return ElixiraUpdateSettings
local function updates(value)
  local source = type(value) == "table" and value or {}
  local latest = ns.Version.parse(source.latest) and source.latest or nil
  return { enabled = boolean(source.enabled, true), latest = latest }
end

---Limpia las categorías plegadas: claves cortas y alfabéticas con valor true.
---@param value any
---@return table<string, boolean>
local function collapsed(value)
  local result = {}
  if type(value) ~= "table" then
    return result
  end
  for category, folded in pairs(value) do
    if folded == true and alphaKey(category) then
      result[category] = true
    end
  end
  return result
end

---Limpia los ids de un set: enteros positivos, sin repetir y como máximo Sets.MAX_ITEMS.
---@param value any
---@return number[]
local function setItems(value)
  local result, seen = {}, {}
  for _, itemId in ipairs(type(value) == "table" and value or {}) do
    if #result >= ns.Sets.MAX_ITEMS then
      break
    end
    if isItemId(itemId) and not seen[itemId] then
      seen[itemId] = true
      result[#result + 1] = itemId
    end
  end
  return result
end

---Limpia los sets de bebibles: nombre válido y único, ids limpios y como máximo Sets.MAX_SETS (CA17.7).
---@param value any
---@return ElixiraSet[]
local function sets(value)
  local result, names = {}, {}
  for _, set in ipairs(type(value) == "table" and value or {}) do
    if #result >= ns.Sets.MAX_SETS then
      break
    end
    local name = type(set) == "table" and ns.Sets.validName(set.name)
    if name and not names[name] then
      names[name] = true
      result[#result + 1] = { name = name, items = setItems(set.items) }
    end
  end
  return result
end

---Valida los ajustes guardados (ElixiraDB) y los migra a la versión actual.
---Cualquier valor con tipo o rango incorrecto vuelve al de defecto, así un archivo corrupto no rompe el addon.
---@param saved any Contenido de ElixiraDB al cargar.
---@return ElixiraSettings
function Settings.sanitize(saved)
  local source = type(saved) == "table" and saved or {}
  local defaults = Settings.defaults()
  return {
    version = Settings.VERSION,
    tooltip = boolean(source.tooltip, defaults.tooltip),
    notifier = boolean(source.notifier, defaults.notifier),
    forcedSpec = alphaKey(source.forcedSpec),
    minimap = minimap(source.minimap),
    recipes = recipes(source.recipes),
    collapsed = collapsed(source.collapsed),
    expiry = expiry(source.expiry),
    sets = sets(source.sets),
    updates = updates(source.updates),
  }
end

ns.Settings = Settings
