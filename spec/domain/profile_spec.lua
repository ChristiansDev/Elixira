local loader = require("spec.support.loader")

describe("Profile", function()
  local Profile

  before_each(function()
    Profile = loader.loadFiles({ "Domain/Profile.lua" }).Profile
  end)

  ---Construye los árboles de talentos de un guerrero con los puntos indicados.
  ---@param arms number
  ---@param fury number
  ---@param protection number
  ---@return table[]
  local function warriorTabs(arms, fury, protection)
    return {
      { key = "arms", points = arms },
      { key = "fury", points = fury },
      { key = "protection", points = protection },
    }
  end

  it("RF1: un guerrero nivel 24 con 15 puntos en Armas es Guerrero / Armas / 24", function()
    local profile = Profile.new({ class = "WARRIOR", level = 24, faction = "Horde", tabs = warriorTabs(15, 0, 0) })
    assert.are.equal("WARRIOR", profile.class)
    assert.are.equal("arms", profile.spec)
    assert.are.equal(24, profile.level)
    assert.are.equal("Horde", profile.faction)
  end)

  it("elige el árbol con más puntos aunque haya puntos repartidos", function()
    local profile = Profile.new({ class = "WARRIOR", level = 40, faction = "Horde", tabs = warriorTabs(5, 26, 0) })
    assert.are.equal("fury", profile.spec)
  end)

  it("en empate elige el primer árbol para ser determinista", function()
    local profile = Profile.new({ class = "WARRIOR", level = 30, faction = "Horde", tabs = warriorTabs(0, 10, 10) })
    assert.are.equal("fury", profile.spec)
  end)

  it("sin puntos de talento no tiene especialización", function()
    local profile = Profile.new({ class = "WARRIOR", level = 5, faction = "Horde", tabs = warriorTabs(0, 0, 0) })
    assert.is_nil(profile.spec)
  end)

  it("respeta la especialización elegida a mano", function()
    local profile = Profile.new({
      class = "WARRIOR", level = 40, faction = "Horde", tabs = warriorTabs(31, 0, 0), forcedSpec = "protection",
    })
    assert.are.equal("protection", profile.spec)
  end)

  it("conserva las profesiones y usa una tabla vacía si no hay", function()
    local withAlchemy = Profile.new({
      class = "MAGE", level = 30, faction = "Alliance", professions = { alchemy = 150 },
    })
    local without = Profile.new({ class = "MAGE", level = 30, faction = "Alliance" })
    assert.are.equal(150, withAlchemy.professions.alchemy)
    assert.are.same({}, without.professions)
  end)

  it("solo guerreros y pícaros no usan maná", function()
    assert.is_false(Profile.usesMana({ class = "WARRIOR" }))
    assert.is_false(Profile.usesMana({ class = "ROGUE" }))
    for _, class in ipairs({ "MAGE", "PRIEST", "WARLOCK", "DRUID", "PALADIN", "SHAMAN", "HUNTER" }) do
      assert.is_true(Profile.usesMana({ class = class }), class)
    end
  end)

  it("isSpecOf solo acepta especializaciones de la clase", function()
    assert.is_true(Profile.isSpecOf("MAGE", "frost"))
    assert.is_false(Profile.isSpecOf("MAGE", "arms"))
    assert.is_false(Profile.isSpecOf("MAGE", nil))
    assert.is_false(Profile.isSpecOf("UNKNOWN", "frost"))
  end)
end)

