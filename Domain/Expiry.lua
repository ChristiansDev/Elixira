local _, ns = ...

---@class ElixiraActiveEffect
---@field key string Identifica el efecto, por ejemplo "spell:2367" o "weapon:main".
---@field name string Nombre traducido para el aviso.
---@field icon number|nil Icono del efecto.
---@field remaining number Segundos que le quedan; 0 o menos si no tiene duración.

---@class ElixiraReadEffect
---@field key string
---@field name string
---@field icon number|nil
---@field expires number Hora de GetTime en que expira; 0 si no tiene duración.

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

---Recuerda cuándo expira cada efecto para seguir contándolo cuando el cliente lo oculta, como en combate (CA13.8).
---Una lectura completa reemplaza lo recordado; una incompleta suma lo leído
---y deja lo recordado hasta su hora de expiración.
---@param known table<string, ElixiraReadEffect> Efectos recordados; se modifica.
---@param fresh ElixiraReadEffect[] Efectos que el cliente dejó leer ahora.
---@param complete boolean Si el cliente dejó leer todo.
---@param now number Hora de GetTime.
---@return ElixiraActiveEffect[] active Ordenados por clave.
function Expiry.track(known, fresh, complete, now)
  if complete then
    for key in pairs(known) do
      known[key] = nil
    end
  end
  for _, effect in ipairs(fresh) do
    known[effect.key] = effect
  end
  local keys = {}
  for key, effect in pairs(known) do
    if effect.expires == 0 or effect.expires > now then
      keys[#keys + 1] = key
    else
      known[key] = nil
    end
  end
  table.sort(keys)
  local active = {}
  for index, key in ipairs(keys) do
    local effect = known[key]
    local remaining = effect.expires > 0 and effect.expires - now or 0
    active[index] = { key = key, name = effect.name, icon = effect.icon, remaining = remaining }
  end
  return active
end

ns.Expiry = Expiry
