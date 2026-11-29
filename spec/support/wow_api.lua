local M = {}

local stubMeta = {}

---Crea un objeto de interfaz simulado: cualquier método existe, no hace nada y devuelve otro objeto simulado.
---@return table
local function stub()
  return setmetatable({}, stubMeta)
end

stubMeta.__index = function()
  return function()
    return stub()
  end
end

---Crea un marco simulado que guarda sus eventos y su manejador.
---@param events table<string, boolean> Eventos registrados; se modifica.
---@param frames table[] Marcos creados; se modifica.
---@return table frame
local function newFrame(events, frames)
  local frame = setmetatable({ scripts = {} }, stubMeta)
  function frame.RegisterEvent(_, event)
    events[event] = true
  end
  function frame:SetScript(name, handler)
    self.scripts[name] = handler
  end
  frames[#frames + 1] = frame
  return frame
end

---Crea un tooltip simulado que acepta ganchos y líneas.
---@return table tooltip
local function newTooltip()
  local tooltip = { scripts = {} }
  function tooltip:HookScript(name, handler)
    self.scripts[name] = handler
  end
  function tooltip.AddLine() end
  function tooltip.GetItem() end
  return tooltip
end

---Crea una API de WoW simulada con lo mínimo que usan los archivos del addon.
---@param overrides table|nil Funciones o valores que reemplazan a los simulados por defecto.
---@return table api Tabla con las funciones globales simuladas.
function M.new(overrides)
  local printed, events, frames = {}, {}, {}
  local api = {
    SlashCmdList = {},
    time = os.time,
    GetLocale = function()
      return "enUS"
    end,
    print = function(...)
      printed[#printed + 1] = table.concat({ ... }, " ")
    end,
    CreateFrame = function()
      return newFrame(events, frames)
    end,
    GameTooltip = newTooltip(),
    ItemRefTooltip = newTooltip(),
    __printed = printed,
    __events = events,
    __frames = frames,
  }
  ---Dispara un evento en todos los marcos creados, como hace el cliente.
  ---@param event string
  ---@param ... any Argumentos del evento.
  function api.__fire(event, ...)
    for _, frame in ipairs(frames) do
      local handler = frame.scripts.OnEvent
      if handler and events[event] then
        handler(frame, event, ...)
      end
    end
  end
  for key, value in pairs(overrides or {}) do
    api[key] = value
  end
  return api
end

return M
