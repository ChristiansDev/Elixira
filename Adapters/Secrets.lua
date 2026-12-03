local _, ns = ...

local Secrets = {}

---Indica si el cliente deja leer todos los valores; en WoW Forever algunos llegan como secretos (CA13.6, CA19.9).
---@param ... any
---@return boolean
function Secrets.readable(...)
  if not issecretvalue then
    return true
  end
  for index = 1, select("#", ...) do
    if issecretvalue((select(index, ...))) then
      return false
    end
  end
  return true
end

ns.Secrets = Secrets
