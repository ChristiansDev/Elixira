local addonName, ns = ...

local Panel = {}

local WIDTH = 460
local ROW_HEIGHT = 36
local HEADER_HEIGHT = 34
local PADDING = 12
local ICON_SIZE = 28
local QUESTION_ICON = 134400

local FRAME_NAME = addonName .. "Panel"

local frame
local rowFrames = {}

---Muestra el tooltip del juego del objeto de la fila, con las líneas de Elixira incluidas.
---@param row table
local function showItemTooltip(row)
  GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(row.itemId)
  GameTooltip:Show()
end

---Oculta el tooltip del juego al salir de la fila.
local function hideItemTooltip()
  GameTooltip:Hide()
end

---Pasa el clic al juego para que shift+clic enlace el objeto en el chat o lo busque en la subasta.
---@param row table
local function handleItemClick(row)
  local link = ns.Items.cachedLink(row.itemId)
  if link and HandleModifiedItemClick then
    HandleModifiedItemClick(link)
  end
end

---Crea una fila del panel: icono, nombre, nivel, cantidad en bolsas y fabricación.
---@param parent table Marco del panel.
---@param index number Posición de la fila.
---@return table row
local function createRow(parent, index)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(WIDTH - PADDING * 2, ROW_HEIGHT)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", PADDING, -HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.icon:SetPoint("LEFT")
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
  row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
  row.craft = row:CreateFontString(nil, "OVERLAY", "GameFontGreenSmall")
  row.craft:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.craft:SetJustifyH("RIGHT")
  row:EnableMouse(true)
  row:SetScript("OnEnter", showItemTooltip)
  row:SetScript("OnLeave", hideItemTooltip)
  row:SetScript("OnMouseUp", handleItemClick)
  return row
end

---Crea el marco del panel la primera vez que se abre, con la plantilla estándar del juego.
---@return table
local function ensureFrame()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetFrameStrata("DIALOG")
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.title:SetPoint("TOP", frame, "TOP", 0, -5)
  frame.title:SetText(ns.L.PANEL_TITLE)
  frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  frame.empty:SetPoint("TOP", frame, "TOP", 0, -HEADER_HEIGHT - 8)
  frame.empty:SetText(ns.L.PANEL_EMPTY)
  table.insert(UISpecialFrames, FRAME_NAME)
  return frame
end

---Pinta las filas del panel y ajusta su altura.
---@param rows ElixiraPanelRow[]
local function render(rows)
  local panel = ensureFrame()
  for index, data in ipairs(rows) do
    local row = rowFrames[index] or createRow(panel, index)
    rowFrames[index] = row
    row.itemId = data.itemId
    row.icon:SetTexture(ns.Items.icon(data.itemId) or QUESTION_ICON)
    row.name:SetText(data.name)
    row.detail:SetText(data.level .. "  ·  " .. data.owned)
    row.craft:SetText(data.craft)
    row:Show()
  end
  for index = #rows + 1, #rowFrames do
    rowFrames[index]:Hide()
  end
  panel.empty:SetShown(#rows == 0)
  panel:SetSize(WIDTH, HEADER_HEIGHT + math.max(#rows, 1) * ROW_HEIGHT + PADDING)
end

---Abre el panel con las filas actuales, o lo cierra si ya está abierto (RF5). No se abre en combate.
---@param rows fun(): ElixiraPanelRow[] Calcula las filas solo si el panel se va a mostrar.
function Panel.toggle(rows)
  if frame and frame:IsShown() then
    frame:Hide()
    return
  end
  if InCombatLockdown() then
    print(ns.L.COMBAT_BLOCKED)
    return
  end
  render(rows())
  frame:Show()
end

---Vuelve a pintar el panel si está abierto, por ejemplo tras cambiar las bolsas.
---@param rows fun(): ElixiraPanelRow[]
function Panel.refresh(rows)
  if frame and frame:IsShown() then
    render(rows())
  end
end

ns.Panel = Panel
