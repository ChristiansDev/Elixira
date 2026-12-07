local loader = require("spec.support.loader")
local catalog = require("spec.fixtures.catalog")
local weights = require("spec.fixtures.weights")

local FILES = {
  "Locales/enUS.lua", "Domain/Profile.lua", "Domain/Catalog.lua", "Domain/Resistances.lua", "Domain/Recommender.lua",
  "Domain/Crafting.lua",
  "UI/Format.lua", "UI/Session.lua",
}

describe("Session", function()
  local ns, profileCalls, level, recipes, inventory

  before_each(function()
    ns = loader.loadFiles(FILES, { GetLocale = function() return "enUS" end })
    profileCalls, level, recipes, inventory = 0, 20, {}, {}
  end)

  ---Crea una sesión de mago con un catálogo que incluye un elixir fabricable.
  ---@return table
  local function newSession()
    local items = { unpack(catalog) }
    items[#items + 1] = {
      id = 1030, category = "elixir", group = "intellect", minLevel = 20, effects = { intellect = 9 },
      crafts = { { profession = "alchemy", skill = 100, reagents = { { id = 765, count = 2 } } } },
    }
    items[#items + 1] = { id = 6050, category = "potion", group = "frostAbsorb", minLevel = 20,
      effects = { frostAbsorb = 1800 } }
    items[#items + 1] = { id = 13456, category = "potion", group = "frostAbsorb", minLevel = 48,
      effects = { frostAbsorb = 2600 } }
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
      names = {
        item = function(id)
          return "#" .. id
        end,
        profession = function(key)
          return key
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

  it("CA20.6, CA20.15: las filas de Resistencias marcan lo usable y cambian al subir de nivel", function()
    local session = newSession()
    local rows = session.resistanceRows()
    assert.are.same({ 13456, false, false }, { rows[1].itemId, rows[1].usable, rows[1].best })
    assert.are.same({ 6050, "frost", "Absorbs 1800 damage", true, true },
      { rows[2].itemId, rows[2].category, rows[2].effect, rows[2].usable, rows[2].best })
    level = 50
    session.invalidate()
    rows = session.resistanceRows()
    assert.are.same({ true, true }, { rows[1].usable, rows[1].best })
  end)

  it("CA10.5: /elx list lista todas las recomendaciones, sin filtro de modo", function()
    local found = false
    for _, line in ipairs(newSession().summaryLines()) do
      found = found or line == "  #4001"
    end
    assert.is_true(found)
  end)
end)
