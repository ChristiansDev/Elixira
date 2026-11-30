local loader = require("spec.support.loader")

describe("Options", function()
  it("AR7: activar el aviso de subasta borra los consumibles pospuestos y desactivarlo los conserva", function()
    local api = require("spec.support.wow_api").new()
    local ns = loader.load({ "Locales/enUS.lua", "UI/Options.lua" }, loader.sandbox(api))
    local db = { minimap = {}, auction = { enabled = true, snoozed = { [929] = 5 } } }
    ns.Options.install({
      db = function() return db end,
      onMinimapChanged = function() end,
    })
    local checks = {}
    for _, frame in ipairs(api.__frames) do
      if frame.scripts.OnClick then
        checks[#checks + 1] = frame
      end
    end
    local auctionCheck = checks[4]
    auctionCheck.GetChecked = function() return false end
    auctionCheck.scripts.OnClick(auctionCheck)
    assert.is_false(db.auction.enabled)
    assert.are.same({ [929] = 5 }, db.auction.snoozed)
    auctionCheck.GetChecked = function() return true end
    auctionCheck.scripts.OnClick(auctionCheck)
    assert.is_true(db.auction.enabled)
    assert.are.same({}, db.auction.snoozed)
  end)
end)
