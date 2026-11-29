local _, ns = ...

local ExportDialog = {}

local FRAME_NAME = "ElixiraExport"
local WIDTH = 460
local HEIGHT = 130
local PADDING = 16
local BOX_HEIGHT = 24

local frame
local content = ""

---Crea la ventana de exportación: un cuadro de texto de solo lectura con instrucciones para copiarlo.
---@return table frame
local function create()
  local dialog = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
  dialog:SetSize(WIDTH, HEIGHT)
  dialog:SetPoint("CENTER")
  dialog:SetFrameStrata("DIALOG")
  dialog:SetMovable(true)
  dialog:EnableMouse(true)
  dialog:RegisterForDrag("LeftButton")
  dialog:SetScript("OnDragStart", dialog.StartMoving)
  dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
  local title = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", dialog, "TOP", 0, -6)
  title:SetText(ns.L.EXPORT_TITLE)
  local hint = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", dialog, "TOPLEFT", PADDING, -34)
  hint:SetPoint("RIGHT", dialog, "RIGHT", -PADDING, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(ns.L.EXPORT_HINT)
  local box = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
  box:SetHeight(BOX_HEIGHT)
  box:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", PADDING + 4, PADDING)
  box:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -PADDING, PADDING)
  box:SetAutoFocus(true)
  box:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      self:SetText(content)
      self:HighlightText()
    end
  end)
  box:SetScript("OnEditFocusGained", function(self)
    self:HighlightText()
  end)
  box:SetScript("OnEscapePressed", function()
    dialog:Hide()
  end)
  dialog.box = box
  table.insert(UISpecialFrames, FRAME_NAME)
  return dialog
end

---Muestra un texto seleccionado para que el jugador lo copie con Ctrl+C (RV9).
---Si el jugador lo edita, vuelve al texto original, así lo copiado siempre es lo exportado.
---@param text string
function ExportDialog.show(text)
  content = text
  frame = frame or create()
  frame.box:SetText(content)
  frame:Show()
  frame.box:SetFocus()
  frame.box:HighlightText()
end

ns.ExportDialog = ExportDialog
