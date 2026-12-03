local _, ns = ...

---@class ElixiraCommand
---@field action "toggle"|"list"|"config"|"spec"|"warn"|"version"|"help"
---@field spec string|nil Especialización elegida; nil con "spec auto" para volver a la detección.
---@field seconds number|nil Umbral del aviso de expiración pedido con "warn <segundos>".
---@field off boolean|nil true con "warn off" para desactivar el aviso.

local Commands = {}

local SIMPLE = { list = true, config = true, version = true, help = true }
local MAX_SPEC_LENGTH = 32

---Interpreta el texto escrito tras /elixira o /elx.
---Solo acepta palabras conocidas y claves alfabéticas cortas; el resto muestra la ayuda.
---@param message string|nil
---@return ElixiraCommand
function Commands.parse(message)
  local text = (message or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then
    return { action = "toggle" }
  end
  if SIMPLE[text] then
    return { action = text }
  end
  if text == "warn off" then
    return { action = "warn", off = true }
  end
  local seconds = text:match("^warn%s+(%d%d?%d?)$")
  if seconds then
    return { action = "warn", seconds = tonumber(seconds) }
  end
  local spec = text:match("^spec%s+(%a+)$")
  if spec == "auto" then
    return { action = "spec" }
  end
  if spec and #spec <= MAX_SPEC_LENGTH then
    return { action = "spec", spec = spec }
  end
  return { action = "help" }
end

ns.Commands = Commands
