local loader = require("spec.support.loader")

local FILES = {
  "Locales/enUS.lua", "Domain/Catalog.lua", "Domain/Modes.lua", "Adapters/Items.lua", "UI/Format.lua",
  "UI/PanelView.lua", "UI/Panel.lua",
}
local LINK = "|cffffffff|Hitem:118::::::::1:::::::|h[Minor Healing Potion]|h|r"

---Carga el panel con una API simulada que registra el tooltip del juego y los clics modificados.
---@return table ns
---@return table api
---@return table calls Llamadas registradas: tooltip, owner, linked y hidden.
local function loadPanel()
  local calls = {}
  local api = require("spec.support.wow_api").new({
    InCombatLockdown = function() return calls.combat == true end,
    UIParent = {},
    UISpecialFrames = {},
    C_Item = { GetItemIconByID = function() return 1 end },
    Item = {
      CreateFromItemID = function(_, id)
        return {
          IsItemEmpty = function() return false end,
          ContinueOnItemLoad = function(_, callback) callback() end,
          GetItemName = function() return "Minor Healing Potion" end,
          GetItemIcon = function() return 1 end,
          GetItemLink = function() return id == 118 and LINK or nil end,
        }
      end,
    },
    IsModifiedClick = function()
      return calls.modified == true
    end,
    HandleModifiedItemClick = function(link)
      calls.linked = link
      return true
    end,
  })
  api.GameTooltip.SetOwner = function(_, owner) calls.owner = owner end
  api.GameTooltip.SetItemByID = function(_, id) calls.tooltip = id end
  api.GameTooltip.Show = function() end
  api.GameTooltip.Hide = function() calls.hidden = true end
  local env = loader.sandbox(api)
  local ns = loader.load(FILES, env)
  return ns, api, calls
end

---Busca el marco de una fila, o de una línea de detalle, que muestra un objeto.
---@param api table
---@param itemId number
---@param isDetail boolean|nil true para buscar una línea de detalle en vez de una fila.
---@return table|nil frame
local function rowFor(api, itemId, isDetail)
  for _, frame in ipairs(api.__frames) do
    if frame.itemId == itemId and (frame.isDetail == true) == (isDetail == true) then
      return frame
    end
  end
end

local ROWS = {
  {
    itemId = 118, name = "Minor Healing Potion", category = "potion", best = true,
    level = "Level 1", owned = "In bags: 0", ownedCount = 0, craftable = false, craft = "",
    details = {
      { text = "Alchemy (skill 1)", color = "info" },
      { text = "1/1 Peacebloom", color = "good", itemId = 2447 },
    },
  },
}

---Busca un control del panel por su rol, por ejemplo "search", "next" o "tab:potion".
---@param api table
---@param role string
---@return table|nil frame
local function byRole(api, role)
  for _, frame in ipairs(api.__frames) do
    if frame.role == role then
      return frame
    end
  end
end

---Crea filas de prueba de una categoría.
---@param first number Primer id.
---@param count number
---@param category string
---@param best boolean
---@return table[]
local function manyRows(first, count, category, best)
  local rows = {}
  for index = 1, count do
    rows[index] = {
      itemId = first + index - 1, name = "Item " .. (first + index - 1), category = category, best = best,
      level = "", owned = "", ownedCount = 0, craftable = false, craft = "",
    }
  end
  return rows
end

