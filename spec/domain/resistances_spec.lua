local loader = require("spec.support.loader")

local FILES = { "Domain/Profile.lua", "Domain/Catalog.lua", "Domain/Resistances.lua" }

local MAGIC = {
  id = 9036, category = "potion", group = "magicResistance", minLevel = 32,
  effects = { arcaneResistance = 50, fireResistance = 50, frostResistance = 50, natureResistance = 50,
    shadowResistance = 50 },
}
local FIRE = { id = 6049, category = "potion", group = "fireAbsorb", minLevel = 28, effects = { fireAbsorb = 1300 } }
local GREATER_FIRE = { id = 13457, category = "potion", group = "fireAbsorb", minLevel = 48,
  effects = { fireAbsorb = 2600 } }
local HOLY = { id = 6051, category = "potion", group = "holyAbsorb", minLevel = 18, effects = { holyAbsorb = 400 } }
local ARTHAS = { id = 9088, category = "elixir", group = "shadowResistance", minLevel = 1,
  effects = { shadowResistance = 10 } }
local SHADOW = { id = 6048, category = "potion", group = "shadowAbsorb", minLevel = 22,
  effects = { shadowAbsorb = 900 } }
local HORDE_ONLY = { id = 7001, category = "elixir", group = "frostResistance", minLevel = 1, faction = "Horde",
  effects = { frostResistance = 20 } }
local AGILITY = { id = 1001, category = "elixir", group = "agility", minLevel = 2, effects = { agility = 4 } }
local HEALING = { id = 2001, category = "potion", group = "health", minLevel = 1, restore = { health = 90 } }

describe("Resistances", function()
  local ns, Resistances

  before_each(function()
    ns = loader.loadFiles(FILES)
    Resistances = ns.Resistances
  end)

  ---Crea un perfil de guerrero de la Alianza al nivel dado.
  ---@param level number
  ---@return table
  local function warrior(level)
    return ns.Profile.new({ class = "WARRIOR", level = level, faction = "Alliance" })
  end

  ---Resume una lista como "elemento:id:tipo:mejor".
  ---@param entries table[]
  ---@return string[]
  local function summary(entries)
    local result = {}
    for index, entry in ipairs(entries) do
      result[index] = ("%s:%d:%s:%s"):format(entry.element, entry.item.id, entry.kind, tostring(entry.best))
    end
    return result
  end

  it("CA20.4: los elementos van en orden fijo", function()
    assert.are.same({ "fire", "nature", "frost", "shadow", "arcane", "holy" }, Resistances.ELEMENTS)
  end)

  it("CA20.5: lee la protección de cada elemento, resistencia antes que absorción", function()
    local mixed = { id = 1, category = "elixir", minLevel = 1, effects = { fireAbsorb = 100, fireResistance = 5 } }
    assert.are.same({
      { element = "fire", kind = "resistance", amount = 5 },
      { element = "fire", kind = "absorb", amount = 100 },
    }, Resistances.of(mixed))
    assert.are.same({}, Resistances.of(AGILITY))
    assert.are.same({}, Resistances.of(HEALING))
    assert.are.equal(5, #Resistances.of(MAGIC))
  end)

  it("CA20.6: lista todos, también los de más nivel o profesión, sin los de otra facción o clase", function()
    local catalog = { AGILITY, HEALING, FIRE, GREATER_FIRE, MAGIC, HORDE_ONLY, ARTHAS }
    assert.are.same({
      "fire:9036:resistance:false",
      "fire:13457:absorb:false",
      "fire:6049:absorb:true",
      "nature:9036:resistance:false",
      "frost:9036:resistance:false",
      "shadow:9036:resistance:false",
      "shadow:9088:resistance:true",
      "arcane:9036:resistance:false",
    }, summary(Resistances.list(warrior(30), catalog)))
  end)

  it("CA20.6: marca si se puede usar ya y un consumible de varios elementos sale en cada uno", function()
    local usable = {}
    for _, entry in ipairs(Resistances.list(warrior(30), { FIRE, GREATER_FIRE })) do
      usable[entry.item.id] = entry.usable
    end
    assert.are.same({ [6049] = true, [13457] = false }, usable)
    local elements = {}
    for _, entry in ipairs(Resistances.list(warrior(40), { MAGIC })) do
      elements[#elements + 1] = entry.element
    end
    assert.are.same({ "fire", "nature", "frost", "shadow", "arcane" }, elements)
  end)

  it("CA20.7: ordena por resistencia, cantidad, nivel e id y marca el mejor usable de cada elemento y tipo", function()
    local catalog = { SHADOW, FIRE, HOLY, ARTHAS, GREATER_FIRE, MAGIC }
    assert.are.same({
      "fire:9036:resistance:true",
      "fire:13457:absorb:true",
      "fire:6049:absorb:false",
      "nature:9036:resistance:true",
      "frost:9036:resistance:true",
      "shadow:9036:resistance:true",
      "shadow:9088:resistance:false",
      "shadow:6048:absorb:true",
      "arcane:9036:resistance:true",
      "holy:6051:absorb:true",
    }, summary(Resistances.list(warrior(60), catalog)))
  end)

  it("CA20.7: en empate de cantidad gana el de menor nivel y luego el de menor id", function()
    local a = { id = 20, category = "potion", minLevel = 10, effects = { frostAbsorb = 500 } }
    local b = { id = 10, category = "potion", minLevel = 10, effects = { frostAbsorb = 500 } }
    local c = { id = 5, category = "potion", minLevel = 20, effects = { frostAbsorb = 500 } }
    assert.are.same({ "frost:10:absorb:true", "frost:20:absorb:false", "frost:5:absorb:false" },
      summary(Resistances.list(warrior(60), { c, a, b })))
  end)

  it("CA20.8: solo protege si todos sus efectos son de resistencia o absorción", function()
    assert.is_true(Resistances.isOnly(MAGIC))
    assert.is_true(Resistances.isOnly(FIRE))
    assert.is_false(Resistances.isOnly(AGILITY))
    assert.is_false(Resistances.isOnly(HEALING))
    assert.is_false(Resistances.isOnly({ id = 1, category = "elixir", minLevel = 1,
      effects = { stamina = 5, fireResistance = 5 } }))
  end)
end)
