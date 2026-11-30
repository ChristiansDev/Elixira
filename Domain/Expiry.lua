local _, ns = ...

---@class ElixiraActiveEffect
---@field key string Identifica el efecto, por ejemplo "spell:2367" o "weapon:main".
---@field name string Nombre traducido para el aviso.
---@field icon number|nil Icono del efecto.
---@field remaining number Segundos que le quedan; 0 o menos si no tiene duración.

---@class ElixiraExpiring
---@field name string
---@field icon number|nil
---@field seconds number Segundos que le quedan, redondeados hacia arriba.

local Expiry = {}

---Devuelve los efectos que acaban de bajar del umbral, una sola vez por efecto (RF13).
---Un efecto vuelve a poder avisar cuando desaparece o se renueva por encima del umbral.
---@param active ElixiraActiveEffect[]
---@param threshold number Segundos.
---@param warned table<string, boolean> Efectos ya avisados; se modifica.
---@return ElixiraExpiring[]
function Expiry.due(active, threshold, warned)
  local due, seen = {}, {}
  for _, effect in ipairs(active) do
    local expiring = effect.remaining > 0 and effect.remaining <= threshold
    if expiring then
      seen[effect.key] = true
      if not warned[effect.key] then
        warned[effect.key] = true
        due[#due + 1] = { name = effect.name, icon = effect.icon, seconds = math.ceil(effect.remaining) }
      end
    end
  end
  for key in pairs(warned) do
    if not seen[key] then
      warned[key] = nil
    end
  end
  return due
end

ns.Expiry = Expiry
