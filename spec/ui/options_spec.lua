local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "UI/Settings.lua", "UI/Options.lua" }

---Instala el panel de opciones con unos ajustes en memoria.
---@return table api
---@return ElixiraSettings db
local function install()
  local api = require("spec.support.wow_api").new()
  local ns = loader.load(FILES, loader.sandbox(api))
  local db = ns.Settings.defaults()
  ns.Options.install({ db = function() return db end, onMinimapChanged = function() end })
  return api, db, ns
end

---Cuenta los controles de ajustes creados dentro de un marco.
---@param api table
---@param parent table
---@return number
local function controlsIn(api, parent)
  local count = 0
  for _, frame in ipairs(api.__frames) do
    if frame.parent == parent and (frame.kind == "CheckButton" or frame.kind == "Slider") then
      count = count + 1
    end
  end
  return count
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

  it("CA16.1: Options.build pone los mismos controles en otro marco, como la sección Ajustes del panel", function()
    local api, _, ns = install()
    local menu
    for _, frame in ipairs(api.__frames) do
      menu = menu or (rawget(frame, "name") and frame)
    end
    local section = api.CreateFrame("Frame")
    ns.Options.build(section)
    assert.are.equal(6, controlsIn(api, menu))
    assert.are.equal(6, controlsIn(api, section))
  end)

  it("CA19.16: una casilla activa o desactiva el aviso de nuevas versiones", function()
    local api, db = install()
    local boxes = {}
    for _, frame in ipairs(api.__frames) do
      if frame.kind == "CheckButton" then
        boxes[#boxes + 1] = frame
      end
    end
    local box = boxes[4]
    box.GetChecked = function() return false end
    box.scripts.OnClick(box)
    assert.is_false(db.updates.enabled)
  end)
end)
