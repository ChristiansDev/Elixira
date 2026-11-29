local loader = require("spec.support.loader")

describe("Vendors", function()
  local Vendors, recipeItems

  before_each(function()
    Vendors = loader.loadFiles({ "Domain/Vendors.lua" }).Vendors
    recipeItems = { [3396] = true, [6211] = true }
  end)

  ---Crea un avistamiento de vendedor con valores por defecto.
  ---@param overrides table|nil
  ---@return table
  local function sighting(overrides)
    local value = { npcId = 100, name = "Merchant", faction = "Horde", mapId = 1411, x = 50.5, y = 40.1,
      items = { 3396, 2678 } }
    for key, field in pairs(overrides or {}) do
      value[key] = field
    end
    return value
  end

  describe("recipeItems", function()
    it("reúne los objetos de receta de todas las fabricaciones del catálogo", function()
      local catalog = {
        { id = 1, crafts = { { profession = "alchemy", skill = 1, recipe = 10, reagents = {} } } },
        { id = 2, crafts = { { profession = "alchemy", skill = 1, reagents = {} },
          { profession = "cooking", skill = 1, recipe = 20, reagents = {} } } },
        { id = 3 },
      }
      assert.are.same({ [10] = true, [20] = true }, Vendors.recipeItems(catalog))
    end)
  end)

  describe("record", function()
    it("RV1/RV2: guarda el vendedor con solo las recetas del catálogo que vende", function()
      local store = {}
      assert.is_true(Vendors.record(store, sighting(), recipeItems))
      assert.are.same({
        [100] = { name = "Merchant", faction = "Horde", mapId = 1411, x = 50.5, y = 40.1, recipes = { [3396] = true } },
      }, store)
    end)

    it("RV2: no guarda un vendedor que no vende recetas del catálogo", function()
      local store = {}
      assert.is_false(Vendors.record(store, sighting({ items = { 2678 } }), recipeItems))
      assert.are.same({}, store)
    end)

    it("RV4: una segunda visita suma recetas sin olvidar las agotadas y actualiza la posición", function()
      local store = {}
      Vendors.record(store, sighting(), recipeItems)
      assert.is_true(Vendors.record(store, sighting({ x = 51, y = 41, items = { 6211 } }), recipeItems))
      assert.are.same({ [3396] = true, [6211] = true }, store[100].recipes)
      assert.are.same({ 51, 41 }, { store[100].x, store[100].y })
    end)

    it("RV4: una visita sin cambios no avisa de cambios", function()
      local store = {}
      Vendors.record(store, sighting(), recipeItems)
      assert.is_false(Vendors.record(store, sighting(), recipeItems))
    end)
  end)

  describe("sellersOf", function()
    it("RV6: lista los vendedores de una receta ordenados por nombre, sin los de la facción contraria", function()
      local store = {}
      Vendors.record(store, sighting({ npcId = 1, name = "Zed" }), recipeItems)
      Vendors.record(store, sighting({ npcId = 2, name = "Ann", faction = "Neutral" }), recipeItems)
      Vendors.record(store, sighting({ npcId = 3, name = "Bob", faction = "Alliance" }), recipeItems)
      Vendors.record(store, sighting({ npcId = 4, name = "Cid", items = { 6211 } }), recipeItems)
      local names = {}
      for index, seller in ipairs(Vendors.sellersOf(store, 3396, "Horde")) do
        names[index] = seller.name
      end
      assert.are.same({ "Ann", "Zed" }, names)
    end)

    it("RV6: sin facción conocida muestra todos", function()
      local store = {}
      Vendors.record(store, sighting({ faction = "Alliance" }), recipeItems)
      assert.are.equal(1, #Vendors.sellersOf(store, 3396, nil))
    end)

    it("devuelve los datos de ubicación del vendedor", function()
      local store = {}
      Vendors.record(store, sighting(), recipeItems)
      assert.are.same({ { npcId = 100, name = "Merchant", faction = "Horde", mapId = 1411, x = 50.5, y = 40.1 } },
        Vendors.sellersOf(store, 3396, "Horde"))
    end)
  end)

  describe("sanitize", function()
    it("RV5: crea un almacén vacío si no hay datos guardados", function()
      assert.are.same({ version = 1, vendors = {} }, Vendors.sanitize(nil))
    end)

    it("RV5: descarta vendedores y campos con tipos o rangos incorrectos", function()
      local long = string.rep("a", 200)
      local clean = Vendors.sanitize({
        vendors = {
          [100] = { name = "Ok", faction = "Horde", mapId = 1411, x = 50, y = 40, recipes = { [3396] = true, x = 1 } },
          [101] = { name = "NoRecipes", faction = "Horde", recipes = {} },
          [102] = { name = 5, faction = "Horde", recipes = { [3396] = true } },
          [103] = { name = long, faction = "Pirates", mapId = -1, x = 500, y = "1", recipes = { [3396] = true } },
          [-1] = { name = "Bad", faction = "Horde", recipes = { [3396] = true } },
          bad = "x",
        },
      })
      assert.are.same({
        [100] = { name = "Ok", faction = "Horde", mapId = 1411, x = 50, y = 40, recipes = { [3396] = true } },
        [103] = { name = string.rep("a", 64), faction = "Neutral", recipes = { [3396] = true } },
      }, clean.vendors)
    end)
  end)

  describe("merge", function()
    it("RV8: junta los vendedores publicados con los aprendidos; lo aprendido manda en la ubicación", function()
      local seed = {
        [1] = { name = "Ann", faction = "Horde", mapId = 1, x = 1, y = 1, recipes = { [10] = true } },
        [2] = { name = "Bob", faction = "Horde", recipes = { [20] = true } },
      }
      local learned = { [1] = { name = "Ann", faction = "Horde", mapId = 2, x = 5, y = 6, recipes = { [11] = true } } }
      local merged = Vendors.merge(seed, learned)
      local expected = { name = "Ann", faction = "Horde", mapId = 2, x = 5, y = 6,
        recipes = { [10] = true, [11] = true } }
      assert.are.same(expected, merged[1])
      assert.are.same(seed[2], merged[2])
      assert.are.same({ [10] = true }, seed[1].recipes)
    end)
  end)

  describe("encode", function()
    it("RV9: escribe una línea ordenada por PNJ, sin separadores en los nombres", function()
      local store = {
        [20] = { name = "Zed; |cffBad,", faction = "Alliance", recipes = { [7] = true } },
        [3] = { name = "Ann", faction = "Neutral", mapId = 1411, x = 50.6, y = 40,
          recipes = { [9] = true, [8] = true } },
      }
      assert.are.equal("ELXV1:3,N,1411,50.6,40,8+9,Ann;20,A,,,,7,Zed cffBad", Vendors.encode(store))
    end)

    it("RV9: sin vendedores devuelve nil", function()
      assert.is_nil(Vendors.encode({}))
    end)
  end)
end)
