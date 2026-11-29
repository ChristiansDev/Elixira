local _, ns = ...

---@class ElixiraVendorSighting
---@field npcId number Id del PNJ, sacado de su GUID.
---@field name string Nombre del PNJ en el idioma del cliente.
---@field faction "Alliance"|"Horde"|"Neutral"
---@field mapId number|nil Mapa de zona donde está.
---@field x number|nil Coordenada horizontal en porcentaje del mapa.
---@field y number|nil Coordenada vertical en porcentaje del mapa.
---@field items number[] Objetos que vende ahora.

---@class ElixiraVendor
---@field name string
---@field faction "Alliance"|"Horde"|"Neutral"
---@field mapId number|nil
---@field x number|nil
---@field y number|nil
---@field recipes table<number, boolean> Objetos de receta del catálogo que vende.

---@class ElixiraVendorStore
---@field version number
---@field vendors table<number, ElixiraVendor> Vendedores por id de PNJ.

local Vendors = {}

Vendors.VERSION = 1

local MAX_NAME_LENGTH = 64
local MAX_COORDINATE = 100
local FACTIONS = { Alliance = true, Horde = true, Neutral = true }
local FACTION_CODES = { Alliance = "A", Horde = "H", Neutral = "N" }

Vendors.EXPORT_PREFIX = "ELXV1:"

---Reúne los objetos de receta que enseñan las fabricaciones del catálogo (RV2).
---@param catalog ElixiraConsumable[]
---@return table<number, boolean> recipeItems
function Vendors.recipeItems(catalog)
  local items = {}
  for _, consumable in ipairs(catalog) do
    for _, craft in ipairs(consumable.crafts or {}) do
      if craft.recipe then
        items[craft.recipe] = true
      end
    end
  end
  return items
end

---Copia en un vendedor guardado el nombre, la facción y la ubicación de un avistamiento.
---@param vendor ElixiraVendor Se modifica.
---@param sighting ElixiraVendorSighting
---@return boolean changed true si algún campo cambió.
local function updateLocation(vendor, sighting)
  local changed = false
  for _, field in ipairs({ "name", "faction", "mapId", "x", "y" }) do
    if vendor[field] ~= sighting[field] then
      vendor[field] = sighting[field]
      changed = true
    end
  end
  return changed
end

