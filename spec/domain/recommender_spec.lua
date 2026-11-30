local loader = require("spec.support.loader")
local catalog = require("spec.fixtures.catalog")
local weights = require("spec.fixtures.weights")

local FILES = { "Domain/Profile.lua", "Domain/Catalog.lua", "Domain/Recommender.lua" }

describe("Recommender", function()
  local ns, Profile, Recommender

  before_each(function()
    ns = loader.loadFiles(FILES)
    Profile, Recommender = ns.Profile, ns.Recommender
  end)

  ---Crea un perfil de guerrero de Armas de la Horda al nivel dado.
  ---@param level number
  ---@return table
  local function armsWarrior(level)
    local tabs = { { key = "arms", points = 15 } }
    return Profile.new({ class = "WARRIOR", level = level, faction = "Horde", tabs = tabs })
  end

  ---Crea un perfil de mago de Escarcha al nivel y facción dados.
  ---@param level number
  ---@param faction string|nil
  ---@return table
  local function frostMage(level, faction)
    local tabs = { { key = "frost", points = 20 } }
    return Profile.new({ class = "MAGE", level = level, faction = faction or "Horde", tabs = tabs })
  end

  ---Devuelve el id recomendado para un slot, o nil.
  ---@param recommendations table
  ---@param slot string
  ---@return number|nil
  local function idFor(recommendations, slot)
    local rec = recommendations[slot]
    return rec and rec.item.id
  end

  describe("recommend", function()
    it("RF2: como máximo uno por slot, con nivel permitido y la mayor puntuación para Armas", function()
      local recs = Recommender.recommend(armsWarrior(24), catalog, weights)
      for slot, rec in pairs(recs) do
        assert.are.equal(slot, rec.slot)
        assert.is_true(rec.item.minLevel <= 24)
      end
      assert.are.equal(1002, idFor(recs, "elixir/agility"))
      assert.are.equal(2003, idFor(recs, "potion/health"))
      assert.are.equal(3001, idFor(recs, "weaponBuff/sharpening"))
    end)

    it("en empate de puntuación gana el de menor nivel requerido", function()
      local recs = Recommender.recommend(armsWarrior(24), catalog, weights)
      assert.are.equal(1010, idFor(recs, "elixir/strength"))
    end)

    it("en empate total gana el id menor", function()
      local recs = Recommender.recommend(armsWarrior(24), catalog, weights)
      assert.are.equal(4001, idFor(recs, "bandage/health"))
    end)

    it("no recomienda lo que no aporta a la especialización", function()
      local recs = Recommender.recommend(armsWarrior(24), catalog, weights)
      assert.is_nil(recs["elixir/intellect"])
    end)

    it("un guerrero no recibe pociones de maná", function()
      local recs = Recommender.recommend(armsWarrior(60), catalog, weights)
      assert.is_nil(recs["potion/mana"])
    end)

    it("RF3: un mago nunca recibe piedras de afilar ni consumibles de la otra facción", function()
      local recs = Recommender.recommend(frostMage(60, "Horde"), catalog, weights)
      assert.is_nil(recs["weaponBuff/sharpening"])
      assert.is_nil(recs["food/wellFed"])
      assert.are.equal(3010, idFor(recs, "weaponBuff/oil"))
      assert.are.equal(2010, idFor(recs, "potion/mana"))
    end)

    it("la facción correcta sí recibe su consumible", function()
      local recs = Recommender.recommend(frostMage(60, "Alliance"), catalog, weights)
      assert.are.equal(5001, idFor(recs, "food/wellFed"))
    end)

    it("a nivel 1 solo recomienda lo de nivel 1", function()
      local recs = Recommender.recommend(armsWarrior(1), catalog, weights)
      assert.are.equal(2001, idFor(recs, "potion/health"))
      assert.is_nil(recs["elixir/agility"])
    end)

    it("a nivel 60 recomienda lo mejor de cada slot", function()
      local recs = Recommender.recommend(armsWarrior(60), catalog, weights)
      assert.are.equal(1003, idFor(recs, "elixir/agility"))
    end)

    it("sin especialización usa los pesos de subida de nivel", function()
      local profile = Profile.new({ class = "WARRIOR", level = 24, faction = "Horde" })
      local recs = Recommender.recommend(profile, catalog, weights)
      assert.are.equal(1002, idFor(recs, "elixir/agility"))
    end)

    it("una clase sin pesos solo recibe consumibles de recuperación", function()
      local profile = Profile.new({ class = "ROGUE", level = 30, faction = "Horde" })
      local recs = Recommender.recommend(profile, catalog, weights)
      assert.is_nil(recs["elixir/agility"])
      assert.are.equal(2003, idFor(recs, "potion/health"))
    end)
  end)

  describe("ranked", function()
    it("lista todo lo útil y usable por slot, de mejor a peor, y marca el mejor de cada slot", function()
      local ranked = Recommender.ranked(armsWarrior(24), catalog, weights)
      local ids, best = {}, {}
      for index, entry in ipairs(ranked) do
        ids[index] = entry.item.id
        best[entry.item.id] = entry.best
      end
      assert.are.same({ 4001, 4002, 1002, 1001, 1010, 1011, 2003, 2002, 2001, 3001 }, ids)
      assert.is_true(best[1002])
      assert.is_false(best[1001])
      assert.is_true(best[4001])
      assert.is_false(best[4002])
    end)

    it("los mejores coinciden con recommend", function()
      local profile = frostMage(60, "Alliance")
      local recs = Recommender.recommend(profile, catalog, weights)
      local count = 0
      for _, entry in ipairs(Recommender.ranked(profile, catalog, weights)) do
        if entry.best then
          count = count + 1
          assert.are.equal(recs[entry.slot].item.id, entry.item.id)
        end
      end
      local slots = 0
      for _ in pairs(recs) do
        slots = slots + 1
      end
      assert.are.equal(slots, count)
    end)
  end)

  describe("verdict", function()
    it("marca como recomendado el mejor de su slot", function()
      local verdict = Recommender.verdict(1002, armsWarrior(24), catalog, weights)
      assert.are.equal("recommended", verdict.kind)
    end)

    it("marca como superado y dice por cuál", function()
      local verdict = Recommender.verdict(1001, armsWarrior(24), catalog, weights)
      assert.are.equal("outclassed", verdict.kind)
      assert.are.equal(1002, verdict.by.id)
    end)

    it("marca como no útil lo que no aporta a la especialización", function()
      local verdict = Recommender.verdict(1020, armsWarrior(24), catalog, weights)
      assert.are.equal("notUseful", verdict.kind)
    end)

    it("marca como no usable lo de otra clase, otra facción o mayor nivel", function()
      assert.are.equal("unusable", Recommender.verdict(3001, frostMage(60), catalog, weights).kind)
      assert.are.equal("unusable", Recommender.verdict(5001, frostMage(60, "Horde"), catalog, weights).kind)
      assert.are.equal("unusable", Recommender.verdict(1003, armsWarrior(24), catalog, weights).kind)
      assert.are.equal("unusable", Recommender.verdict(2010, armsWarrior(60), catalog, weights).kind)
    end)

    it("no opina sobre objetos que no están en el catálogo", function()
      assert.is_nil(Recommender.verdict(999999, armsWarrior(24), catalog, weights))
    end)
  end)

  describe("upgrades", function()
    it("RF6: al subir a un nivel que desbloquea algo mejor, devuelve el objeto nuevo", function()
      local upgrades = Recommender.upgrades(armsWarrior(20), 21, catalog, weights)
      assert.are.equal(1, #upgrades)
      assert.are.equal("potion/health", upgrades[1].slot)
      assert.are.equal(2003, upgrades[1].item.id)
      assert.are.equal(2002, upgrades[1].previous.id)
    end)

    it("RF6: si no hay mejoras, devuelve una lista vacía", function()
      assert.are.same({}, Recommender.upgrades(armsWarrior(25), 26, catalog, weights))
    end)

    it("incluye slots nuevos y los ordena por slot", function()
      local upgrades = Recommender.upgrades(armsWarrior(14), 15, catalog, weights)
      assert.are.equal(1, #upgrades)
      assert.are.equal("weaponBuff/sharpening", upgrades[1].slot)
      assert.is_nil(upgrades[1].previous)
    end)
  end)
end)

describe("Catalog", function()
  it("CA14.2: acepta la categoría de pergaminos", function()
    assert.is_true(loader.loadFiles(FILES).Catalog.CATEGORIES.scroll)
  end)

  it("CA13.2: reúne los hechizos de buff del catálogo con el nombre de su consumible", function()
    local spells = loader.loadFiles(FILES).Catalog.buffSpells({
      { id = 1, category = "elixir", buff = 100 },
      { id = 2, category = "potion" },
      { id = 3, category = "scroll", buff = 300 },
    })
    assert.are.same({ [100] = 1, [300] = 3 }, spells)
  end)

  it("indexa por id y agrupa por slot", function()
    local Catalog = loader.loadFiles(FILES).Catalog
    assert.are.equal(1002, Catalog.byId(catalog)[1002].id)
    assert.are.equal("elixir/agility", Catalog.slotOf({ category = "elixir", group = "agility" }))
    assert.are.equal("bandage", Catalog.slotOf({ category = "bandage" }))
  end)

  it("una venda que pide Primeros auxilios solo se recomienda con esa habilidad", function()
    local loaded = loader.loadFiles(FILES)
    local Profile, Recommender = loaded.Profile, loaded.Recommender
    local function idFor(recommendations, slot)
      local rec = recommendations[slot]
      return rec and rec.item.id
    end
    local bandages = {
      { id = 1251, category = "bandage", minLevel = 1, restore = { health = 66 } },
      {
        id = 14530, category = "bandage", minLevel = 1,
        requires = { profession = "firstAid", skill = 290 }, restore = { health = 2000 },
        crafts = { { profession = "firstAid", skill = 290, reagents = {} } },
      },
    }
    local function warrior(professions)
      return Profile.new({ class = "WARRIOR", level = 60, faction = "Horde", professions = professions })
    end
    local function best(professions)
      return idFor(Recommender.recommend(warrior(professions), bandages, weights), "bandage")
    end
    assert.are.equal(1251, best({}))
    assert.are.equal(1251, best({ firstAid = 289 }))
    assert.are.equal(14530, best({ firstAid = 290 }))
    assert.are.equal("unusable", Recommender.verdict(14530, warrior({}), bandages, weights).kind)
  end)

  it("con Primeros auxilios recomienda la mejor venda que el personaje puede fabricar con su habilidad", function()
    local loaded = loader.loadFiles(FILES)
    local Profile, Recommender = loaded.Profile, loaded.Recommender
    local function bandage(id, useSkill, health, craftSkill)
      return {
        id = id, category = "bandage", minLevel = 1,
        requires = { profession = "firstAid", skill = useSkill }, restore = { health = health },
        crafts = craftSkill and { { profession = "firstAid", skill = craftSkill, reagents = {} } } or nil,
      }
    end
    local bandages = {
      bandage(8545, 175, 1104, 240),
      bandage(14529, 200, 1360, 260),
      bandage(14530, 225, 2000, 290),
      bandage(23684, 225, 2500, 300),
      bandage(19307, 225, 2000, nil),
    }
    local paladin = Profile.new({
      class = "PALADIN", level = 60, faction = "Alliance", professions = { firstAid = 265 },
    })
    local ranked = Recommender.ranked(paladin, bandages, weights)
    assert.are.equal(14529, Recommender.recommend(paladin, bandages, weights).bandage.item.id)
    assert.are.same({ 14529, 8545 }, { ranked[1].item.id, ranked[2].item.id })
    assert.are.equal(2, #ranked)
    assert.are.equal("recommended", Recommender.verdict(19307, paladin, bandages, weights).kind)
    assert.are.equal("recommended", Recommender.verdict(23684, paladin, bandages, weights).kind)
    assert.are.equal("outclassed", Recommender.verdict(8545, paladin, bandages, weights).kind)
  end)
end)
