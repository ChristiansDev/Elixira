local _, ns = ...

local Location = {}

---Devuelve el id de uiMap donde está el jugador, o nil si el cliente aún no lo sabe.
---@return number|nil
function Location.mapId()
  return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
end

ns.Location = Location
