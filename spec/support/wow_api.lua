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

---Crea un texto simulado que recuerda lo último que se le escribió.
---@return table text
local function newText()
  local text = setmetatable({}, stubMeta)
  function text:SetText(value)
    self.text = value
  end
  function text:GetText()
    return self.text
  end
  function text:SetTextColor(...)
    self.color = { ... }
  end
  function text:GetTextColor()
    return unpack(self.color or {})
  end
  function text:SetShown(shown)
    self.shown = shown == true
  end
  function text:IsShown()
    return self.shown == true
  end
  function text:GetStringWidth()
    return #(rawget(self, "text") or "") * 6
  end
  return text
end

---Crea un marco simulado que guarda sus eventos, su manejador, sus atributos seguros, su texto y si se ve.
---@param events table<string, boolean> Eventos registrados; se modifica.
---@param frames table[] Marcos creados; se modifica.
---@param kind string|nil Tipo de marco, por ejemplo "Button".
---@param template string|nil Plantilla, por ejemplo "SecureActionButtonTemplate".
---@param parent table|nil Marco padre.
---@return table frame
local function newFrame(events, frames, kind, template, parent)
  local fields = { scripts = {}, attributes = {}, kind = kind, template = template, parent = parent }
  local frame = setmetatable(fields, stubMeta)
  function frame.RegisterEvent(_, event)
    events[event] = true
  end
  function frame:SetScript(name, handler)
    self.scripts[name] = handler
  end
  function frame:SetAttribute(name, value)
    self.attributes[name] = value
  end
  function frame:GetAttribute(name)
    return self.attributes[name]
  end
  function frame:SetText(value)
    self.text = value
  end
  function frame:GetText()
    return self.text
  end
  function frame:SetPoint(...)
    self.point = { ... }
  end
  function frame:GetPoint()
    return unpack(self.point or {})
  end
  function frame:SetSize(width, height)
    self.width, self.height = width, height
  end
  function frame:GetWidth()
    return self.width or 0
  end
  function frame:GetHeight()
    return self.height or 0
  end
  function frame:Show()
    self.shown = true
  end
  function frame:SetShown(shown)
    self.shown = shown == true
  end
  function frame:Hide()
    self.shown = false
  end
  function frame:IsShown()
    return self.shown == true
  end
  function frame.CreateFontString()
    return newText()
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
  local printed, events, frames, timers, tickers = {}, {}, {}, {}, {}
  local api = {
    SlashCmdList = {},
    GetLocale = function()
      return "enUS"
    end,
    print = function(...)
      printed[#printed + 1] = table.concat({ ... }, " ")
    end,
    CreateFrame = function(kind, _, parent, template)
      return newFrame(events, frames, kind, template, parent)
    end,
    C_Timer = {
      After = function(delay, callback)
        timers[#timers + 1] = { delay = delay, run = callback }
      end,
      NewTicker = function(seconds, callback)
        tickers[#tickers + 1] = { seconds = seconds, run = callback }
      end,
    },
    GameTooltip = newTooltip(),
    ItemRefTooltip = newTooltip(),
    __printed = printed,
    __events = events,
    __frames = frames,
    __timers = timers,
    __tickers = tickers,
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
