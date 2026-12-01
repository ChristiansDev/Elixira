local _, ns = ...

local SetsSection = {}

local CONTENT_WIDTH = 820 - 168
local PADDING = 12
local GAP = 6
local COLUMN_WIDTH = (CONTENT_WIDTH - PADDING * 3) / 2
local ROW_HEIGHT = 34
local ROW_GAP = 4
local ICON_SIZE = 26
local ACTION_SIZE = 22
local NAME_BOX_WIDTH = 160
local CHIPS_TOP = PADDING + 34
local COLUMNS_TOP = CHIPS_TOP + 72
local FOOTER_HEIGHT = 40
local SET_ERRORS = { full = "SETS_ERR_full_set" }
local CATEGORY_ORDER = { flask = 1, elixir = 2, potion = 3 }

local Theme = ns.Theme
local COLORS = Theme.COLORS

---@class ElixiraSetsBindings
---@field sets fun(): ElixiraSet[] Lista guardada de sets del personaje.
---@field byId table<number, ElixiraConsumable> Catálogo por id.
---@field counts fun(): table<number, number> Cantidad de cada objeto en las bolsas.

---@type ElixiraSetsBindings|nil
local bindings
local selectedIndex
local content
local chipPool, queuePool, bagPool = {}, {}, {}

---Escribe un aviso de Elixira en el chat.
---@param key string Clave de ns.L.
---@param ... any Valores del formato.
local function say(key, ...)
  print(ns.L[key]:format(...))
end

---Lista de sets guardada, o vacía si la sección no está conectada.
---@return ElixiraSet[]
local function allSets()
  return bindings and bindings.sets() or {}
end

---Set elegido en la sección, o nil si no hay ninguno.
---@return ElixiraSet|nil
local function currentSet()
  return selectedIndex and allSets()[selectedIndex] or nil
end

---Conecta la sección con los sets guardados, el catálogo y las bolsas.
---@param setsBindings ElixiraSetsBindings
function SetsSection.configure(setsBindings)
  bindings = setsBindings
  selectedIndex = #allSets() > 0 and 1 or nil
end

---Posición del set elegido en la lista, o nil.
---@return number|nil
function SetsSection.selected()
  return selectedIndex
end

---Repinta la sección si ya está construida.
local function repaint()
  if content then
    SetsSection.render()
  end
end

