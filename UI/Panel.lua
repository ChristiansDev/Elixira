local addonName, ns = ...

local Panel = {}

local WIDTH, HEIGHT = 820, 560
local HEADER_HEIGHT = 44
local SIDEBAR_WIDTH = 168
local FOOTER_HEIGHT = 28
local PADDING = 12
local GAP = 6
local CONTENT_WIDTH = WIDTH - SIDEBAR_WIDTH
local SCROLLBAR_WIDTH = 26
local LIST_WIDTH = CONTENT_WIDTH - PADDING - SCROLLBAR_WIDTH
local ROW_HEIGHT = 40
local ROW_GAP = 4
local SECTION_HEIGHT = 26
local SECTION_GAP = 8
local ICON_SIZE = 30
local EXPAND_SIZE = 24
local DETAIL_HEIGHT = 16
local DETAIL_INDENT = 6 + ICON_SIZE + 10
local SEARCH_WIDTH = 170
local NAV_HEIGHT = 32
local QUESTION_ICON = 134400
local LOGO = "Interface\\AddOns\\Elixira\\Media\\icon"
local CRAFT_COLOR = "|cff7fe3a1%s|r"
local NAME_COLOR = { 1, 1, 1, 1 }
local BEST_MARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
local FRAME_NAME = addonName .. "Panel"

local FILTERS = {
  { key = "onlyBest", label = "FILTER_BEST" },
  { key = "craftable", label = "FILTER_CRAFTABLE" },
  { key = "inBags", label = "FILTER_BAGS" },
}

local frame
local expanded = {}
local collapsedFallback = {}
local allRows = {}
local resistRows = {}
local onRefresh
local bindings
local state = ns.PanelView.defaultState()
local current = "recommendations"

local render
local renderCurrent
local repaint
local Theme = ns.Theme
local COLORS = Theme.COLORS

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

---Tras el clic seguro de una fila, un clic modificado enlaza el objeto; solo al soltar, para no hacerlo dos veces.
---@param row table
---@param _ string Botón del ratón.
---@param down boolean true al pulsar, false al soltar.
local function onRowPostClick(row, _, down)
  if not down then
    handleModifiedClick(row)
  end
end

---Despliega o pliega el detalle de fabricación de la fila del botón +.
---@param expand table Botón + de una fila.
local function onExpandClick(expand)
  local itemId = expand.row.itemId
  expanded[itemId] = not expanded[itemId] or nil
  repaint()
end

---Cambia el estado de la vista y repinta.
---@param key string Campo del estado.
---@param value any
local function setState(key, value)
  state[key] = value
  render()
end

---Crea una fila: icono con la cantidad en bolsas, nombre, nivel y fabricación, y el botón + a la derecha (CA15.4).
---La fila es un botón seguro para usar el objeto con un clic (RF12); sus atributos solo cambian fuera de combate.
---@param parent table Contenido desplazable de la lista.
---@return table row
local function createRow(parent)
  local row = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
  row:SetSize(LIST_WIDTH, ROW_HEIGHT)
  row:RegisterForClicks("AnyUp", "AnyDown")
  Theme.fill(row, COLORS.card)
  Theme.border(row, COLORS.divider)
  Theme.fill(row, COLORS.hover, "HIGHLIGHT")
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
  row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -2)
  row.expand = Theme.button(row, "plain", "expand", "+", onExpandClick)
  row.expand.row = row
  row.expand:SetSize(EXPAND_SIZE, EXPAND_SIZE)
  row.expand:SetPoint("RIGHT", row, "RIGHT", -8, 0)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
  row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
  row.detail:SetTextColor(unpack(COLORS.muted))
  for _, text in ipairs({ row.name, row.detail }) do
    text:SetWidth(LIST_WIDTH - DETAIL_INDENT - EXPAND_SIZE - 16)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
  end
  row:SetScript("OnEnter", showItemTooltip)
  row:SetScript("OnLeave", hideItemTooltip)
  row:SetScript("PostClick", onRowPostClick)
  return row
end

---Crea una línea de detalle: un texto que, si nombra un objeto, muestra su tooltip y se enlaza.
---@param parent table Contenido desplazable de la lista.
---@return table line
local function createDetailLine(parent)
  local line = CreateFrame("Frame", nil, parent)
  line:SetSize(LIST_WIDTH - DETAIL_INDENT, DETAIL_HEIGHT)
  line.isDetail = true
  line.text = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  line.text:SetPoint("LEFT")
  line.text:SetWidth(LIST_WIDTH - DETAIL_INDENT)
  line.text:SetJustifyH("LEFT")
  line.text:SetWordWrap(false)
  line:EnableMouse(true)
  line:SetScript("OnEnter", showItemTooltip)
  line:SetScript("OnLeave", hideItemTooltip)
  line:SetScript("OnMouseUp", handleModifiedClick)
  return line
