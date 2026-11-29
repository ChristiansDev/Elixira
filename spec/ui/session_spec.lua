local loader = require("spec.support.loader")
local catalog = require("spec.fixtures.catalog")
local weights = require("spec.fixtures.weights")

local FILES = {
  "Locales/enUS.lua", "Domain/Profile.lua", "Domain/Catalog.lua", "Domain/Recommender.lua", "Domain/Crafting.lua",
  "Domain/Vendors.lua", "UI/Format.lua", "UI/Session.lua",
}

describe("Session", function()
  local ns, profileCalls, level, recipes, inventory, vendors

  before_each(function()
    ns = loader.loadFiles(FILES, { GetLocale = function() return "enUS" end })
    profileCalls, level, recipes, inventory, vendors = 0, 20, {}, {}, {}
  end)

  ---Crea una sesión de mago con un catálogo que incluye un elixir fabricable.
  ---@return table
  local function newSession()
    local items = { unpack(catalog) }
    items[#items + 1] = {
      id = 1030, category = "elixir", group = "intellect", minLevel = 20, effects = { intellect = 9 },
      crafts = { { profession = "alchemy", skill = 100, recipe = 9000, reagents = { { id = 765, count = 2 } } } },
    }
    return ns.Session.new({
      catalog = items,
      weights = weights,
      profile = function()
        profileCalls = profileCalls + 1
        return ns.Profile.new({ class = "MAGE", level = level, faction = "Horde", professions = { alchemy = 120 } })
      end,
      inventory = function()
        return inventory
      end,
      recipes = function()
        return recipes
      end,
      vendors = function()
        return vendors
      end,
      names = {
        item = function(id)
          return "#" .. id
        end,
        profession = function(key)
          return key
        end,
        zone = function()
          return "Durotar"
        end,
      },
    })
  end

  it("RNF1: calcula el perfil una vez y reutiliza las líneas hasta invalidar", function()
    local session = newSession()
    local first = session.linesFor(1030)
    assert.are.equal(first, session.linesFor(1030))
    session.linesFor(2001)
    assert.are.equal(1, profileCalls)
    session.invalidate()
    assert.are_not.equal(first, session.linesFor(1030))
    assert.are.equal(2, profileCalls)
  end)

  it("un objeto que no es consumible no tiene líneas", function()
    assert.are.same({}, newSession().linesFor(999999))
  end)

  it("RF9: la línea de fabricación solo acompaña a la recomendación", function()
    recipes = { alchemy = { [1030] = true } }
    inventory = { [765] = 1 }
    local session = newSession()
    local texts = {}
    for index, line in ipairs(session.linesFor(1030)) do
      texts[index] = line.text
    end
    assert.are.same({ "Elixira: recommended for you", "You can craft it", "Missing: 1x #765" }, texts)
  end)

  it("RF6: compara el nivel anterior con el nuevo", function()
    level = 24
    local lines = newSession().upgradeLines(24)
    assert.are.same({}, lines)
    level = 20
    local expected = { "Elixira: new recommendations at level 20:", "  #1030", "  #3010" }
    assert.are.same(expected, newSession().upgradeLines(20))
  end)

  it("las filas del panel usan las recetas y el inventario actuales", function()
    recipes = { alchemy = { [1030] = true } }
    inventory = { [1030] = 2, [765] = 2 }
    local row
    for _, candidate in ipairs(newSession().panelRows()) do
      if candidate.itemId == 1030 then
        row = candidate
      end
    end
    assert.are.same({ itemId = 1030, name = "#1030", level = "Level 20", owned = "In bags: 2",
      craft = "You can craft it" }, {
      itemId = row.itemId, name = row.name, level = row.level, owned = row.owned, craft = row.craft,
    })
    assert.are.equal("alchemy (skill 100)", row.details[1].text)
  end)

  ---Devuelve los textos del detalle de la fila del elixir fabricable.
  ---@return string[]
  local function elixirDetails()
    for _, row in ipairs(newSession().panelRows()) do
      if row.itemId == 1030 then
        local texts = {}
        for index, line in ipairs(row.details) do
          texts[index] = line.text
        end
        return texts
      end
    end
  end

  it("RV6: el detalle lista los vendedores de la receta solo si el jugador no la conoce", function()
    vendors = {
      [1] = { name = "Ann", faction = "Neutral", mapId = 1411, recipes = { [9000] = true } },
      [2] = { name = "Bob", faction = "Alliance", mapId = 1411, recipes = { [9000] = true } },
    }
    assert.are.equal("Sold by Ann in Durotar", elixirDetails()[3])
    assert.are.equal(4, #elixirDetails())
    recipes = { alchemy = { [1030] = true } }
    assert.are_not.equal("Sold by Ann in Durotar", elixirDetails()[3])
  end)
end)