---Crea un set con el nombre dado y lo elige (CA17.12).
---@param name any Texto escrito por el jugador.
---@return boolean ok
function SetsSection.create(name)
  local sets = allSets()
  local clean = ns.Sets.validName(name)
  if not clean then
    say("SETS_ERR_invalidName")
    return false
  end
  for _, set in ipairs(sets) do
    if set.name == clean then
      say("SETS_ERR_duplicateName")
      return false
    end
  end
  if #sets >= ns.Sets.MAX_SETS then
    say("SETS_ERR_tooMany")
    return false
  end
  sets[#sets + 1] = { name = clean, items = {} }
  selectedIndex = #sets
  repaint()
  return true
end

---Elige el set de la posición dada.
---@param index number
function SetsSection.select(index)
  selectedIndex = index
  repaint()
end

---Borra el set elegido y su macro; en combate no hace nada (CA17.15).
function SetsSection.delete()
  local set = currentSet()
  if not set then
    return
  end
  local status = ns.Macros.remove(set)
  if status ~= "ok" then
    say("SETS_ERR_" .. status)
    return
  end
  table.remove(allSets(), selectedIndex)
  local remaining = #allSets()
  selectedIndex = remaining > 0 and math.min(selectedIndex, remaining) or nil
  repaint()
end

---Añade un bebible al set elegido y reescribe su macro si ya existe (CA17.14, CA17.17).
---@param itemId number
function SetsSection.addItem(itemId)
  local set, consumable = currentSet(), bindings and bindings.byId[itemId]
  if not (set and consumable) then
    return
  end
  local ok, reason = ns.Sets.add(set, consumable, bindings.byId)
  if not ok then
    say(SET_ERRORS[reason] or ("SETS_ERR_" .. reason))
    return
  end
  ns.Macros.refresh(set)
  repaint()
end

---Quita un objeto del set elegido y reescribe su macro si ya existe (CA17.17).
---@param itemId number
function SetsSection.removeItem(itemId)
  local set = currentSet()
  if not set then
    return
  end
  ns.Sets.remove(set, itemId)
  ns.Macros.refresh(set)
  repaint()
end

---Pone la macro del set elegido en el cursor para soltarla en la barra (CA17.15).
function SetsSection.place()
  local set = currentSet()
  if not set then
    return
  end
  local status = ns.Macros.pickup(set)
  if status == "ok" then
    say("SETS_PLACED", ns.Sets.macroName(set))
  else
    say("SETS_ERR_" .. status)
  end
end

---Bebibles del catálogo que hay en las bolsas y no están en el set elegido (CA17.14).
---Van en el orden de la cola: frascos, elixires y pociones, y por id dentro de cada categoría.
---@return number[]
function SetsSection.candidates()
  local set = currentSet()
  if not set then
    return {}
  end
  local inSet = {}
  for _, itemId in ipairs(set.items) do
    inSet[itemId] = true
  end
  local result = {}
  for itemId, count in pairs(bindings.counts()) do
    local consumable = bindings.byId[itemId]
    if count > 0 and consumable and ns.Sets.isDrinkable(consumable) and not inSet[itemId] then
      result[#result + 1] = itemId
    end
  end
  table.sort(result, function(left, right)
    local leftRank = CATEGORY_ORDER[bindings.byId[left].category]
    local rightRank = CATEGORY_ORDER[bindings.byId[right].category]
    if leftRank ~= rightRank then
      return leftRank < rightRank
    end
    return left < right
  end)
  return result
end

---Muestra el tooltip del juego del objeto de una fila.
---@param row table
local function showTooltip(row)
  if row.itemId then
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(row.itemId)
    GameTooltip:Show()
  end
end

---Oculta el tooltip del juego.
local function hideTooltip()
  GameTooltip:Hide()
end

---Crea una fila de objeto con icono, nombre, cantidad y un botón de acción a la derecha.
---@param parent table
---@param symbol string Texto del botón: "+" o "x".
---@param onAction fun(itemId: number)
---@return table row
local function createItemRow(parent, symbol, onAction)
  local row = CreateFrame("Frame", nil, parent)
  row:SetSize(COLUMN_WIDTH, ROW_HEIGHT)
  Theme.fill(row, COLORS.card)
  Theme.border(row, COLORS.divider)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
  row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -2)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
  row.name:SetWidth(COLUMN_WIDTH - ICON_SIZE - ACTION_SIZE - 28)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.action = Theme.button(row, "plain", "set:" .. symbol, symbol, function()
    onAction(row.itemId)
  end)
  row.action:SetSize(ACTION_SIZE, ACTION_SIZE)
  row.action:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row:EnableMouse(true)
  row:SetScript("OnEnter", showTooltip)
  row:SetScript("OnLeave", hideTooltip)
  return row
end

---Pinta una columna de objetos con su reserva de filas.
---@param column table
---@param pool table[]
---@param items number[]
---@param numbered boolean true para numerar las filas como una cola.
---@param symbol string
---@param onAction fun(itemId: number)
local function paintColumn(column, pool, items, numbered, symbol, onAction)
  local counts = bindings.counts()
  for index, itemId in ipairs(items) do
    local row = pool[index] or createItemRow(column, symbol, onAction)
    pool[index] = row
    row.itemId = itemId
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", column, "TOPLEFT", 0, -(24 + (index - 1) * (ROW_HEIGHT + ROW_GAP)))
    row.icon:SetTexture(ns.Items.icon(itemId))
    local owned = counts[itemId] or 0
    row.count:SetText(owned > 0 and owned or "0")
    local prefix = numbered and (index .. ". ") or ""
    row.name:SetText(prefix .. (ns.Items.cachedName(itemId) or ("item:" .. itemId)))
    ns.Items.load(itemId, function(info)
      if row.itemId == itemId then
        row.name:SetText(prefix .. info.name)
      end
    end)
    row:Show()
  end
  for index = #items + 1, #pool do
    pool[index].itemId = nil
    pool[index]:Hide()
  end
  column.empty:SetShown(#items == 0)
end

---Pinta un botón por set, con el elegido marcado.
local function paintChips()
  local chips = {}
  for index, set in ipairs(allSets()) do
    local chip = chipPool[index]
    if not chip then
      chip = Theme.button(content, "chip", "setChip", "", function(button)
        SetsSection.select(button.index)
      end)
      chipPool[index] = chip
    end
    chip.index = index
    chip:SetText(set.name)
    chip:SetSize(chip.label:GetStringWidth() + 20, 22)
    Theme.select(chip, index == selectedIndex)
    chip:Show()
    chips[#chips + 1] = chip
  end
  for index = #chips + 1, #chipPool do
    chipPool[index]:Hide()
  end
  Theme.flow(chips, content, PADDING, CHIPS_TOP, CONTENT_WIDTH - PADDING * 2, GAP)
end

---Pinta la sección: botones de sets, cola del set elegido y bebibles de las bolsas (CA17.12 a CA17.14).
function SetsSection.render()
  if not (content and bindings) then
    return
  end
  paintChips()
  local set = currentSet()
  content.empty:SetShown(set == nil)
  for _, control in ipairs({ content.place, content.delete, content.queue, content.bags }) do
    control:SetShown(set ~= nil)
  end
  if set then
    paintColumn(content.queue, queuePool, set.items, true, "x", SetsSection.removeItem)
    paintColumn(content.bags, bagPool, SetsSection.candidates(), false, "+", SetsSection.addItem)
  end
end

---Crea una columna con su título y el texto de lista vacía.
---@param parent table
---@param left number
---@param title string
---@param emptyText string
---@return table column
local function createColumn(parent, left, title, emptyText)
  local column = CreateFrame("Frame", nil, parent)
  column:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -COLUMNS_TOP)
  column:SetPoint("BOTTOM", parent, "BOTTOM", 0, FOOTER_HEIGHT)
  column:SetWidth(COLUMN_WIDTH)
  column.title = column:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  column.title:SetPoint("TOPLEFT", column, "TOPLEFT", 2, 0)
  column.title:SetTextColor(unpack(COLORS.gold))
  column.title:SetText(title)
  column.empty = column:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  column.empty:SetPoint("TOPLEFT", column, "TOPLEFT", 2, -28)
  column.empty:SetText(emptyText)
  return column
end

---Crea el campo de nombre y el botón Nuevo set.
---@param parent table
local function createNewSetControls(parent)
  local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  box.role = "setName"
  box:SetSize(NAME_BOX_WIDTH, 22)
  box:SetPoint("TOPLEFT", parent, "TOPLEFT", PADDING + 6, -PADDING - 4)
  box:SetAutoFocus(false)
  box:SetMaxLetters(ns.Sets.MAX_NAME_BYTES)
  box.placeholder = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  box.placeholder:SetPoint("LEFT", box, "LEFT", 2, 0)
  box.placeholder:SetText(ns.L.SETS_NAME)
  local function submit()
    if SetsSection.create(box:GetText()) then
      box:SetText("")
    end
    box:ClearFocus()
  end
  box:SetScript("OnTextChanged", function(self)
    box.placeholder:SetShown((self:GetText() or "") == "")
  end)
  box:SetScript("OnEnterPressed", submit)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  local create = Theme.button(parent, "chip", "setNew", ns.L.SETS_NEW, submit)
  create:SetPoint("LEFT", box, "RIGHT", GAP, 0)
  parent.nameBox = box
end

---Construye la sección Sets del panel (CA17.11).
---@param parent table
function SetsSection.build(parent)
  content = parent
  createNewSetControls(parent)
  parent.place = Theme.button(parent, "segment", "setPlace", ns.L.SETS_PLACE, SetsSection.place)
  parent.place:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PADDING, -PADDING - 3)
  Theme.select(parent.place, true)
  parent.delete = Theme.button(parent, "plain", "setDelete", ns.L.SETS_DELETE, SetsSection.delete)
  parent.delete:SetPoint("RIGHT", parent.place, "LEFT", -GAP, 0)
  parent.empty = parent:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  parent.empty:SetPoint("TOP", parent, "TOP", 0, -COLUMNS_TOP - 24)
  parent.empty:SetText(ns.L.SETS_EMPTY)
  parent.queue = createColumn(parent, PADDING, ns.L.SETS_QUEUE, ns.L.SETS_QUEUE_EMPTY)
  parent.bags = createColumn(parent, PADDING * 2 + COLUMN_WIDTH, ns.L.SETS_BAGS, ns.L.SETS_BAGS_EMPTY)
  local hint = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", PADDING, 10)
  hint:SetWidth(CONTENT_WIDTH - PADDING * 2)
  hint:SetJustifyH("LEFT")
  hint:SetTextColor(unpack(COLORS.muted))
  hint:SetText(ns.L.SETS_HINT)
  SetsSection.render()
end

ns.SetsSection = SetsSection
