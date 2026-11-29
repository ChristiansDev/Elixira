local loader = require("spec.support.loader")

describe("Data/RecipeVendors.lua", function()
  it("RV8: los vendedores publicados ya están limpios y solo venden recetas del catálogo", function()
    local ns = loader.loadFiles({ "Data/Consumables.lua", "Data/RecipeVendors.lua", "Domain/Vendors.lua" })
    assert.are.same(ns.RecipeVendors, ns.Vendors.sanitize({ vendors = ns.RecipeVendors }).vendors)
    local recipes = ns.Vendors.recipeItems(ns.Consumables)
    for npcId, vendor in pairs(ns.RecipeVendors) do
      for itemId in pairs(vendor.recipes) do
        assert.is_true(recipes[itemId] == true, npcId .. " vende " .. itemId .. ", que no está en el catálogo")
      end
    end
  end)
end)