end

---Devuelve las categorías plegadas: las guardadas si hay enlace, o unas de la sesión si no.
---@return table<string, boolean>
local function collapsedCategories()
  return bindings and bindings.collapsed and bindings.collapsed() or collapsedFallback
end

---Pliega o despliega la categoría de un encabezado y repinta (CA15.6).
---@param header table
local function toggleSection(header)
  local collapsed = collapsedCategories()
  collapsed[header.category] = not collapsed[header.category] or nil
  repaint()
end

---Crea el encabezado de una categoría: su nombre en dorado, cuántos objetos tiene y una línea (CA15.3).
---Es un botón que pliega o despliega la categoría (CA15.6).
---@param parent table Contenido desplazable de la lista.
---@return table header
local function createSectionHeader(parent)
  local header = CreateFrame("Button", nil, parent)
  header:SetScript("OnClick", toggleSection)
  header:SetSize(LIST_WIDTH, SECTION_HEIGHT)
  header.label = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header.label:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 2, 6)
  header.label:SetTextColor(unpack(COLORS.gold))
  header.count = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  header.count:SetPoint("LEFT", header.label, "RIGHT", 8, 0)
  header.count:SetTextColor(unpack(COLORS.muted))
  Theme.line(header, COLORS.divider, "BOTTOM")
  return header
end

---Crea el buscador arriba a la derecha: filtra por nombre mientras se escribe.
---@param content table
local function createSearch(content)
  local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
  box.role = "search"
  box:SetSize(SEARCH_WIDTH, 22)
  box:SetPoint("TOPRIGHT", content, "TOPRIGHT", -PADDING - 4, -PADDING - 4)
  box:SetAutoFocus(false)
  box.placeholder = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  box.placeholder:SetPoint("LEFT", box, "LEFT", 2, 0)
  box.placeholder:SetText(ns.L.PANEL_SEARCH)
  box:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    box.placeholder:SetShown(text == "")
    setState("query", text)
  end)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  box:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  content.search = box
end

