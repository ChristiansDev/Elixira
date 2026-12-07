local loader = require("spec.support.loader")

local FILES = {
  "Locales/enUS.lua", "Domain/Catalog.lua", "Adapters/Items.lua", "UI/Format.lua",
  "UI/Theme.lua", "UI/PanelView.lua", "UI/Panel.lua",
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
  ns.Options = {
    build = function(parent)
      calls.settings = parent
      calls.builds = (calls.builds or 0) + 1
    end,
  }
  ns.SetsSection = {
    build = function(parent)
      calls.sets = parent
    end,
    render = function()
      calls.setsRenders = (calls.setsRenders or 0) + 1
    end,
  }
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

  it("CA10.4: Recomendaciones no tiene selector de modo y muestra todas las categorías", function()
    local ns, api = loadPanel()
    ns.Panel.configure({ character = function() return { name = "Thrall", level = 12 } end })
    local rows = manyRows(1, 1, "bandage", true)
    rows[2] = manyRows(10, 1, "flask", true)[1]
    ns.Panel.toggle(function() return rows end)
    for _, mode in ipairs({ "all", "leveling", "pvp", "instances" }) do
      assert.is_nil(byRole(api, "mode:" .. mode))
    end
    assert.truthy(rowFor(api, 1))
    assert.truthy(rowFor(api, 10))
  end)

  it("CA14.1: la cabecera muestra el nombre y el nivel del personaje y se actualiza", function()
    local ns, api = loadPanel()
    local level = 12
    ns.Panel.configure({
      character = function() return { name = "Thrall", level = level } end,
    })
    ns.Panel.toggle(function() return ROWS end)
    local panel
    for _, frame in ipairs(api.__frames) do
      panel = rawget(frame, "character") and frame or panel
    end
    assert.truthy(panel)
    assert.are.equal("Elixira", panel.title:GetText())
    assert.are.equal("Thrall · Level 12", panel.character:GetText())
    level = 13
    ns.Panel.refresh(function() return ROWS end)
    assert.are.equal("Thrall · Level 13", panel.character:GetText())
  end)

  it("CA14.2: la barra lateral cambia de sección y construye Ajustes una sola vez", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return ROWS end)
    local row = assert(rowFor(api, 118))
    local recommendations = row.parent.parent.parent
    local settings = assert(byRole(api, "section:settings"))
    settings.scripts.OnClick(settings)
    assert.truthy(calls.settings)
    assert.is_true(calls.settings:IsShown())
    assert.is_false(recommendations:IsShown())
    assert.is_true(settings.selected)
    local back = assert(byRole(api, "section:recommendations"))
    back.scripts.OnClick(back)
    settings.scripts.OnClick(settings)
    assert.are.equal(1, calls.builds)
  end)

  it("CA17.11, CA20.11: Resistencias y Sets van entre Recomendaciones y Ajustes y se repinta al mostrarla", function()
    local ns, api, calls = loadPanel()
    local keys = {}
    for index, section in ipairs(ns.Panel.SECTIONS) do
      keys[index] = section.key
    end
    assert.are.same({ "recommendations", "resistances", "sets", "settings" }, keys)
    ns.Panel.toggle(function() return ROWS end)
    local sets = assert(byRole(api, "section:sets"))
    sets.scripts.OnClick(sets)
    assert.is_true(calls.sets:IsShown())
    local renders = calls.setsRenders
    ns.Panel.refresh(function() return ROWS end)
    assert.are.equal(renders + 1, calls.setsRenders)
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

  it("CA15.1: las chips de categoría filtran y la chip 'solo lo mejor' muestra todas las opciones", function()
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
    assert.is_true(onlyBest.selected)
    onlyBest.scripts.OnClick(onlyBest)
    assert.is_false(onlyBest.selected)
    assert.truthy(rowFor(api, 20))
  end)

  it("CA15.2: sin páginas, todas las filas van en la lista desplazable", function()
    local ns, api = loadPanel()
    ns.Panel.toggle(function() return manyRows(1, 25, "food", true) end)
    local first, last = assert(rowFor(api, 1)), assert(rowFor(api, 25))
    assert.is_true(last.shown)
    assert.are.equal(first.parent, last.parent)
    assert.are.equal("ScrollFrame", first.parent.parent.kind)
    assert.is_true(first.parent.height > 25 * 40)
    assert.is_nil(byRole(api, "next"))
  end)

  it("CA15.3: agrupa las filas por categoría con un encabezado que dice cuántas hay", function()
    local ns, api = loadPanel()
    local rows = manyRows(1, 2, "food", true)
    rows[3] = manyRows(10, 1, "potion", true)[1]
    ns.Panel.toggle(function() return rows end)
    local potions, food = assert(byRole(api, "header:potion")), assert(byRole(api, "header:food"))
    assert.are.equal("- Potions", potions.label:GetText())
    assert.are.equal(1, potions.count:GetText())
    assert.are.equal(2, food.count:GetText())
  end)

  it("CA15.6: al pulsar el encabezado se pliega o despliega su categoría y se guarda", function()
    local ns, api = loadPanel()
    local collapsed = {}
    ns.Panel.configure({
      character = function() return { name = "Thrall", level = 12 } end,
      collapsed = function() return collapsed end,
    })
    local rows = manyRows(1, 2, "food", true)
    rows[3] = manyRows(10, 1, "potion", true)[1]
    ns.Panel.toggle(function() return rows end)
    local potions = assert(byRole(api, "header:potion"))
    assert.are.equal("- Potions", potions.label:GetText())
    potions.scripts.OnClick(potions)
    assert.are.same({ potion = true }, collapsed)
    assert.is_nil(rowFor(api, 10))
    assert.truthy(rowFor(api, 1))
    assert.are.equal("+ Potions", potions.label:GetText())
    assert.are.equal(1, potions.count:GetText())
    potions.scripts.OnClick(potions)
    assert.are.same({}, collapsed)
    assert.truthy(rowFor(api, 10))
  end)

  it("CA15.6: una categoría plegada sigue plegada al volver a abrir el panel", function()
    local ns, api = loadPanel()
    ns.Panel.configure({
      character = function() return { name = "Thrall", level = 12 } end,
      collapsed = function() return { food = true } end,
    })
    ns.Panel.toggle(function() return manyRows(1, 2, "food", true) end)
    assert.truthy(byRole(api, "header:food"))
    assert.is_nil(rowFor(api, 1))
  end)

  describe("Resistencias", function()
    local RESIST_ROWS = {
      { itemId = 13457, name = "Greater Fire Protection Potion", category = "fire", best = false, level = "Level 48",
        effect = "Absorbs 2600 damage", usable = false, owned = "", ownedCount = 0, craftable = false, craft = "" },
      { itemId = 6049, name = "Fire Protection Potion", category = "fire", best = true, level = "Level 28",
        effect = "Absorbs 1300 damage", usable = true, owned = "", ownedCount = 3, craftable = false, craft = "" },
      { itemId = 9088, name = "Gift of Arthas", category = "shadow", best = true, level = "Level 1",
        effect = "+10 resistance", owned = "", ownedCount = 0, craftable = false, craft = "" },
    }

    ---Colores del tema del panel.
    ---@return table
    local function themeColors()
      return loadPanel().Theme.COLORS
    end

    ---Abre el panel en la sección Resistencias con las filas dadas y las categorías plegadas.
    ---@param resistRows fun(): table[]
    ---@param collapsed table|nil
    ---@return table ns
    ---@return table api
    local function openResistances(resistRows, collapsed)
      local ns, api = loadPanel()
      ns.Panel.configure({
        character = function() return { name = "Thrall", level = 60 } end,
        collapsed = function() return collapsed or {} end,
        resistanceRows = resistRows,
      })
      ns.Panel.toggle(function() return ROWS end)
      local nav = assert(byRole(api, "section:resistances"))
      nav.scripts.OnClick(nav)
      return ns, api
    end

    it("CA20.12: agrupa por elemento en orden con encabezados que dicen cuántas hay", function()
      local _, api = openResistances(function() return RESIST_ROWS end)
      local fire, shadow = assert(byRole(api, "header:fire")), assert(byRole(api, "header:shadow"))
      assert.are.equal("- Fire", fire.label:GetText())
      assert.are.equal(2, fire.count:GetText())
      assert.are.equal("- Shadow", shadow.label:GetText())
      assert.are.equal(1, shadow.count:GetText())
      assert.is_true(select(5, rowFor(api, 6049):GetPoint()) < select(5, rowFor(api, 13457):GetPoint()))
      assert.is_true(select(5, rowFor(api, 9088):GetPoint()) < select(5, rowFor(api, 6049):GetPoint()))
    end)

    it("CA20.12: el encabezado de un elemento se pliega y se guarda con la clave del elemento", function()
      local collapsed = {}
      local _, api = openResistances(function() return RESIST_ROWS end, collapsed)
      local fire = assert(byRole(api, "header:fire"))
      fire.scripts.OnClick(fire)
      assert.are.same({ fire = true }, collapsed)
      assert.are.equal("+ Fire", fire.label:GetText())
      assert.is_nil(rowFor(api, 6049))
      assert.truthy(rowFor(api, 9088))
    end)

    it("CA20.13: la fila dice nivel y protección, marca el mejor usable y atenúa lo que aún no puede usar", function()
      local _, api = openResistances(function() return RESIST_ROWS end)
      local locked, best = assert(rowFor(api, 13457)), assert(rowFor(api, 6049))
      assert.are.equal("Level 48  ·  Absorbs 2600 damage", locked.detail:GetText())
      assert.truthy(best.name:GetText():find("ReadyCheck", 1, true))
      assert.is_nil(locked.name:GetText():find("ReadyCheck", 1, true))
      assert.are.same(themeColors().muted, { locked.name:GetTextColor() })
      assert.are.same({ 1, 1, 1, 1 }, { best.name:GetTextColor() })
      assert.are.equal("item", best:GetAttribute("type1"))
      assert.are.equal("item:6049", best:GetAttribute("item"))
    end)

    it("CA20.13: el botón + despliega la fabricación también en Resistencias", function()
      local rows = { {
        itemId = 6049, name = "Fire Protection Potion", category = "fire", best = true, level = "Level 28",
        effect = "Absorbs 1300 damage", owned = "", ownedCount = 0, craftable = false, craft = "",
        details = { { text = "1/1 Peacebloom", color = "good", itemId = 2447 } },
      } }
      local _, api = openResistances(function() return rows end)
      local row = assert(rowFor(api, 6049))
      row.expand.scripts.OnClick(row.expand)
      assert.truthy(rowFor(api, 2447, true))
    end)

    it("CA20.14: sin protecciones dice que no hay", function()
      local _, api = openResistances(function() return {} end)
      local empty
      for _, frame in ipairs(api.__frames) do
        local text = rawget(frame, "empty")
        if text and text:GetText() == "No elemental protection available." then
          empty = text
        end
      end
      assert.truthy(empty)
      assert.is_true(empty:IsShown())
    end)

    it("CA20.15: al refrescar vuelve a leer las filas de resistencias", function()
      local rows = { RESIST_ROWS[3] }
      local ns, api = openResistances(function() return rows end)
      assert.is_nil(rowFor(api, 6049))
      rows = RESIST_ROWS
      ns.Panel.refresh(function() return ROWS end)
      assert.truthy(rowFor(api, 6049))
    end)
  end)

  it("CA15.5: el pie muestra el total de recomendaciones visibles", function()
    local ns, api = loadPanel()
    ns.Panel.toggle(function() return manyRows(1, 3, "food", true) end)
    local total
    for _, frame in ipairs(api.__frames) do
      total = rawget(frame, "total") or total
    end
    assert.are.equal("3 recommendations", total:GetText())
  end)
end)
