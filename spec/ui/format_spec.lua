local loader = require("spec.support.loader")

local NAMES = {
  [13491] = "Recipe: Elixir of the Mongoose", [13465] = "Mountain Silversage",
  [765] = "Silverleaf", [2447] = "Peacebloom", [2459] = "Swiftness Potion", [3383] = "Elixir of Wisdom",
}

describe("Format", function()
  local Format, names

  before_each(function()
    Format = loader.loadFiles({ "Locales/enUS.lua", "UI/Format.lua" }, { GetLocale = function() return "enUS" end })
      .Format
    names = {
      item = function(id)
        return NAMES[id]
      end,
      profession = function(key)
        return key == "alchemy" and "Alchemy" or key
      end,
      zone = function(mapId)
        return mapId == 1411 and "Durotar" or nil
      end,
    }
  end)

  ---Devuelve solo los textos de las líneas.
  ---@param lines table[]
  ---@return string[]
  local function texts(lines)
    local result = {}
    for index, line in ipairs(lines) do
      result[index] = line.text
    end
    return result
  end

  it("cada veredicto tiene su línea y color", function()
    assert.are.same({ { text = "Elixira: recommended for you", color = "good" } },
      Format.verdictLines({ kind = "recommended" }, nil, names))
    assert.are.same({ { text = "Elixira: outclassed by Swiftness Potion", color = "muted" } },
      Format.verdictLines({ kind = "outclassed", by = { id = 2459 } }, nil, names))
    assert.are.same({ { text = "Elixira: not useful for your spec", color = "muted" } },
      Format.verdictLines({ kind = "notUseful" }, nil, names))
    assert.are.same({ { text = "Elixira: you can't use this", color = "bad" } },
      Format.verdictLines({ kind = "unusable" }, nil, names))
  end)

  it("RF9: si lo puede fabricar lo dice y lista los materiales que faltan", function()
    local craft = { kind = "canCraft", missing = { { id = 765, count = 2 }, { id = 2447, count = 1 } } }
    assert.are.same({
      "Elixira: recommended for you",
      "You can craft it",
      "Missing: 2x Silverleaf, 1x Peacebloom",
    }, texts(Format.verdictLines({ kind = "recommended" }, craft, names)))
  end)

  it("RF9: sin materiales pendientes no añade la línea de faltantes", function()
    local lines = Format.verdictLines({ kind = "recommended" }, { kind = "canCraft", missing = {} }, names)
    assert.are.same({ "Elixira: recommended for you", "You can craft it" }, texts(lines))
  end)

  it("RF9: si no conoce la receta dice que está disponible para su nivel de profesión", function()
    local lines = Format.verdictLines({ kind = "recommended" }, { kind = "availableForSkill", profession = "alchemy" },
      names)
    assert.are.same({ "Elixira: recommended for you", "Available for your Alchemy skill" }, texts(lines))
  end)

  it("sin veredicto no hay líneas", function()
    assert.are.same({}, Format.verdictLines(nil, nil, names))
  end)

  it("RF6: el aviso de subida de nivel lista las mejoras, y nada si no las hay", function()
    local upgrades = { { slot = "elixir/spirit", item = { id = 3383 } }, { slot = "potion/x", item = { id = 2459 } } }
    assert.are.same({
      "Elixira: new recommendations at level 30:",
      "  Elixir of Wisdom",
      "  Swiftness Potion",
    }, Format.upgradeLines(upgrades, 30, names))
    assert.are.same({}, Format.upgradeLines({}, 30, names))
  end)

  it("el resumen del comando lista las recomendaciones ordenadas por slot", function()
    local recommendations = {
      ["potion/x"] = { slot = "potion/x", item = { id = 2459 } },
      ["elixir/spirit"] = { slot = "elixir/spirit", item = { id = 3383 } },
    }
    assert.are.same({ "Elixira: your recommendations:", "  Elixir of Wisdom", "  Swiftness Potion" },
      Format.summaryLines(recommendations, names))
    assert.are.same({ "Elixira: nothing to recommend yet." }, Format.summaryLines({}, names))
  end)

  it("las filas del panel siguen el orden recibido con categoría, mejor, bolsas y fabricación", function()
    local rows = Format.panelRows({
      { slot = "elixir/spirit", best = true, item = { id = 3383, category = "elixir", minLevel = 30 } },
      { slot = "potion/x", best = false, item = { id = 2459, category = "potion", minLevel = 15 } },
    }, { [2459] = 4 }, function(item)
      if item.id == 3383 then
        return { kind = "availableForSkill", profession = "alchemy" }
      end
      return { kind = "canCraft", missing = {} }
    end, names, function(item)
      return item.id == 3383 and { { profession = "alchemy", skill = 1, reagents = {} } } or {}
    end)
    assert.are.same({
      { itemId = 3383, name = "Elixir of Wisdom", category = "elixir", best = true, level = "Level 30",
        owned = "In bags: 0", ownedCount = 0, craftable = false,
        craft = "Available for your Alchemy skill",
        details = {
          { text = "Alchemy (skill 1)", color = "info" },
          { text = "Learned from a trainer", color = "muted" },
        } },
      { itemId = 2459, name = "Swiftness Potion", category = "potion", best = false, level = "Level 15",
        owned = "In bags: 4", ownedCount = 4, craftable = true, craft = "You can craft it",
        details = { { text = "Not crafted: buy it or find it.", color = "muted" } } },
    }, rows)
  end)

  it("el detalle muestra la profesión, el objeto de receta enlazable y los materiales con tengo/necesito", function()
    local lines = Format.detailLines({
      {
        profession = "alchemy", skill = 280, recipe = 13491,
        reagents = { { id = 13465, count = 2, owned = 5 }, { id = 765, count = 1, owned = 0 } },
      },
    }, names)
    assert.are.same({
      { text = "Alchemy (skill 280)", color = "info" },
      { text = "Learned from Recipe: Elixir of the Mongoose", color = "muted", itemId = 13491 },
      { text = "2/2 Mountain Silversage", color = "good", itemId = 13465 },
      { text = "0/1 Silverleaf", color = "bad", itemId = 765 },
    }, lines)
  end)

  it("RV6: bajo la receta lista hasta 3 vendedores con su zona y coordenadas", function()
    local vendors = {
      { name = "Ann", mapId = 1411, x = 50.6, y = 40 },
      { name = "Bob" },
      { name = "Cid", mapId = 1411 },
      { name = "Dan", mapId = 1411 },
    }
    local lines = Format.detailLines({
      { profession = "alchemy", skill = 280, recipe = 13491, reagents = {}, vendors = vendors },
    }, names)
    assert.are.same({
      "Alchemy (skill 280)",
      "Learned from Recipe: Elixir of the Mongoose",
      "Sold by Ann in Durotar (50.6, 40.0)",
      "Sold by Bob in unknown zone",
      "Sold by Cid in Durotar",
    }, texts(lines))
    assert.are.equal("muted", lines[3].color)
  end)
end)
