local _, ns = ...

---@class ElixiraMinimapSettings
---@field hide boolean
---@field minimapPos number|nil Ángulo del icono alrededor del minimapa, lo gestiona LibDBIcon.

---@class ElixiraAuctionSettings
---@field enabled boolean Avisa de pasar por la subasta al llegar a una ciudad.
---@field maps table<number, boolean> Mapas donde el jugador abrió la subasta.
---@field snoozed table<number, number> Fin del aplazamiento por id de objeto, en segundos.
---@field remindedAt number|nil Momento del último aviso.

---@class ElixiraSettings
---@field version number
---@field tooltip boolean Muestra la línea de Elixira en los tooltips.
---@field notifier boolean Avisa en el chat al subir de nivel si hay mejoras.
---@field forcedSpec string|nil Especialización elegida a mano.
---@field minimap ElixiraMinimapSettings
---@field recipes table<string, table<number, boolean>> Objetos fabricables conocidos por profesión.
---@field auction ElixiraAuctionSettings

local Settings = {}

Settings.VERSION = 1

local MAX_SPEC_LENGTH = 32
local FULL_CIRCLE = 360

---Crea los ajustes por defecto en una tabla nueva.
---@return ElixiraSettings
function Settings.defaults()
  return {
    version = Settings.VERSION,
    tooltip = true,
    notifier = true,
    minimap = { hide = false },
    recipes = {},
    auction = { enabled = true, maps = {}, snoozed = {} },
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

---Acepta solo claves de especialización cortas y alfabéticas.
---@param value any
---@return string|nil
local function specKey(value)
  if type(value) == "string" and #value <= MAX_SPEC_LENGTH and value:match("^%a+$") then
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

---Indica si un valor es un momento válido en segundos.
---@param value any
---@return boolean
local function isTime(value)
  return type(value) == "number" and value >= 0 and value % 1 == 0
end

---Limpia los ajustes del aviso de subasta: ids enteros positivos y momentos válidos (AR8).
---@param value any
---@return ElixiraAuctionSettings
local function auction(value)
  local source = type(value) == "table" and value or {}
  local result = { enabled = boolean(source.enabled, true), maps = {}, snoozed = {} }
  for mapId, flag in pairs(type(source.maps) == "table" and source.maps or {}) do
    if isItemId(mapId) and flag == true then
      result.maps[mapId] = true
    end
  end
  for itemId, untilTime in pairs(type(source.snoozed) == "table" and source.snoozed or {}) do
    if isItemId(itemId) and isTime(untilTime) then
      result.snoozed[itemId] = untilTime
    end
  end
  if isTime(source.remindedAt) then
    result.remindedAt = source.remindedAt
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
    forcedSpec = specKey(source.forcedSpec),
    minimap = minimap(source.minimap),
    recipes = recipes(source.recipes),
    auction = auction(source.auction),
  }
end

ns.Settings = Settings
