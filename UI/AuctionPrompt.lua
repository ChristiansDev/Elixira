local addonName, ns = ...

local AuctionPrompt = {}

local WIDTH = 340
local PADDING = 12
local TITLE_HEIGHT = 28
local MESSAGE_HEIGHT = 44
local ROW_HEIGHT = 22
local ICON_SIZE = 18
local CHECK_SIZE = 22
local FOOTER_HEIGHT = 40
local BUTTON_HEIGHT = 22
local BUTTON_WIDTH = 150
local QUESTION_ICON = 134400

local frame
local rows = {}
local mode
local shownItems = {}

---Cierra la ventana y olvida el modo actual.
local function close()
  mode = nil
  if frame then
    frame:Hide()
  end
end

---Crea un botón estándar del juego con un rol para reconocerlo.
---@param role string
---@param onClick fun()
---@return table button
local function createButton(role, onClick)
  local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  button.role = role
  button:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
  button:SetScript("OnClick", onClick)
  return button
end

---Crea el marco la primera vez que se muestra, con la plantilla estándar del juego.
local function ensureFrame()
  if frame then
    return
  end
  frame = CreateFrame("Frame", addonName .. "AuctionPrompt", UIParent, "BasicFrameTemplateWithInset")
  frame:Hide()
  frame:SetPoint("TOP", UIParent, "TOP", 0, -120)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetScript("OnHide", function()
    mode = nil
  end)
  frame:SetFrameStrata("DIALOG")
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.title:SetPoint("TOP", frame, "TOP", 0, -5)
  frame.title:SetText(ns.L.PANEL_TITLE)
  frame.message = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.message:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -TITLE_HEIGHT)
  frame.message:SetWidth(WIDTH - PADDING * 2)
  frame.message:SetJustifyH("LEFT")
  frame.primary = createButton("skip", function() end)
  frame.primary:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PADDING, PADDING)
  frame.secondary = createButton("close", close)
  frame.secondary:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PADDING, PADDING)
end

---Crea una fila con casilla, icono y nombre del objeto.
---@return table row
local function createRow()
  local row = CreateFrame("Frame", nil, frame)
  row.role = "row"
  row:SetSize(WIDTH - PADDING * 2, ROW_HEIGHT)
  row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
  row.check:SetSize(CHECK_SIZE, CHECK_SIZE)
  row.check:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.check:SetScript("OnClick", function(self)
    self.checked = not self.checked
    self:SetChecked(self.checked)
  end)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  return row
end

---Pinta las filas de los objetos; con casillas marcadas en el modo de seguimiento.
---@param items ElixiraConsumable[]
---@param names ElixiraNames
---@param withChecks boolean
local function paintRows(items, names, withChecks)
  for index, item in ipairs(items) do
    local row = rows[index] or createRow()
    rows[index] = row
    row.itemId = item.id
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING, -TITLE_HEIGHT - MESSAGE_HEIGHT - (index - 1) * ROW_HEIGHT)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", row, "LEFT", withChecks and CHECK_SIZE + 4 or 0, 0)
    row.icon:SetTexture(ns.Items.icon(item.id) or QUESTION_ICON)
    row.name:SetText(names.item(item.id))
    row.check.role = withChecks and "check" or nil
    row.check.checked = true
    row.check:SetChecked(true)
    row.check:SetShown(withChecks)
    row:Show()
  end
  for index = #items + 1, #rows do
    rows[index].itemId = nil
    rows[index].check.role = nil
    rows[index]:Hide()
  end
end

---Muestra la ventana en un modo con sus textos y su acción principal.
---@param newMode "reminder"|"followUp"
---@param items ElixiraConsumable[]
---@param names ElixiraNames
---@param texts { message: string, primary: string, secondary: string }
---@param onPrimary fun()
local function show(newMode, items, names, texts, onPrimary)
  ensureFrame()
  shownItems = items
  paintRows(items, names, newMode == "followUp")
  frame.message:SetText(texts.message)
  frame.primary.role = newMode == "followUp" and "snooze" or "skip"
  frame.primary:SetText(texts.primary)
  frame.primary:SetScript("OnClick", function()
    close()
    onPrimary()
  end)
  frame.secondary:SetText(texts.secondary)
  frame.secondary:SetShown(newMode == "followUp")
  frame:SetSize(WIDTH, TITLE_HEIGHT + MESSAGE_HEIGHT + #items * ROW_HEIGHT + FOOTER_HEIGHT)
  frame:Show()
  mode = newMode
end

---Muestra el aviso al llegar a una ciudad con subasta, con los consumibles que faltan (AR1, AR5).
---@param items ElixiraConsumable[]
---@param names ElixiraNames
---@param onSkip fun() Se llama al pulsar Omitir.
function AuctionPrompt.showReminder(items, names, onSkip)
  local L = ns.L
  show("reminder", items, names, { message = L.AUCTION_REMINDER, primary = L.AUCTION_SKIP, secondary = "" }, onSkip)
end

---Pregunta, al cerrar la subasta, qué consumibles no encontró el jugador (AR6).
---@param items ElixiraConsumable[]
---@param names ElixiraNames
---@param onSnooze fun(itemIds: number[]) Recibe los ids marcados al pulsar No avisar.
function AuctionPrompt.showFollowUp(items, names, onSnooze)
  local L = ns.L
  local texts = { message = L.AUCTION_FOLLOW_UP, primary = L.AUCTION_SNOOZE, secondary = L.AUCTION_CLOSE }
  show("followUp", items, names, texts, function()
    local checked = {}
    for index, item in ipairs(shownItems) do
      if rows[index].check.checked then
        checked[#checked + 1] = item.id
      end
    end
    onSnooze(checked)
  end)
end

---Devuelve el modo de la ventana abierta, o nil si está cerrada.
---@return "reminder"|"followUp"|nil
function AuctionPrompt.mode()
  return mode
end

---Cierra la ventana si está abierta.
function AuctionPrompt.hide()
  close()
end

ns.AuctionPrompt = AuctionPrompt
