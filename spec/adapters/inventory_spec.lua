local loader = require("spec.support.loader")

describe("Inventory", function()
  it("cuenta los objetos de todas las bolsas por id", function()
    local bags = {
      [0] = { { itemID = 118, stackCount = 3 }, false, { itemID = 2454, stackCount = 1 } },
      [1] = { { itemID = 118, stackCount = 2 } },
      [4] = {},
    }
    local api = {
      NUM_BAG_SLOTS = 4,
      C_Container = {
        GetContainerNumSlots = function(bag)
          return bags[bag] and #bags[bag] or 0
        end,
        GetContainerItemInfo = function(bag, slot)
          return bags[bag][slot] or nil
        end,
      },
    }
    local counts = loader.loadFiles({ "Adapters/Inventory.lua" }, api).Inventory.counts()
    assert.are.same({ [118] = 5, [2454] = 1 }, counts)
  end)
end)
