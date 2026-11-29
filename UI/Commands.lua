local _, ns = ...

---@class ElixiraCommand
---@field action "toggle"|"list"|"config"|"spec"|"vendors"|"help"
---@field spec string|nil Especialización elegida; nil con "spec auto" para volver a la detección.

local Commands = {}

local SIMPLE = { list = true, config = true, vendors = true, help = true }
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
