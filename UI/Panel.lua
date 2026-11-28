local addonName, ns = ...

local Panel = {}

local PADDING = 12
local WIDTH = 640
local COLUMNS = 2
local COLUMN_GAP = 16
local COLUMN_WIDTH = (WIDTH - PADDING * 2 - COLUMN_GAP * (COLUMNS - 1)) / COLUMNS
local ROW_HEIGHT = 30
local HEADER_HEIGHT = 86
local ICON_SIZE = 24
local QUESTION_ICON = 134400
local CRAFT_COLOR = "|cff20ff20%s|r"
local BEST_MARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "

local FRAME_NAME = addonName .. "Panel"

local DETAIL_HEIGHT = 16
local DETAIL_INDENT = ICON_SIZE + 8
local FOOTER_HEIGHT = 48
local BUTTON_HEIGHT = 22
local REFRESH_WIDTH = 96
local SEARCH_WIDTH = 200
local FILTER_SPACING = 160
local PAGE_BUTTON_WIDTH = 32
local TAB_WIDTH = 72
local FILTERS = {
  { key = "onlyBest", label = "FILTER_BEST" },
  { key = "craftable", label = "FILTER_CRAFTABLE" },
  { key = "inBags", label = "FILTER_BAGS" },
}

local frame
local rowFrames = {}
local detailFrames = {}
local expanded = {}
local allRows = {}
local onRefresh
local state = ns.PanelView.defaultState()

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
  render()
end

---Cambia el estado de la vista, vuelve a la primera página y repinta.
---@param key string Campo del estado.
---@param value any
local function setState(key, value)
  state[key] = value
  state.page = 1
  render()
end

---Crea una celda del panel: icono, nombre y debajo nivel, bolsas y fabricación, recortados al ancho de la columna.
---@param parent table Marco del panel.
---@return table row
local function createRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(COLUMN_WIDTH, ROW_HEIGHT)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.icon:SetPoint("LEFT")
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
  row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, -1)
  for _, text in ipairs({ row.name, row.detail }) do
    text:SetWidth(COLUMN_WIDTH - DETAIL_INDENT)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
  end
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
  line:SetSize(COLUMN_WIDTH - DETAIL_INDENT, DETAIL_HEIGHT)
  line.isDetail = true
  line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  line.text:SetPoint("LEFT")
  line.text:SetWidth(COLUMN_WIDTH - DETAIL_INDENT)
  line.text:SetJustifyH("LEFT")
  line.text:SetWordWrap(false)
  line:EnableMouse(true)
  line:SetScript("OnEnter", showItemTooltip)
  line:SetScript("OnLeave", hideItemTooltip)
  line:SetScript("OnMouseUp", handleModifiedClick)
  return line
end

---Crea un botón estándar del juego con su rol, texto y acción.
---@param parent table
---@param role string Nombre con el que se reconoce el botón.
---@param text string
---@param width number
---@param onClick fun()
---@return table button
local function createButton(parent, role, text, width, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button.role = role
  button:SetSize(width, BUTTON_HEIGHT)
  button:SetText(text)
  button:SetScript("OnClick", onClick)
  return button
end

---Crea el buscador: filtra por nombre mientras se escribe.
---@param panel table
local function createSearch(panel)
  local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -34)
  label:SetText(ns.L.PANEL_SEARCH)
  local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  box.role = "search"
  box:SetSize(SEARCH_WIDTH, BUTTON_HEIGHT - 2)
  box:SetPoint("LEFT", label, "RIGHT", 10, 0)
  box:SetAutoFocus(false)
  box:SetScript("OnTextChanged", function(self)
    setState("query", self:GetText() or "")
  end)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  box:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  panel.search = box
end

---Crea las casillas de filtro: solo lo mejor, lo que sé fabricar y lo que tengo en bolsas.
---@param panel table
local function createFilters(panel)
  panel.filters = {}
  for index, filter in ipairs(FILTERS) do
    local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    check.role = "filter:" .. filter.key
    check:SetSize(BUTTON_HEIGHT + 2, BUTTON_HEIGHT + 2)
    check:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING + (index - 1) * FILTER_SPACING, -56)
    check:SetScript("OnClick", function(self)
      setState(filter.key, self:GetChecked() == true)
    end)
    local label = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    label:SetText(ns.L[filter.label])
    panel.filters[filter.key] = check
  end
end

---Crea las pestañas de categoría debajo del panel, como las de la ventana de personaje.
---@param panel table
local function createTabs(panel)
  panel.tabs = {}
  for index, category in ipairs(ns.PanelView.CATEGORIES) do
    local tab = createButton(panel, "tab:" .. category, ns.L["TAB_" .. category], TAB_WIDTH, function()
      setState("category", category)
    end)
    tab:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 4 + (index - 1) * TAB_WIDTH, 2)
    panel.tabs[category] = tab
  end
end

