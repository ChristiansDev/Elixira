local addonName, ns = ...

local Panel = {}

local WIDTH = 460
local ROW_HEIGHT = 36
local HEADER_HEIGHT = 58
local PADDING = 12
local ICON_SIZE = 28
local QUESTION_ICON = 134400

local FRAME_NAME = addonName .. "Panel"

local DETAIL_HEIGHT = 16
local DETAIL_INDENT = ICON_SIZE + 8
local FOOTER_HEIGHT = 22
local REFRESH_WIDTH = 96
local REFRESH_HEIGHT = 22

local frame
local rowFrames = {}
local detailFrames = {}
local expanded = {}
local currentRows
local onRefresh

local render

---Muestra el tooltip del juego del objeto de una fila o línea, con las líneas de Elixira incluidas.
---@param owner table Fila o línea de detalle con itemId.
local function showItemTooltip(owner)
  if not owner.itemId then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(owner.itemId)
  GameTooltip:Show()
end

---Oculta el tooltip del juego al salir de la fila.
local function hideItemTooltip()
  GameTooltip:Hide()
end

---Pasa un clic modificado al juego para que shift+clic enlace el objeto en el chat o lo busque en la subasta.
---@param owner table Fila o línea de detalle con itemId.
---@return boolean handled true si era un clic modificado.
local function handleModifiedClick(owner)
  if not (IsModifiedClick and IsModifiedClick()) then
    return false
  end
  local link = owner.itemId and ns.Items.cachedLink(owner.itemId)
  if link and HandleModifiedItemClick then
    HandleModifiedItemClick(link)
  end
  return true
end

---Un clic modificado enlaza el objeto; un clic normal despliega o pliega el detalle de la fila.
---@param row table
---@param button string
local function onRowClick(row, button)
  if handleModifiedClick(row) or button ~= "LeftButton" then
    return
  end
  expanded[row.itemId] = not expanded[row.itemId] or nil
  render(currentRows())
end

---Crea una fila del panel: icono, nombre, nivel, cantidad en bolsas y fabricación.
---@param parent table Marco del panel.
---@return table row
local function createRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(WIDTH - PADDING * 2, ROW_HEIGHT)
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
  row:SetScript("OnMouseUp", onRowClick)
  return row
end

---Crea una línea de detalle: un texto que, si nombra un objeto, muestra su tooltip y se enlaza.
---@param parent table Marco del panel.
---@return table line
local function createDetailLine(parent)
  local line = CreateFrame("Frame", nil, parent)
  line:SetSize(WIDTH - PADDING * 2 - DETAIL_INDENT, DETAIL_HEIGHT)
  line.isDetail = true
  line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  line.text:SetPoint("LEFT")
  line:EnableMouse(true)
  line:SetScript("OnEnter", showItemTooltip)
  line:SetScript("OnLeave", hideItemTooltip)
  line:SetScript("OnMouseUp", handleModifiedClick)
  return line
end

---Crea el marco del panel la primera vez que se abre, con la plantilla estándar del juego.
---@return table
local function ensureFrame()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BasicFrameTemplateWithInset")
  frame:Hide()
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
  frame.refresh = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.refresh.isRefresh = true
  frame.refresh:SetSize(REFRESH_WIDTH, REFRESH_HEIGHT)
  frame.refresh:SetPoint("TOPLEFT", frame, "TOPLEFT", PADDING - 4, -26)
  frame.refresh:SetText(ns.L.PANEL_REFRESH)
  frame.refresh:SetScript("OnClick", function()
    if onRefresh then
      onRefresh()
    end
  end)
  frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  frame.empty:SetPoint("TOP", frame, "TOP", 0, -HEADER_HEIGHT - 8)
  frame.empty:SetText(ns.L.PANEL_EMPTY)
  frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  frame.hint:SetPoint("BOTTOM", frame, "BOTTOM", 0, PADDING)
  frame.hint:SetText(ns.L.PANEL_HINT)
  table.insert(UISpecialFrames, FRAME_NAME)
  return frame
end

---Pinta una fila en la posición vertical dada.
---@param panel table
---@param index number
---@param data ElixiraPanelRow
---@param offset number Distancia desde el borde superior del panel.
local function paintRow(panel, index, data, offset)
  local row = rowFrames[index] or createRow(panel)
  rowFrames[index] = row
  row.itemId = data.itemId
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -offset)
  row.icon:SetTexture(ns.Items.icon(data.itemId) or QUESTION_ICON)
  row.name:SetText(data.name)
  row.detail:SetText(data.level .. "  ·  " .. data.owned)
  row.craft:SetText(data.craft)
  row:Show()
end

---Pinta una línea de detalle con su color en la posición vertical dada.
---@param panel table
---@param index number Posición en la reserva de líneas.
---@param data ElixiraDetailLine
---@param offset number
local function paintDetailLine(panel, index, data, offset)
  local line = detailFrames[index] or createDetailLine(panel)
  detailFrames[index] = line
  line.itemId = data.itemId
  line.lineText = data.text
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING + DETAIL_INDENT, -offset)
  line.text:SetText(data.text)
  line.text:SetTextColor(unpack(ns.Format.COLORS[data.color] or ns.Format.COLORS.muted))
  line:Show()
end

---Oculta los marcos sobrantes de una reserva y les quita el objeto.
---@param pool table[]
---@param used number Marcos en uso.
local function hideUnused(pool, used)
  for index = used + 1, #pool do
    pool[index].itemId = nil
    pool[index]:Hide()
  end
end

---Pinta las filas y el detalle de las desplegadas, y ajusta la altura del panel.
---@param rows ElixiraPanelRow[]
function render(rows)
  local panel = ensureFrame()
  local offset, lines = HEADER_HEIGHT, 0
  for index, data in ipairs(rows) do
    paintRow(panel, index, data, offset)
    offset = offset + ROW_HEIGHT
    if expanded[data.itemId] then
      for _, detail in ipairs(data.details or {}) do
        lines = lines + 1
        paintDetailLine(panel, lines, detail, offset)
        offset = offset + DETAIL_HEIGHT
      end
      offset = offset + DETAIL_HEIGHT / 2
    end
  end
  hideUnused(rowFrames, #rows)
  hideUnused(detailFrames, lines)
  panel.empty:SetShown(#rows == 0)
  if #rows == 0 then
    offset = offset + ROW_HEIGHT
  end
  panel:SetSize(WIDTH, offset + FOOTER_HEIGHT + PADDING)
end

---Abre el panel con las filas actuales, o lo cierra si ya está abierto (RF5). No se abre en combate.
---@param rows fun(): ElixiraPanelRow[] Calcula las filas solo si el panel se va a mostrar.
---@param refresh fun()|nil Lo llama el botón de refrescar para volver a leer el personaje y repintar.
function Panel.toggle(rows, refresh)
  if frame and frame:IsShown() then
    frame:Hide()
    return
  end
  if InCombatLockdown() then
    print(ns.L.COMBAT_BLOCKED)
    return
  end
  currentRows = rows
  onRefresh = refresh
  render(rows())
  frame:Show()
end

---Vuelve a pintar el panel si está abierto, por ejemplo tras cambiar las bolsas.
---@param rows fun(): ElixiraPanelRow[]
function Panel.refresh(rows)
  if frame and frame:IsShown() then
    currentRows = rows
    render(rows())
  end
end

ns.Panel = Panel