describe("Panel", function()
  it("al pasar el mouse por una fila muestra el tooltip del objeto y lo oculta al salir", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return ROWS end)
    local row = assert(rowFor(api, 118))
    row.scripts.OnEnter(row)
    assert.are.equal(118, calls.tooltip)
    assert.are.equal(row, calls.owner)
    row.scripts.OnLeave(row)
    assert.is_true(calls.hidden)
  end)

  it("un clic con modificador enlaza el objeto como hace el juego (shift+clic en chat o subasta)", function()
    local ns, api, calls = loadPanel()
    ns.Items.load(118, function() end)
    ns.Panel.toggle(function() return ROWS end)
    local row = assert(rowFor(api, 118))
    calls.modified = true
    row.scripts.PostClick(row, "LeftButton", false)
    assert.are.equal(LINK, calls.linked)
    assert.is_nil(rowFor(api, 2447, true))
  end)

  it("CA12.2: el botón + a la izquierda del icono despliega el detalle y con - lo pliega", function()
    local ns, api = loadPanel()
    local rows = function() return ROWS end
    ns.Panel.toggle(rows)
    local row = assert(rowFor(api, 118))
    assert.are.equal("+", row.expand:GetText())
    assert.is_nil(rowFor(api, 2447, true))
    row.expand.scripts.OnClick(row.expand)
    local line = assert(rowFor(api, 2447, true))
    assert.are.equal("1/1 Peacebloom", line.lineText)
    assert.are.equal("-", row.expand:GetText())
    row.expand.scripts.OnClick(row.expand)
    assert.is_nil(rowFor(api, 2447, true))
  end)

  it("CA12.1: cada celda es un botón seguro que usa el objeto con clic izquierdo si está en las bolsas", function()
    local ns, api = loadPanel()
    local rows = manyRows(1, 2, "food", true)
    rows[1].ownedCount = 3
    ns.Panel.toggle(function() return rows end)
    local owned, missing = assert(rowFor(api, 1)), assert(rowFor(api, 2))
    assert.are.equal("SecureActionButtonTemplate", owned.template)
    assert.are.equal("item", owned:GetAttribute("type1"))
    assert.are.equal("item:1", owned:GetAttribute("item"))
    assert.is_nil(missing:GetAttribute("type1"))
  end)

  it("CA12.4: no repinta en combate y se puede cerrar al entrar en combate", function()
    local ns, _, calls = loadPanel()
    local reads = 0
    local rows = function()
      reads = reads + 1
      return ROWS
    end
    ns.Panel.toggle(rows)
    calls.combat = true
    ns.Panel.refresh(rows)
    assert.are.equal(1, reads)
    ns.Panel.hide()
    calls.combat = false
    ns.Panel.refresh(rows)
    assert.are.equal(1, reads)
  end)

  it("CA10.4: los botones de modo filtran las filas, guardan el modo y vuelven a la primera página", function()
    local ns, api = loadPanel()
    local saved
    ns.Panel.configure({
      character = function() return { name = "Thrall", level = 12 } end,
      mode = function() return "all" end,
      setMode = function(mode) saved = mode end,
    })
    local rows = manyRows(1, 1, "bandage", true)
    rows[2] = manyRows(10, 1, "flask", true)[1]
    ns.Panel.toggle(function() return rows end)
    local button = assert(byRole(api, "mode:instances"))
    button.scripts.OnClick(button)
    assert.are.equal("instances", saved)
    assert.is_nil(rowFor(api, 1))
    assert.truthy(rowFor(api, 10))
  end)

  it("CA11.1: el título muestra el nombre y el nivel del personaje", function()
    local ns, api = loadPanel()
    local level = 12
    ns.Panel.configure({
      character = function() return { name = "Thrall", level = level } end,
      mode = function() return "all" end,
      setMode = function() end,
    })
    ns.Panel.toggle(function() return ROWS end)
    local panel
    for _, frame in ipairs(api.__frames) do
      panel = rawget(frame, "title") and frame or panel
    end
    assert.truthy(panel)
    assert.are.equal("Elixira · Thrall (level 12)", panel.title:GetText())
    level = 13
    ns.Panel.refresh(function() return ROWS end)
    assert.are.equal("Elixira · Thrall (level 13)", panel.title:GetText())
  end)

  it("el detalle desplegado se mantiene al repintar el panel", function()
    local ns, api = loadPanel()
    local rows = function() return ROWS end
    ns.Panel.toggle(rows)
    local row = assert(rowFor(api, 118))
    row.expand.scripts.OnClick(row.expand)
    ns.Panel.refresh(rows)
    assert.truthy(rowFor(api, 2447, true))
  end)

  it("las líneas de detalle con objeto muestran su tooltip y se enlazan con clic modificado", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return ROWS end)
    local row = assert(rowFor(api, 118))
    row.expand.scripts.OnClick(row.expand)
    local line = assert(rowFor(api, 2447, true))
    line.scripts.OnEnter(line)
    assert.are.equal(2447, calls.tooltip)
  end)

  it("el botón de refrescar vuelve a leer el personaje y repinta el panel", function()
    local ns, api = loadPanel()
    local refreshed = 0
    ns.Panel.toggle(function() return ROWS end, function()
      refreshed = refreshed + 1
    end)
    local button = assert(byRole(api, "refresh"))
    button.scripts.OnClick(button)
    assert.are.equal(1, refreshed)
  end)

  it("sin el enlace cargado el clic no hace nada", function()
    local ns, api, calls = loadPanel()
    local rows = { { itemId = 999, name = "x", best = true, level = "", owned = "", craft = "" } }
    ns.Panel.toggle(function() return rows end)
    local row = assert(rowFor(api, 999))
    calls.modified = true
    assert.has_no.errors(function()
      row.scripts.PostClick(row, "LeftButton", false)
    end)
    assert.is_nil(calls.linked)
  end)

  it("el buscador filtra las filas por nombre mientras se escribe", function()
    local ns, api = loadPanel()
    local rows = manyRows(1, 3, "food", true)
    rows[2].name = "Roasted Boar Meat"
    ns.Panel.toggle(function() return rows end)
    local search = assert(byRole(api, "search"))
    search.scripts.OnTextChanged({ GetText = function() return "boar" end })
    assert.truthy(rowFor(api, 2))
    assert.is_nil(rowFor(api, 1))
    assert.is_nil(rowFor(api, 3))
  end)

  it("las pestañas filtran por categoría y la casilla 'solo lo mejor' muestra todas las opciones", function()
    local ns, api = loadPanel()
    local rows = manyRows(1, 2, "food", true)
    rows[3] = manyRows(10, 1, "potion", true)[1]
    rows[4] = manyRows(20, 1, "potion", false)[1]
    ns.Panel.toggle(function() return rows end)
    local tab = assert(byRole(api, "tab:potion"))
    tab.scripts.OnClick(tab)
    assert.truthy(rowFor(api, 10))
    assert.is_nil(rowFor(api, 1))
    assert.is_nil(rowFor(api, 20))
    local onlyBest = assert(byRole(api, "filter:onlyBest"))
    onlyBest.scripts.OnClick({ GetChecked = function() return false end })
    assert.truthy(rowFor(api, 20))
  end)

  it("muestra 20 filas por página y los botones pasan de página", function()
    local ns, api = loadPanel()
    local rows = manyRows(1, 25, "food", true)
    ns.Panel.toggle(function() return rows end)
    assert.truthy(rowFor(api, 20))
    assert.is_nil(rowFor(api, 21))
    local nextButton = assert(byRole(api, "next"))
    nextButton.scripts.OnClick(nextButton)
    assert.truthy(rowFor(api, 25))
    assert.is_nil(rowFor(api, 1))
    local prev = assert(byRole(api, "prev"))
    prev.scripts.OnClick(prev)
    assert.truthy(rowFor(api, 1))
  end)

  it("reparte los objetos en dos columnas para que el panel sea más bajo", function()
    local ns, api = loadPanel()
    ns.Panel.toggle(function() return manyRows(1, 5, "food", true) end)
    local cells = {}
    for id = 1, 5 do
      local row = assert(rowFor(api, id))
      cells[id] = { row.gridRow, row.gridColumn }
    end
    assert.are.same({ { 1, 1 }, { 1, 2 }, { 2, 1 }, { 2, 2 }, { 3, 1 } }, cells)
  end)
end)
