local loader = require("spec.support.loader")

local FILES = { "Domain/Profile.lua", "Domain/Crafting.lua" }

local PEACEBLOOM, SILVERLEAF, EMPTY_VIAL = 2447, 765, 3371

local ELIXIR = {
  id = 2454, category = "elixir", group = "strength", minLevel = 2, effects = { strength = 4 },
  crafts = {
    {
      profession = "alchemy", skill = 50,
      reagents = { { id = SILVERLEAF, count = 2 }, { id = PEACEBLOOM, count = 1 }, { id = EMPTY_VIAL, count = 1 } },
    },
    { profession = "firstAid", skill = 1, reagents = { { id = PEACEBLOOM, count = 3 } } },
  },
}

describe("Crafting", function()
  local Profile, Crafting

  before_each(function()
    local ns = loader.loadFiles(FILES)
    Profile, Crafting = ns.Profile, ns.Crafting
  end)

  ---Crea un guerrero de nivel 20 con las profesiones dadas.
  ---@param professions table<string, number>
  ---@return table
  local function warrior(professions)
    return Profile.new({ class = "WARRIOR", level = 20, faction = "Horde", professions = professions })
  end

  it("un alquimista con la receta puede fabricarlo y ve los materiales que le faltan", function()
    local status = Crafting.status(ELIXIR, warrior({ alchemy = 60 }), { alchemy = { [2454] = true } },
      { [SILVERLEAF] = 1, [EMPTY_VIAL] = 3 })
    assert.are.same({
      kind = "canCraft",
      missing = { { id = SILVERLEAF, count = 1 }, { id = PEACEBLOOM, count = 1 } },
    }, status)
  end)

  it("con todos los materiales en las bolsas no falta nada", function()
    local status = Crafting.status(ELIXIR, warrior({ alchemy = 60 }), { alchemy = { [2454] = true } },
      { [SILVERLEAF] = 2, [PEACEBLOOM] = 4, [EMPTY_VIAL] = 1 })
    assert.are.same({ kind = "canCraft", missing = {} }, status)
  end)

  it("si la habilidad alcanza la receta pero no la conoce, está disponible para su nivel", function()
    local status = Crafting.status(ELIXIR, warrior({ alchemy = 50 }), { alchemy = {} }, {})
    assert.are.same({ kind = "availableForSkill", profession = "alchemy" }, status)
  end)

  it("si nunca abrió la ventana de la profesión, se trata como receta no conocida", function()
    local status = Crafting.status(ELIXIR, warrior({ alchemy = 75 }), {}, {})
    assert.are.same({ kind = "availableForSkill", profession = "alchemy" }, status)
  end)

  it("con habilidad insuficiente y sin la receta no dice nada", function()
    assert.is_nil(Crafting.status(ELIXIR, warrior({ alchemy = 49 }), { alchemy = {} }, {}))
  end)

  it("con otra profesión o un consumible que no se fabrica no dice nada", function()
    assert.is_nil(Crafting.status(ELIXIR, warrior({ cooking = 300 }), {}, {}))
    assert.is_nil(Crafting.status(ELIXIR, warrior({ cooking = 300 }), { cooking = { [2454] = true } }, {}))
    local potion = { id = 118, category = "potion", group = "health", minLevel = 1, restore = { health = 80 } }
    assert.is_nil(Crafting.status(potion, warrior({ alchemy = 300 }), {}, {}))
  end)

  it("si dos profesiones lo fabrican usa la del jugador y prefiere la receta que conoce", function()
    local firstAid = Crafting.status(ELIXIR, warrior({ firstAid = 10 }), {}, {})
    assert.are.same({ kind = "availableForSkill", profession = "firstAid" }, firstAid)
    local both = Crafting.status(ELIXIR, warrior({ alchemy = 10, firstAid = 10 }), { alchemy = { [2454] = true } },
      { [PEACEBLOOM] = 3 })
    assert.are.equal("canCraft", both.kind)
    assert.are.same({ { id = SILVERLEAF, count = 2 }, { id = EMPTY_VIAL, count = 1 } }, both.missing)
  end)

  describe("details", function()
    it("lista cada receta con su objeto de receta y los materiales con lo que hay en las bolsas", function()
      local item = {
        id = 13452,
        crafts = {
          {
            profession = "alchemy", skill = 280, recipe = 13491,
            reagents = { { id = 13465, count = 2 }, { id = 8925, count = 1 } },
          },
          { profession = "cooking", skill = 1, reagents = { { id = 2447, count = 3 } } },
        },
      }
      assert.are.same({
        {
          profession = "alchemy", skill = 280, recipe = 13491,
          reagents = { { id = 13465, count = 2, owned = 5 }, { id = 8925, count = 1, owned = 0 } },
        },
        { profession = "cooking", skill = 1, reagents = { { id = 2447, count = 3, owned = 1 } } },
      }, Crafting.details(item, { [13465] = 5, [2447] = 1 }))
    end)

    it("un consumible que no se fabrica no tiene detalle", function()
      assert.are.same({}, Crafting.details({ id = 1 }, {}))
    end)
  end)
end)
