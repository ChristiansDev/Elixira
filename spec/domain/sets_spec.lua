local loader = require("spec.support.loader")

describe("Sets", function()
  local ns = loader.loadFiles({ "Domain/Sets.lua" })
  local Sets = ns.Sets
  local flask = { id = 13510, category = "flask" }
  local elixir = { id = 13452, category = "elixir" }
  local potion = { id = 13442, category = "potion" }
  local otherPotion = { id = 13444, category = "potion" }
  local food = { id = 117, category = "food" }
  local healing = { id = 13446, category = "potion", group = "health", restore = { health = 1400 } }
  local mana = { id = 13444, category = "potion", group = "mana", restore = { mana = 1800 } }
  local scroll = { id = 955, category = "scroll" }

  local function newSet(items)
    return { name = "Raid", items = items or {} }
  end

  it("CA17.1: las pociones de vida y de maná no van en un set", function()
    assert.is_false(Sets.isDrinkable(healing))
    assert.is_false(Sets.isDrinkable(mana))
  end)

  it("CA17.1: pociones de buff, elixires y frascos son bebibles", function()
    assert.is_true(Sets.isDrinkable(flask))
    assert.is_true(Sets.isDrinkable(elixir))
    assert.is_true(Sets.isDrinkable(potion))
    assert.is_false(Sets.isDrinkable(food))
    assert.is_false(Sets.isDrinkable(scroll))
  end)

  it("CA17.2: añade un bebible al final del set", function()
    local set = newSet({ flask.id })
    assert.is_true(Sets.add(set, elixir))
    assert.are.same({ flask.id, elixir.id }, set.items)
  end)

  it("CA17.2: rechaza lo que no es bebible", function()
    local set = newSet()
    local ok, reason = Sets.add(set, food)
    assert.is_false(ok)
    assert.are.equal("notDrinkable", reason)
    assert.are.same({}, set.items)
  end)

  it("CA17.2: rechaza un objeto repetido", function()
    local set = newSet({ elixir.id })
    local ok, reason = Sets.add(set, elixir)
    assert.is_false(ok)
    assert.are.equal("duplicate", reason)
  end)

  it("CA17.2: admite varias pociones en cola, siempre al final", function()
    local catalog = { [potion.id] = potion, [otherPotion.id] = otherPotion, [flask.id] = flask, [elixir.id] = elixir }
    local set = newSet()
    assert.is_true(Sets.add(set, potion, catalog))
    assert.is_true(Sets.add(set, flask, catalog))
    assert.is_true(Sets.add(set, otherPotion, catalog))
    assert.is_true(Sets.add(set, elixir, catalog))
    assert.are.same({ flask.id, elixir.id, potion.id, otherPotion.id }, set.items)
  end)

  it("CA17.2: no pasa de diez objetos", function()
    local set = newSet({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 })
    local ok, reason = Sets.add(set, elixir)
    assert.is_false(ok)
    assert.are.equal("full", reason)
    assert.are.equal(10, #set.items)
  end)

  it("CA17.3: quita un objeto y conserva el orden", function()
    local set = newSet({ 1, 2, 3 })
    Sets.remove(set, 2)
    assert.are.same({ 1, 3 }, set.items)
  end)

  it("CA17.4: el nombre de la macro lleva el prefijo ELX", function()
    assert.are.equal("ELX Raid", Sets.macroName(newSet()))
  end)

  it("CA17.5: una cola /castsequence que se reinicia al salir de combate", function()
    local body = Sets.macroBody(newSet({ flask.id, elixir.id }))
    assert.are.equal("#showtooltip\n/castsequence reset=combat item:13510, item:13452", body)
  end)

  it("CA17.5: un set vacío solo lleva #showtooltip", function()
    assert.are.equal("#showtooltip", Sets.macroBody(newSet()))
  end)

  it("CA17.5: un set lleno cabe en 255 caracteres", function()
    local set = newSet({ 999991, 999992, 999993, 999994, 999995, 999996, 999997, 999998, 999999, 999990 })
    assert.is_true(#Sets.macroBody(set) <= 255)
    assert.are.equal(10, Sets.MAX_ITEMS)
  end)

  it("CA17.6: valida y recorta el nombre del set", function()
    assert.are.equal("JcJ", Sets.validName("  JcJ "))
    assert.are.equal("Mazmorra 5", Sets.validName("Mazmorra 5"))
    assert.is_nil(Sets.validName(""))
    assert.is_nil(Sets.validName("   "))
    assert.is_nil(Sets.validName("Nombre demasiado largo"))
    assert.is_nil(Sets.validName("a\nb"))
    assert.is_nil(Sets.validName(42))
  end)
end)
