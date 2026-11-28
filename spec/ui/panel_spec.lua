local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Adapters/Items.lua", "UI/Panel.lua" }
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

---Busca el marco de la fila que muestra un objeto.
---@param api table
---@param itemId number
---@return table|nil row
local function rowFor(api, itemId)
  for _, frame in ipairs(api.__frames) do
    if frame.itemId == itemId then
      return frame
    end
  end
end

local ROWS = {
  { itemId = 118, name = "Minor Healing Potion", level = "Level 1", owned = "In bags: 0", craft = "" },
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
    row.scripts.OnMouseUp(row, "LeftButton")
    assert.are.equal(LINK, calls.linked)
  end)

  it("sin el enlace cargado el clic no hace nada", function()
    local ns, api, calls = loadPanel()
    ns.Panel.toggle(function() return { { itemId = 999, name = "x", level = "", owned = "", craft = "" } } end)
    local row = assert(rowFor(api, 999))
    assert.has_no.errors(function()
      row.scripts.OnMouseUp(row, "LeftButton")
    end)
    assert.is_nil(calls.linked)
  end)
end)