---Crea las chips de categoría y de filtro, en líneas que se parten si no caben (CA15.1).
---@param content table
---@return number bottom Distancia desde arriba hasta debajo de las chips.
local function createChips(content)
  local chips = {}
  content.tabs, content.filters = {}, {}
  for _, category in ipairs(ns.PanelView.CATEGORIES) do
    local chip = Theme.button(content, "chip", "tab:" .. category, ns.L["TAB_" .. category], function()
      setState("category", category)
    end)
    content.tabs[category] = chip
    chips[#chips + 1] = chip
  end
  for _, filter in ipairs(FILTERS) do
    local chip = Theme.button(content, "chip", "filter:" .. filter.key, ns.L[filter.label], function()
      setState(filter.key, not state[filter.key])
    end)
    content.filters[filter.key] = chip
    chips[#chips + 1] = chip
  end
  return Theme.flow(chips, content, PADDING, PADDING + 4, CONTENT_WIDTH - PADDING * 3 - SEARCH_WIDTH, GAP)
end

---Crea la lista desplazable con la rueda del ratón donde van las secciones y las filas (CA15.2).
---@param content table
---@param top number Distancia desde arriba del contenido.
local function createList(content, top)
  local scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", content, "TOPLEFT", PADDING, -top)
  scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -SCROLLBAR_WIDTH, FOOTER_HEIGHT + 4)
  local list = CreateFrame("Frame", nil, scroll)
  list:SetSize(LIST_WIDTH, 1)
  scroll:SetScrollChild(list)
  list.empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  list.empty:SetPoint("TOP", list, "TOP", 0, -24)
  list.rowPool, list.detailPool, list.headerPool = {}, {}, {}
  content.scroll, content.list = scroll, list
end

---Crea el pie con la ayuda de uso y el total de recomendaciones visibles (CA15.5).
---@param content table
local function createFooter(content)
  local footer = CreateFrame("Frame", nil, content)
  footer:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT")
  footer:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT")
  footer:SetHeight(FOOTER_HEIGHT)
  Theme.fill(footer, COLORS.header)
  Theme.line(footer, COLORS.divider, "TOP")
  footer.hint = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  footer.hint:SetPoint("LEFT", footer, "LEFT", PADDING, 0)
  footer.hint:SetTextColor(unpack(COLORS.muted))
  footer.hint:SetText(ns.L.PANEL_HINT)
  footer.total = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  footer.total:SetPoint("RIGHT", footer, "RIGHT", -PADDING, 0)
  footer.total:SetTextColor(unpack(COLORS.muted))
  content.footer = footer
end

---Construye la sección de recomendaciones: buscador, chips, lista y pie.
---@param content table
local function buildRecommendations(content)
  createSearch(content)
  createList(content, createChips(content) + 10)
  createFooter(content)
end

---Construye la sección de resistencias elementales: lista por elemento y pie (RF20).
---@param content table
local function buildResistances(content)
  createList(content, PADDING)
  createFooter(content)
end

---Construye la sección de ajustes con los mismos controles que el menú de opciones del juego (RF16).
---@param content table
local function buildSettings(content)
  ns.Options.build(content)
end

---Construye la sección de sets de bebibles (RF17).
---@param content table
local function buildSets(content)
  ns.SetsSection.build(content)
end

---Repinta la sección de sets con las bolsas actuales.
local function renderSets()
  ns.SetsSection.render()
end

Panel.SECTIONS = {
  { key = "recommendations", build = buildRecommendations },
  { key = "resistances", build = buildResistances, render = function() Panel.renderResistances() end },
  { key = "sets", build = buildSets, render = renderSets },
  { key = "settings", build = buildSettings },
}

---Prepara el clic izquierdo de una fila para usar el objeto si hay alguno en las bolsas (RF12).
---@param row table
---@param data ElixiraPanelRow
local function setUseAction(row, data)
  local owned = (data.ownedCount or 0) > 0
  row:SetAttribute("type1", owned and "item" or nil)
  row:SetAttribute("item", owned and ("item:" .. data.itemId) or nil)
end

---Pinta una fila a la altura dada de la lista; el mejor de cada slot lleva una marca.
---@param list table
---@param index number Posición en la reserva de filas.
---@param data ElixiraPanelRow
---@param offset number Distancia desde arriba de la lista.
local function paintRow(list, index, data, offset)
  local row = list.rowPool[index] or createRow(list)
  list.rowPool[index] = row
  row.itemId = data.itemId
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -offset)
  local owned = data.ownedCount or 0
  row.icon:SetTexture(ns.Items.icon(data.itemId) or QUESTION_ICON)
  row.icon:SetDesaturated(owned == 0)
  row.count:SetText(owned > 0 and owned or "")
  row.name:SetText((data.best and BEST_MARK or "") .. data.name)
  row.name:SetTextColor(unpack(data.usable == false and COLORS.muted or NAME_COLOR))
  local detail = data.level
  if data.effect and data.effect ~= "" then
    detail = detail .. "  ·  " .. data.effect
  end
  if data.craft and data.craft ~= "" then
    detail = detail .. "  ·  " .. (data.craftable and CRAFT_COLOR:format(data.craft) or data.craft)
  end
  row.detail:SetText(detail)
  row.expand:SetText(expanded[data.itemId] and "-" or "+")
  setUseAction(row, data)
  row:Show()
end

---Pinta una línea de detalle con su color debajo de su fila.
---@param list table
---@param index number Posición en la reserva de líneas.
---@param data ElixiraDetailLine
---@param offset number
local function paintDetailLine(list, index, data, offset)
  local line = list.detailPool[index] or createDetailLine(list)
  list.detailPool[index] = line
  line.itemId = data.itemId
  line.lineText = data.text
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", list, "TOPLEFT", DETAIL_INDENT, -offset)
  line.text:SetText(data.text)
  line.text:SetTextColor(unpack(ns.Format.COLORS[data.color] or ns.Format.COLORS.muted))
  line:Show()
end

