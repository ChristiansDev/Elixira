local loader = require("spec.support.loader")

---Crea una API de interfaz simulada que recuerda el texto y la selección de los cuadros de texto.
---@return table api
---@return table boxes Cuadros de texto creados.
local function uiApi()
  local boxes = {}
  local meta = { __index = function() return function() end end }
  ---Crea un marco simulado; los cuadros de texto guardan su texto.
  ---@param kind string
  ---@return table
  local function newFrame(kind)
    local frame = setmetatable({ scripts = {}, shown = false }, meta)
    function frame:SetScript(name, handler) self.scripts[name] = handler end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame.CreateFontString() return newFrame("FontString") end
    if kind == "EditBox" then
      function frame:SetText(text) self.text = text end
      function frame:GetText() return self.text end
      function frame:HighlightText() self.highlighted = true end
      boxes[#boxes + 1] = frame
    end
    return frame
  end
  return {
    UIParent = {},
    UISpecialFrames = {},
    GetLocale = function() return "enUS" end,
    CreateFrame = function(kind) return newFrame(kind) end,
  }, boxes
end

describe("ExportDialog", function()
  it("RV9: muestra el texto seleccionado para copiarlo y lo restaura si se edita", function()
    local api, boxes = uiApi()
    local ns = loader.loadFiles({ "Locales/enUS.lua", "UI/ExportDialog.lua" }, api)
    ns.ExportDialog.show("ELXV1:1,H,,,,7,Ann")
    local box = boxes[1]
    assert.are.equal("ELXV1:1,H,,,,7,Ann", box.text)
    assert.is_true(box.highlighted)
    box.text = "otro"
    box.scripts.OnTextChanged(box, true)
    assert.are.equal("ELXV1:1,H,,,,7,Ann", box.text)
    ns.ExportDialog.show("ELXV1:2,H,,,,7,Bob")
    assert.are.equal(1, #boxes)
    assert.are.equal("ELXV1:2,H,,,,7,Bob", box.text)
    assert.are.same({ "ElixiraExport" }, api.UISpecialFrames)
  end)
end)
