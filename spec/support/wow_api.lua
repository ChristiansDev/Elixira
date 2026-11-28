local M = {}

---Crea una API de WoW simulada con lo mínimo que usan los archivos del addon.
---@param overrides table|nil Funciones o valores que reemplazan a los simulados por defecto.
---@return table api Tabla con las funciones globales simuladas.
function M.new(overrides)
  local printed = {}
  local api = {
    SlashCmdList = {},
    GetLocale = function()
      return "enUS"
    end,
    print = function(...)
      printed[#printed + 1] = table.concat({ ... }, " ")
    end,
    __printed = printed,
  }
  for key, value in pairs(overrides or {}) do
    api[key] = value
  end
  return api
end

return M