---Pinta el encabezado de una categoría, con su etiqueta o la de su pestaña.
---@param list table
---@param index number Posición en la reserva de encabezados.
---@param section ElixiraPanelSection
---@param offset number
---@param collapsed boolean
local function paintHeader(list, index, section, offset, collapsed)
  local header = list.headerPool[index] or createSectionHeader(list)
  list.headerPool[index] = header
  header.role = "header:" .. section.category
  header.category = section.category
  header:ClearAllPoints()
  header:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -offset)
  header.label:SetText((collapsed and "+ " or "- ") .. (section.label or ns.L["TAB_" .. section.category]))
  header.count:SetText(#section.rows)
  header:Show()
end

---Oculta los marcos sobrantes de una reserva y les quita el objeto y el rol.
---@param pool table[]
---@param used number Marcos en uso.
local function hideUnused(pool, used)
  for index = used + 1, #pool do
    pool[index].itemId = nil
    pool[index].role = nil
    pool[index]:Hide()
  end
end

---Marca el botón elegido de un grupo de botones planos.
---@param buttons table<string, table>
---@param selected fun(key: string): boolean
local function highlight(buttons, selected)
  for key, button in pairs(buttons) do
    Theme.select(button, selected(key))
  end
end

---Refleja el estado en los controles: cabecera, chips y total.
---@param content table
---@param total number
local function paintControls(content, total)
  if bindings then
    frame.character:SetText(ns.Format.characterLabel(bindings.character()))
  end
  highlight(content.tabs, function(key) return key == state.category end)
  highlight(content.filters, function(key) return state[key] == true end)
  content.footer.total:SetText(ns.L.PANEL_TOTAL:format(total))
end

---Pinta las secciones de una lista con sus encabezados plegables y el detalle desplegado debajo de cada fila.
---@param list table
---@param sections ElixiraPanelSection[]
---@param emptyText string Lo que dice la lista si no hay secciones.
local function paintList(list, sections, emptyText)
  local collapsed = collapsedCategories()
  local offset, rows, lines = 0, 0, 0
  for index, section in ipairs(sections) do
    local folded = collapsed[section.category] == true
    paintHeader(list, index, section, offset, folded)
    offset = offset + SECTION_HEIGHT + GAP
    for _, data in ipairs(folded and {} or section.rows) do
      rows = rows + 1
      paintRow(list, rows, data, offset)
      offset = offset + ROW_HEIGHT
      local details = expanded[data.itemId] and data.details or {}
      for position, detail in ipairs(details) do
        lines = lines + 1
        paintDetailLine(list, lines, detail, offset + (position - 1) * DETAIL_HEIGHT + 4)
      end
      if #details > 0 then
        offset = offset + #details * DETAIL_HEIGHT + 8
      end
      offset = offset + ROW_GAP
    end
    offset = offset + SECTION_GAP
  end
  hideUnused(list.headerPool, #sections)
  hideUnused(list.rowPool, rows)
  hideUnused(list.detailPool, lines)
  list.empty:SetText(emptyText)
  list.empty:SetShown(#sections == 0)
  list:SetSize(LIST_WIDTH, math.max(offset, 1))
end

---Pinta las recomendaciones agrupadas por categoría, con el detalle desplegado debajo de su fila (RF15).
function render()
  local content = frame and frame.contents.recommendations
  if not content then
    return
  end
  local view = ns.PanelView.view(allRows, state)
  paintList(content.list, view.sections, #allRows == 0 and ns.L.PANEL_EMPTY or ns.L.PANEL_NO_MATCH)
  paintControls(content, view.total)
end

---Pinta las protecciones elementales agrupadas por elemento, en el orden en que llegan (RF20).
function Panel.renderResistances()
  local content = frame and frame.contents.resistances
  if not content then
    return
  end
  local view = ns.PanelView.view(resistRows, ns.PanelView.allState())
  for _, section in ipairs(view.sections) do
    section.label = ns.L["ELEMENT_" .. section.category]
  end
  paintList(content.list, view.sections, ns.L.RESIST_EMPTY)
  content.footer.total:SetText(ns.L.RESIST_TOTAL:format(view.total))
end

---Repinta la sección visible si tiene su propio repintado, como Sets.
function renderCurrent()
  for _, section in ipairs(Panel.SECTIONS) do
    if section.key == current and section.render then
      section.render()
    end
  end
end

---Repinta Recomendaciones y la sección visible, por ejemplo al plegar un encabezado.
function repaint()
  render()
  renderCurrent()
end

---Muestra una sección y oculta las demás; construye su contenido la primera vez (CA14.2, CA14.3).
---@param key string
local function showSection(key)
  current = key
  for _, section in ipairs(Panel.SECTIONS) do
    local content = frame.contents[section.key]
    if section.key == key and not content then
      content = CreateFrame("Frame", nil, frame)
      content:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR_WIDTH, -HEADER_HEIGHT)
      content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
      content.section = section.key
      content:Hide()
      frame.contents[section.key] = content
      section.build(content)
    end
    if content then
      content:SetShown(section.key == key)
    end
    Theme.select(frame.nav[section.key], section.key == key)
  end
  render()
  renderCurrent()
end

---Crea la cabecera: icono, nombre del addon, etiqueta del personaje, refrescar y cerrar (CA14.1).
---@param panel table
local function createHeader(panel)
  local header = CreateFrame("Frame", nil, panel)
  header:SetPoint("TOPLEFT", panel, "TOPLEFT")
  header:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
  header:SetHeight(HEADER_HEIGHT)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() panel:StartMoving() end)
  header:SetScript("OnDragStop", function() panel:StopMovingOrSizing() end)
  Theme.fill(header, COLORS.header)
  Theme.line(header, COLORS.border, "BOTTOM")
  local logo = header:CreateTexture(nil, "ARTWORK")
  logo:SetSize(24, 24)
  logo:SetPoint("LEFT", header, "LEFT", PADDING + 2, 0)
  logo:SetTexture(LOGO)
  panel.title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  panel.title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  panel.title:SetTextColor(unpack(COLORS.gold))
  panel.title:SetText(ns.L.PANEL_TITLE)
  panel.character = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.character:SetPoint("LEFT", panel.title, "RIGHT", 14, -1)
  panel.character:SetTextColor(unpack(COLORS.muted))
  local close = Theme.button(header, "plain", "close", "X", function()
    panel:Hide()
  end)
  close:SetSize(26, 26)
  close:SetPoint("RIGHT", header, "RIGHT", -PADDING + 2, 0)
  panel.refresh = Theme.button(header, "plain", "refresh", ns.L.PANEL_REFRESH, function()
    if onRefresh then
      onRefresh()
    end
  end)
  panel.refresh:SetHeight(26)
  panel.refresh:SetPoint("RIGHT", close, "LEFT", -GAP, 0)
end

---Crea la barra lateral con un botón por sección registrada (CA14.2).
---@param panel table
local function createSidebar(panel)
  local sidebar = CreateFrame("Frame", nil, panel)
  sidebar:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -HEADER_HEIGHT)
  sidebar:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT")
  sidebar:SetWidth(SIDEBAR_WIDTH)
  Theme.fill(sidebar, COLORS.sidebar)
  Theme.line(sidebar, COLORS.border, "RIGHT")
  panel.nav = {}
  for index, section in ipairs(Panel.SECTIONS) do
    local button = Theme.button(sidebar, "nav", "section:" .. section.key, ns.L["SECTION_" .. section.key], function()
      showSection(section.key)
    end)
    button:SetSize(SIDEBAR_WIDTH - 16, NAV_HEIGHT)
    button:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 8, -PADDING - (index - 1) * (NAV_HEIGHT + 2))
    panel.nav[section.key] = button
  end
