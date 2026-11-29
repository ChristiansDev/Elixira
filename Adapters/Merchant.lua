local _, ns = ...

local Merchant = {}

local FACTIONS = { Alliance = true, Horde = true }
local PERCENT = 100
local PRECISION = 10

---Extrae el id de PNJ de un GUID de criatura; devuelve nil para jugadores, mascotas u otros tipos (RV3).
---@param guid string|nil
---@return number|nil
local function npcIdFromGuid(guid)
  return guid and tonumber(guid:match("^Creature%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-"))
end

---Pasa una coordenada del mapa (0 a 1) a porcentaje con un decimal.
---@param value number
---@return number
local function percent(value)
  return math.floor(value * PERCENT * PRECISION + 0.5) / PRECISION
end

---Lee el mapa de zona y la posición del jugador, que tiene la ventana del mercader abierta junto al PNJ.
---@return number|nil mapId
---@return number|nil x
---@return number|nil y
local function playerLocation()
  local mapId = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not mapId then
    return nil
  end
  local position = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapId, "player")
  if not position then
    return mapId
  end
  local x, y = position:GetXY()
  return mapId, percent(x), percent(y)
end

---Lee los objetos que vende la ventana del mercader abierta, por id o, si el cliente no lo da, por enlace.
---@return number[]
local function merchantItems()
  local items = {}
  for index = 1, GetMerchantNumItems() do
    local itemId = GetMerchantItemID and GetMerchantItemID(index)
    if not itemId then
      local link = GetMerchantItemLink(index)
      itemId = link and tonumber(link:match("item:(%d+)"))
    end
    if itemId then
      items[#items + 1] = itemId
    end
  end
  return items
end

---Describe el mercader de la ventana abierta (MERCHANT_SHOW) con lo que vende y dónde está (RV1, RV3).
---@return ElixiraVendorSighting|nil sighting nil si la ventana no es de un PNJ.
function Merchant.sighting()
  local npcId = npcIdFromGuid(UnitGUID("npc"))
  local name = npcId and UnitName("npc")
  if not name then
    return nil
  end
  local faction = UnitFactionGroup("npc")
  local mapId, x, y = playerLocation()
  return {
    npcId = npcId,
    name = name,
    faction = FACTIONS[faction] and faction or "Neutral",
    mapId = mapId,
    x = x,
    y = y,
    items = merchantItems(),
  }
end

---Devuelve el nombre traducido de un mapa de zona.
---@param mapId number
---@return string|nil
function Merchant.zoneName(mapId)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapId)
  return info and info.name
end

ns.Merchant = Merchant
