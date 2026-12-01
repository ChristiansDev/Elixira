local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Domain/Modes.lua", "UI/Settings.lua", "UI/Options.lua" }

---Instala el panel de opciones con unos ajustes en memoria.
---@return table api
---@return ElixiraSettings db
local function install()
  local api = require("spec.support.wow_api").new()
  local ns = loader.load(FILES, loader.sandbox(api))
  local db = ns.Settings.defaults()
  ns.Options.install({ db = function() return db end, onMinimapChanged = function() end })
  return api, db
end

---Busca el deslizador del umbral de aviso.
---@param api table
---@return table|nil slider
local function sliderOf(api)
  for _, frame in ipairs(api.__frames) do
    if frame.kind == "Slider" then
      return frame
    end
  end
end

describe("Opciones", function()
  it("CA13.7: un deslizador de 5 a 60 s cambia el umbral del aviso sin comandos", function()
    local api, db = install()
    local slider = assert(sliderOf(api))
    slider.scripts.OnShow(slider)
    assert.are.equal("Warn 20 s before it expires", slider.label.text)
    slider.scripts.OnValueChanged(slider, 34.6)
    assert.are.equal(35, db.expiry.seconds)
    assert.are.equal("Warn 35 s before it expires", slider.label.text)
    slider.scripts.OnValueChanged(slider, 90)
    assert.are.equal(35, db.expiry.seconds)
  end)
end)