---Crea los botones de página y el texto de página actual.
---@param panel table
local function createPager(panel)
  panel.prev = createButton(panel, "prev", "<", PAGE_BUTTON_WIDTH, function()
    state.page = state.page - 1
    render()
  end)
  panel.prev:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PADDING, PADDING + 16)
  panel.next = createButton(panel, "next", ">", PAGE_BUTTON_WIDTH, function()
    state.page = state.page + 1
    render()
  end)
  panel.next:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -PADDING, PADDING + 16)
  panel.pageText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.pageText:SetPoint("BOTTOM", panel, "BOTTOM", 0, PADDING + 21)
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
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetFrameStrata("DIALOG")
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.title:SetPoint("TOP", frame, "TOP", 0, -5)
  frame.title:SetText(ns.L.PANEL_TITLE)
  frame.refresh = createButton(frame, "refresh", ns.L.PANEL_REFRESH, REFRESH_WIDTH, function()
    if onRefresh then
      onRefresh()
    end
  end)
  frame.refresh:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PADDING, -30)
  createSearch(frame)
  createFilters(frame)
  createTabs(frame)
  createPager(frame)
  frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  frame.empty:SetPoint("TOP", frame, "TOP", 0, -HEADER_HEIGHT - 8)
  frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  frame.hint:SetPoint("BOTTOM", frame, "BOTTOM", 0, PADDING)
  frame.hint:SetText(ns.L.PANEL_HINT)
  table.insert(UISpecialFrames, FRAME_NAME)
  return frame
end

---Devuelve la distancia desde el borde izquierdo del panel hasta una columna de la rejilla.
---@param gridColumn number Columna, desde 1.
---@return number
local function columnLeft(gridColumn)
  return PADDING + (gridColumn - 1) * (COLUMN_WIDTH + COLUMN_GAP)
end

---Pinta una celda en la fila y columna dadas de la rejilla; el mejor de cada slot lleva una marca.
---@param panel table
---@param index number Posición en la reserva de celdas.
---@param data ElixiraPanelRow
---@param gridRow number Fila de la rejilla, desde 1.
---@param gridColumn number Columna de la rejilla, desde 1.
---@param offset number Distancia desde el borde superior del panel.
local function paintRow(panel, index, data, gridRow, gridColumn, offset)
  local row = rowFrames[index] or createRow(panel)
  rowFrames[index] = row
  row.itemId = data.itemId
  row.gridRow, row.gridColumn = gridRow, gridColumn
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", panel, "TOPLEFT", columnLeft(gridColumn), -offset)
  row.icon:SetTexture(ns.Items.icon(data.itemId) or QUESTION_ICON)
  row.name:SetText((data.best and BEST_MARK or "") .. data.name)
  local detail = data.level .. "  ·  " .. data.owned
  if data.craft and data.craft ~= "" then
    detail = detail .. "  ·  " .. CRAFT_COLOR:format(data.craft)
  end
  row.detail:SetText(detail)
  row:Show()
end

---Pinta una línea de detalle con su color debajo de su celda.
---@param panel table
---@param index number Posición en la reserva de líneas.
---@param data ElixiraDetailLine
---@param gridColumn number Columna de la celda que la despliega.
---@param offset number
local function paintDetailLine(panel, index, data, gridColumn, offset)
  local line = detailFrames[index] or createDetailLine(panel)
  detailFrames[index] = line
  line.itemId = data.itemId
  line.lineText = data.text
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", panel, "TOPLEFT", columnLeft(gridColumn) + DETAIL_INDENT, -offset)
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

---Refleja el estado en los controles: pestaña elegida, casillas y botones de página.
---@param panel table
---@param view ElixiraPanelPage
local function paintControls(panel, view)
  for category, tab in pairs(panel.tabs) do
    if category == state.category then
      tab:LockHighlight()
    else
      tab:UnlockHighlight()
    end
  end
  for key, check in pairs(panel.filters) do
    check:SetChecked(state[key])
  end
  panel.pageText:SetText(ns.L.PANEL_PAGE:format(view.page, view.pages))
  panel.prev:SetEnabled(view.page > 1)
  panel.next:SetEnabled(view.page < view.pages)
end

---Pinta la página visible en una rejilla de dos columnas según la pestaña, el buscador y los filtros.
---El detalle desplegado de una celda va debajo de ella; la fila de la rejilla crece lo que pida la más larga.
function render()
  local panel = ensureFrame()
  local view = ns.PanelView.view(allRows, state)
  state.page = view.page
  local offset, lines = HEADER_HEIGHT, 0
  for first = 1, #view.rows, COLUMNS do
    local gridRow = (first - 1) / COLUMNS + 1
    local tallest = 0
    for gridColumn = 1, COLUMNS do
      local index = first + gridColumn - 1
      local data = view.rows[index]
      if data then
        paintRow(panel, index, data, gridRow, gridColumn, offset)
        local below = offset + ROW_HEIGHT
        local details = expanded[data.itemId] and data.details or {}
        for position, detail in ipairs(details) do
          lines = lines + 1
          paintDetailLine(panel, lines, detail, gridColumn, below + (position - 1) * DETAIL_HEIGHT)
        end
        if #details > 0 then
          tallest = math.max(tallest, #details * DETAIL_HEIGHT + DETAIL_HEIGHT / 2)
        end
      end
    end
    offset = offset + ROW_HEIGHT + tallest
  end
  hideUnused(rowFrames, #view.rows)
  hideUnused(detailFrames, lines)
  panel.empty:SetText(#allRows == 0 and ns.L.PANEL_EMPTY or ns.L.PANEL_NO_MATCH)
  panel.empty:SetShown(#view.rows == 0)
  if #view.rows == 0 then
    offset = offset + ROW_HEIGHT
  end
  paintControls(panel, view)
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
  onRefresh = refresh
  allRows = rows()
  render()
  frame:Show()
end

---Vuelve a pintar el panel si está abierto, por ejemplo tras cambiar las bolsas.
---@param rows fun(): ElixiraPanelRow[]
function Panel.refresh(rows)
  if frame and frame:IsShown() then
    allRows = rows()
    render()
  end
end

ns.Panel = Panel