---Guarda lo que vende un vendedor recién visitado (RV1, RV2, RV4).
---Solo se quedan los objetos de receta del catálogo; las recetas ya vistas no se olvidan aunque estén agotadas.
---@param store table<number, ElixiraVendor> Vendedores por id de PNJ; se modifica.
---@param sighting ElixiraVendorSighting
---@param recipeItems table<number, boolean> Objetos de receta del catálogo.
---@return boolean changed true si el almacén cambió.
function Vendors.record(store, sighting, recipeItems)
  local sold = {}
  for _, itemId in ipairs(sighting.items) do
    if recipeItems[itemId] then
      sold[#sold + 1] = itemId
    end
  end
  local vendor = store[sighting.npcId]
  if #sold == 0 and not vendor then
    return false
  end
  local changed = false
  if not vendor then
    vendor = { recipes = {} }
    store[sighting.npcId] = vendor
    changed = true
  end
  changed = updateLocation(vendor, sighting) or changed
  for _, itemId in ipairs(sold) do
    if not vendor.recipes[itemId] then
      vendor.recipes[itemId] = true
      changed = true
    end
  end
  return changed
end

---Lista los vendedores conocidos de un objeto de receta, ordenados por nombre (RV6).
---Oculta los de la facción contraria; sin facción del jugador los muestra todos.
---@param store table<number, ElixiraVendor> Vendedores por id de PNJ.
---@param recipeId number Objeto de receta.
---@param faction string|nil Facción del jugador.
---@return { npcId: number, name: string, faction: string, mapId: number|nil, x: number|nil, y: number|nil }[]
function Vendors.sellersOf(store, recipeId, faction)
  local sellers = {}
  for npcId, vendor in pairs(store) do
    local friendly = not faction or vendor.faction == "Neutral" or vendor.faction == faction
    if friendly and vendor.recipes[recipeId] then
      sellers[#sellers + 1] = {
        npcId = npcId, name = vendor.name, faction = vendor.faction, mapId = vendor.mapId, x = vendor.x, y = vendor.y,
      }
    end
  end
  table.sort(sellers, function(a, b)
    if a.name ~= b.name then
      return a.name < b.name
    end
    return a.npcId < b.npcId
  end)
  return sellers
end

---Copia un vendedor con su propia tabla de recetas.
---@param vendor ElixiraVendor
---@return ElixiraVendor
local function copyVendor(vendor)
  local recipes = {}
  for itemId in pairs(vendor.recipes) do
    recipes[itemId] = true
  end
  return { name = vendor.name, faction = vendor.faction, mapId = vendor.mapId, x = vendor.x, y = vendor.y,
    recipes = recipes }
end

---Junta los vendedores publicados con el addon y los aprendidos por el jugador, sin modificar ninguno (RV8).
---Las recetas se suman; el nombre y la ubicación de lo aprendido mandan, porque es lo que el jugador vio.
---@param seed table<number, ElixiraVendor> Vendedores publicados (Data/RecipeVendors.lua).
---@param learned table<number, ElixiraVendor> Vendedores aprendidos.
---@return table<number, ElixiraVendor>
function Vendors.merge(seed, learned)
  local merged = {}
  for npcId, vendor in pairs(seed) do
    merged[npcId] = copyVendor(vendor)
  end
  for npcId, vendor in pairs(learned) do
    local base = merged[npcId]
    local copy = copyVendor(vendor)
    for itemId in pairs(base and base.recipes or {}) do
      copy.recipes[itemId] = true
    end
    merged[npcId] = copy
  end
  return merged
end

---Ordena las claves numéricas de una tabla.
---@param record table<number, any>
---@return number[]
local function sortedIds(record)
  local ids = {}
  for id in pairs(record) do
    ids[#ids + 1] = id
  end
  table.sort(ids)
  return ids
end

---Quita del nombre los separadores del texto exportado y los códigos de escape del chat.
---@param name string
---@return string
local function exportName(name)
  return (name:gsub("[,;:|%c]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

---Escribe los vendedores aprendidos en una línea para enviarla y publicarla con el addon (RV9).
---Formato: ELXV1: y por vendedor "npcId,facción,mapa,x,y,receta+receta,nombre", separados por ";".
---@param store table<number, ElixiraVendor> Vendedores por id de PNJ.
---@return string|nil text nil si no hay vendedores.
function Vendors.encode(store)
  local entries = {}
  for _, npcId in ipairs(sortedIds(store)) do
    local vendor = store[npcId]
    local fields = {
      npcId, FACTION_CODES[vendor.faction] or "N", vendor.mapId or "", vendor.x or "", vendor.y or "",
      table.concat(sortedIds(vendor.recipes), "+"), exportName(vendor.name),
    }
    for index, value in ipairs(fields) do
      fields[index] = tostring(value)
    end
    entries[#entries + 1] = table.concat(fields, ",")
  end
  if #entries == 0 then
    return nil
  end
  return Vendors.EXPORT_PREFIX .. table.concat(entries, ";")
end

---Indica si un valor es un id entero positivo.
---@param value any
---@return boolean
local function isId(value)
  return type(value) == "number" and value > 0 and value % 1 == 0
end

---Indica si un valor es una coordenada en porcentaje del mapa.
---@param value any
---@return boolean
local function isCoordinate(value)
  return type(value) == "number" and value >= 0 and value <= MAX_COORDINATE
end

---Limpia un vendedor guardado; devuelve nil si no tiene nombre o ninguna receta válida.
---@param value any
---@return ElixiraVendor|nil
local function cleanVendor(value)
  if type(value) ~= "table" or type(value.name) ~= "string" or type(value.recipes) ~= "table" then
    return nil
  end
  local recipes, any = {}, false
  for itemId, flag in pairs(value.recipes) do
    if isId(itemId) and flag == true then
      recipes[itemId] = true
      any = true
    end
  end
  if not any then
    return nil
  end
  local vendor = {
    name = value.name:sub(1, MAX_NAME_LENGTH),
    faction = FACTIONS[value.faction] and value.faction or "Neutral",
    mapId = isId(value.mapId) and value.mapId or nil,
    recipes = recipes,
  }
  if isCoordinate(value.x) and isCoordinate(value.y) then
    vendor.x, vendor.y = value.x, value.y
  end
  return vendor
end

---Valida los vendedores guardados (ElixiraVendors) al cargar (RV5).
---Cualquier vendedor o campo con tipo o rango incorrecto se descarta, así un archivo corrupto no rompe el addon.
---@param saved any Contenido de ElixiraVendors al cargar.
---@return ElixiraVendorStore
function Vendors.sanitize(saved)
  local source = type(saved) == "table" and type(saved.vendors) == "table" and saved.vendors or {}
  local vendors = {}
  for npcId, value in pairs(source) do
    local vendor = isId(npcId) and cleanVendor(value)
    if vendor then
      vendors[npcId] = vendor
    end
  end
  return { version = Vendors.VERSION, vendors = vendors }
end

ns.Vendors = Vendors