end

---Crea el marco del panel la primera vez que se abre: plano, oscuro y con borde fino (CA14.4).
---@return table
local function ensureFrame()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", FRAME_NAME, UIParent)
  frame:Hide()
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetFrameStrata("DIALOG")
  Theme.fill(frame, COLORS.background)
  Theme.border(frame, COLORS.border)
  frame.contents = {}
  createHeader(frame)
  createSidebar(frame)
  table.insert(UISpecialFrames, FRAME_NAME)
  showSection(current)
  return frame
end

---@class ElixiraPanelBindings
---@field character fun(): ElixiraIdentity Nombre y nivel del personaje para la cabecera (RF11).
---@field collapsed fun(): table<string, boolean> Categorías plegadas guardadas; el panel las cambia (CA15.6).
---@field resistanceRows fun(): ElixiraPanelRow[]|nil Filas de la sección Resistencias (RF20).

---Conecta el panel con el personaje, las categorías plegadas guardadas y las filas de Resistencias.
---@param panelBindings ElixiraPanelBindings
function Panel.configure(panelBindings)
  bindings = panelBindings
end

---Lee las filas de la sección Resistencias, o ninguna si el panel no está conectado.
local function readResistRows()
  resistRows = bindings and bindings.resistanceRows and bindings.resistanceRows() or {}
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
  readResistRows()
  ensureFrame()
  render()
  frame:Show()
end

---Vuelve a pintar el panel si está abierto, por ejemplo tras cambiar las bolsas.
---En combate no hace nada: los atributos de las filas seguras no se pueden cambiar (RF12).
---@param rows fun(): ElixiraPanelRow[]
function Panel.refresh(rows)
  if frame and frame:IsShown() and not InCombatLockdown() then
    allRows = rows()
    readResistRows()
    render()
    renderCurrent()
  end
end

---Cierra el panel; se llama al entrar en combate, antes de que el cliente bloquee los marcos seguros (RF12).
function Panel.hide()
  if frame then
    frame:Hide()
  end
end

ns.Panel = Panel
