local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Adapters/Items.lua", "UI/AuctionPrompt.lua" }
local ITEMS = { { id = 118 }, { id = 929 } }
local NAMES = {
  item = function(id)
    return "#" .. id
  end,
}

---Carga la ventana del aviso con una API simulada.
---@return table ns
---@return table api
local function loadPrompt()
  local api = require("spec.support.wow_api").new({
    UIParent = {},
    C_Item = { GetItemIconByID = function() return 1 end },
  })
  return loader.load(FILES, loader.sandbox(api)), api
end

---Busca los marcos con un rol, por ejemplo "skip" o "check".
---@param api table
---@param role string
---@return table[]
local function byRole(api, role)
  local found = {}
  for _, frame in ipairs(api.__frames) do
    if frame.role == role then
      found[#found + 1] = frame
    end
  end
  return found
end

describe("AuctionPrompt", function()
  it("AR5: el aviso lista los consumibles y Omitir lo cierra", function()
    local ns, api = loadPrompt()
    local skipped = false
    ns.AuctionPrompt.showReminder(ITEMS, NAMES, function()
      skipped = true
    end)
    assert.are.equal("reminder", ns.AuctionPrompt.mode())
    local shown = {}
    for _, row in ipairs(byRole(api, "row")) do
      if row.itemId then
        shown[#shown + 1] = row.itemId
      end
    end
    assert.are.same({ 118, 929 }, shown)
    assert.are.equal(0, #byRole(api, "check"))
    byRole(api, "skip")[1].scripts.OnClick()
    assert.is_true(skipped)
    assert.is_nil(ns.AuctionPrompt.mode())
  end)

  it("AR6: pospone solo los consumibles marcados", function()
    local ns, api = loadPrompt()
    local snoozed
    ns.AuctionPrompt.showFollowUp(ITEMS, NAMES, function(ids)
      snoozed = ids
    end)
    assert.are.equal("followUp", ns.AuctionPrompt.mode())
    local checks = byRole(api, "check")
    assert.are.equal(2, #checks)
    checks[1].scripts.OnClick(checks[1])
    byRole(api, "snooze")[1].scripts.OnClick()
    assert.are.same({ 929 }, snoozed)
    assert.is_nil(ns.AuctionPrompt.mode())
  end)

  it("AR6: Cerrar no pospone nada y el aviso siguiente vuelve a marcar todo", function()
    local ns, api = loadPrompt()
    local snoozed
    ns.AuctionPrompt.showFollowUp(ITEMS, NAMES, function(ids)
      snoozed = ids
    end)
    local checks = byRole(api, "check")
    checks[1].scripts.OnClick(checks[1])
    byRole(api, "close")[1].scripts.OnClick()
    assert.is_nil(snoozed)
    ns.AuctionPrompt.showFollowUp(ITEMS, NAMES, function(ids)
      snoozed = ids
    end)
    byRole(api, "snooze")[1].scripts.OnClick()
    assert.are.same({ 118, 929 }, snoozed)
  end)
end)
