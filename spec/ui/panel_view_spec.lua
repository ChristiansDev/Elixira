local loader = require("spec.support.loader")

---Crea una fila mínima del panel.
---@param id number
---@param name string
---@param category string
---@param options table|nil best, ownedCount y craftable.
---@return table
local function row(id, name, category, options)
  options = options or {}
  return {
    itemId = id,
    name = name,
    category = category,
    best = options.best == true,
    ownedCount = options.ownedCount or 0,
    craftable = options.craftable == true,
    group = options.group,
  }
end

---Devuelve los ids de las filas visibles de una vista.
---@param view table
---@return number[]
local function ids(view)
  local result = {}
  for index, entry in ipairs(view.rows) do
    result[index] = entry.itemId
  end
  return result
end

describe("PanelView", function()
  local PanelView
  local ROWS = {
    row(1, "Minor Healing Potion", "potion", { best = true, ownedCount = 3 }),
    row(2, "Lesser Healing Potion", "potion"),
    row(3, "Elixir of Minor Agility", "elixir", { best = true, craftable = true }),
    row(4, "Linen Bandage", "bandage", { best = true }),
  }

  before_each(function()
    PanelView = loader.loadFiles({ "Domain/Catalog.lua", "Domain/Modes.lua", "UI/PanelView.lua" }).PanelView
  end)

  it("por defecto muestra todas las categorías pero solo lo mejor de cada slot", function()
    local view = PanelView.view(ROWS, PanelView.defaultState())
    assert.are.same({ 1, 3, 4 }, ids(view))
    assert.are.equal(1, view.page)
    assert.are.equal(1, view.pages)
  end)

  it("la pestaña filtra por categoría y sin 'solo lo mejor' muestra todas las opciones", function()
    local state = PanelView.defaultState()
    state.category, state.onlyBest = "potion", false
    assert.are.same({ 1, 2 }, ids(PanelView.view(ROWS, state)))
  end)

  it("el buscador ignora mayúsculas y busca texto literal en el nombre", function()
    local state = PanelView.defaultState()
    state.onlyBest, state.query = false, "HEALING"
    assert.are.same({ 1, 2 }, ids(PanelView.view(ROWS, state)))
    state.query = "minor ("
    assert.are.same({}, ids(PanelView.view(ROWS, state)))
  end)

  it("filtra por lo que hay en bolsas y por lo que el jugador puede fabricar", function()
    local state = PanelView.defaultState()
    state.inBags = true
    assert.are.same({ 1 }, ids(PanelView.view(ROWS, state)))
    state.inBags, state.craftable = false, true
    assert.are.same({ 3 }, ids(PanelView.view(ROWS, state)))
  end)

  it("pagina de a 20 y corrige una página fuera de rango", function()
    local many = {}
    for id = 1, 45 do
      many[id] = row(id, "Item " .. id, "food")
    end
    local state = PanelView.defaultState()
    state.onlyBest, state.page = false, 3
    local view = PanelView.view(many, state)
    assert.are.same({ 41, 42, 43, 44, 45 }, ids(view))
    assert.are.equal(3, view.pages)
    state.page = 9
    assert.are.equal(3, PanelView.view(many, state).page)
    state.page = 0
    assert.are.equal(1, PanelView.view(many, state).page)
  end)

  it("CA10.4: el modo de juego filtra las filas; por defecto es 'all'", function()
    local state = PanelView.defaultState()
    assert.are.equal("all", state.mode)
    state.mode = "instances"
    assert.are.same({ 1, 3 }, ids(PanelView.view(ROWS, state)))
  end)

  it("sin resultados hay una página vacía", function()
    local state = PanelView.defaultState()
    state.query = "nada"
    local view = PanelView.view(ROWS, state)
    assert.are.same({}, view.rows)
    assert.are.equal(1, view.pages)
  end)
end)
