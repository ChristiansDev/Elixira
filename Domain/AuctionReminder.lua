local _, ns = ...

local AuctionReminder = {}

AuctionReminder.COOLDOWN_SECONDS = 30 * 60
AuctionReminder.SNOOZE_SECONDS = 24 * 60 * 60
AuctionReminder.MAX_ITEMS = 8
AuctionReminder.MAX_LEARNED_MAPS = 20

local CAPITALS = {
  Alliance = { [1453] = true, [1455] = true, [1457] = true },
  Horde = { [1454] = true, [1456] = true, [1458] = true },
}

---Indica si en un mapa hay casa de subastas para el jugador: una capital de su facción o un mapa aprendido (AR2).
---@param mapId number|nil Id de uiMap del jugador.
---@param faction string|nil "Alliance" o "Horde".
---@param learned table<number, boolean> Mapas donde el jugador abrió la subasta.
---@return boolean
function AuctionReminder.isAuctionMap(mapId, faction, learned)
  if not mapId then
    return false
  end
  local capitals = CAPITALS[faction] or {}
  return capitals[mapId] == true or learned[mapId] == true
end

---Indica si el jugador acaba de llegar a un mapa con subasta desde uno sin ella (AR1).
---@param previousMapId number|nil Mapa anterior; nil al entrar en el juego.
---@param mapId number|nil Mapa actual.
---@param faction string|nil
---@param learned table<number, boolean>
---@return boolean
function AuctionReminder.isArrival(previousMapId, mapId, faction, learned)
  return AuctionReminder.isAuctionMap(mapId, faction, learned)
    and not AuctionReminder.isAuctionMap(previousMapId, faction, learned)
end

---Indica si pasó suficiente tiempo desde el último aviso (AR4).
---@param remindedAt number|nil Momento del último aviso, en segundos.
---@param now number
---@return boolean
function AuctionReminder.canRemind(remindedAt, now)
  return not remindedAt or now - remindedAt >= AuctionReminder.COOLDOWN_SECONDS
end

---Lista los consumibles recomendados que faltan en las bolsas y no están pospuestos, ordenados por slot (AR3).
---@param recommendations table<string, ElixiraRecommendation>
---@param inventory table<number, number> Cantidad por id de objeto.
---@param snoozed table<number, number> Fin del aplazamiento por id de objeto.
---@param now number
---@return ElixiraConsumable[]
function AuctionReminder.missing(recommendations, inventory, snoozed, now)
  local slots = {}
  for slot, recommendation in pairs(recommendations) do
    local id = recommendation.item.id
    local isSnoozed = (snoozed[id] or 0) > now
    if (inventory[id] or 0) == 0 and not isSnoozed then
      slots[#slots + 1] = slot
    end
  end
  table.sort(slots)
  local items = {}
  for index = 1, math.min(#slots, AuctionReminder.MAX_ITEMS) do
    items[index] = recommendations[slots[index]].item
  end
  return items
end

---Pospone los avisos de los objetos indicados durante SNOOZE_SECONDS (AR6).
---@param snoozed table<number, number> Se modifica.
---@param itemIds number[]
---@param now number
function AuctionReminder.snooze(snoozed, itemIds, now)
  for _, itemId in ipairs(itemIds) do
    snoozed[itemId] = now + AuctionReminder.SNOOZE_SECONDS
  end
end

---Quita los aplazamientos que ya vencieron (AR8).
---@param snoozed table<number, number> Se modifica.
---@param now number
function AuctionReminder.prune(snoozed, now)
  for itemId, untilTime in pairs(snoozed) do
    if untilTime <= now then
      snoozed[itemId] = nil
    end
  end
end

---Recuerda un mapa donde el jugador abrió la subasta, hasta MAX_LEARNED_MAPS (AR2).
---@param maps table<number, boolean> Se modifica.
---@param mapId number|nil
---@return boolean learned true si el mapa es nuevo y se guardó.
function AuctionReminder.learn(maps, mapId)
  if not mapId or maps[mapId] then
    return false
  end
  local count = 0
  for _ in pairs(maps) do
    count = count + 1
  end
  if count >= AuctionReminder.MAX_LEARNED_MAPS then
    return false
  end
  maps[mapId] = true
  return true
end

ns.AuctionReminder = AuctionReminder
