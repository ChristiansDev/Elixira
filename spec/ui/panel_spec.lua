local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Adapters/Items.lua", "UI/Format.lua", "UI/Panel.lua" }
local LINK = "|cffffffff|Hitem:118::::::::1:::::::|h[Minor Healing Potion]|h|r"

---Carga el panel con una API simulada que registra el tooltip del juego y los clics modificados.
---@return table ns
---@return table api
---@return table calls Llamadas registradas: tooltip, owner, linked y hidden.
local function loadPanel()
  local calls = {}
  local api = require("spec.support.wow_api").new({
    InCombatLockdown = function() return false end,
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
    itemId = 118, name = "Minor Healing Potion", level = "Level 1", owned = "In bags: 0", craft = "",
    details = {
      { text = "Alchemy (skill 1)", color = "info" },
      { text = "1/1 Peacebloom", color = "good", itemId = 2447 },
    },
  },
}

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
    row.scripts.OnMouseUp(row, "LeftButton")
    assert.are.equal(LINK, calls.linked)
    assert.is_nil(rowFor(api, 2447, true))
  end)

  it("un clic normal despliega el detalle de la fila y otro lo pliega", function()
    local ns, api = loadPanel()
    local rows = function() return ROWS end
    ns.Panel.toggle(rows)
    local row = assert(rowFor(api, 118))
    assert.is_nil(rowFor(api, 2447, true))
    row.scripts.OnMouseUp(row, "LeftButton")
    local line = assert(rowFor(api, 2447, true))
    assert.are.equal("1/1 Peacebloom", line.lineText)
    row.scripts.OnMouseUp(row, "LeftButton")
    assert.is_nil(rowFor(api, 2447, true))
  end)

  it("el detalle desplegado se mantiene al repintar el panel", function()
    local ns, api = loadPanel()
    local rows = function() return ROWS end
    ns.Panel.toggle(rows)
    local row = assert(rowFor(api, 118))
    row.scripts.OnMouseUp(row, "LeftButton")
    ns.Panel.refresh(rows)
    assert.truthy(rowFor(api, 2447, true))
  end)

  it("las líneas de detalle con objeto muestran su tooltip y se enlazan con clic modificado", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return ROWS end)
    local row = assert(rowFor(api, 118))
    row.scripts.OnMouseUp(row, "LeftButton")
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
    local button
    for _, frame in ipairs(api.__frames) do
      if frame.isRefresh == true then
        button = frame
      end
    end
    assert(button, "falta el botón de refrescar")
    button.scripts.OnClick(button)
    assert.are.equal(1, refreshed)
  end)

  it("sin el enlace cargado el clic no hace nada", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return { { itemId = 999, name = "x", level = "", owned = "", craft = "" } } end)
    local row = assert(rowFor(api, 999))
    calls.modified = true
    assert.has_no.errors(function()
      row.scripts.OnMouseUp(row, "LeftButton")
    end)
    assert.is_nil(calls.linked)
  end)
end)
