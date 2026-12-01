local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Domain/Sets.lua", "Adapters/Items.lua", "UI/Theme.lua", "UI/SetsSection.lua" }

describe("SetsSection", function()
  local Section, api, db, counts, macroCalls, macroStatus
  local flask = { id = 13510, category = "flask" }
  local elixir = { id = 13452, category = "elixir" }
  local potion = { id = 13442, category = "potion" }
  local food = { id = 117, category = "food" }
  local healing = { id = 13446, category = "potion", restore = { health = 1400 } }
  local byId = {
    [flask.id] = flask, [elixir.id] = elixir, [potion.id] = potion, [food.id] = food, [healing.id] = healing,
  }

  before_each(function()
    db = { sets = {} }
    counts = { [flask.id] = 2, [elixir.id] = 5, [potion.id] = 3, [food.id] = 20, [healing.id] = 4 }
    macroCalls, macroStatus = {}, "ok"
    api = require("spec.support.wow_api").new({
      UIParent = {},
      C_Item = { GetItemIconByID = function() return 1 end },
      Item = { CreateFromItemID = function() return { IsItemEmpty = function() return true end } end },
    })
    local ns = loader.load(FILES, loader.sandbox(api))
    ns.Macros = {
      pickup = function(set) macroCalls[#macroCalls + 1] = { "pickup", set.name } return macroStatus end,
      refresh = function(set) macroCalls[#macroCalls + 1] = { "refresh", set.name } end,
      remove = function(set) macroCalls[#macroCalls + 1] = { "remove", set.name } return macroStatus end,
    }
    Section = ns.SetsSection
    Section.configure({
      sets = function() return db.sets end,
      byId = byId,
      counts = function() return counts end,
    })
  end)

  it("CA17.12: crea un set con nombre válido y lo elige", function()
    assert.is_true(Section.create("  Raid "))
    assert.are.same({ { name = "Raid", items = {} } }, db.sets)
    assert.are.equal(1, Section.selected())
  end)

  it("CA17.12: no crea sets con nombre no válido, repetido o de más", function()
    Section.create("Raid")
    assert.is_false(Section.create(""))
    assert.is_false(Section.create("Raid"))
    for index = 2, 10 do
      Section.create("S" .. index)
    end
    assert.is_false(Section.create("Otro"))
    assert.are.equal(10, #db.sets)
    assert.are.same({
      "Elixira: the set name must have 1 to 12 letters.",
      "Elixira: there is already a set with that name.",
      "Elixira: you can have up to 10 sets.",
    }, api.__printed)
  end)

  it("CA17.14: los candidatos son los bebibles de las bolsas que no están en el set, sin pociones de vida", function()
    Section.create("Raid")
    Section.addItem(elixir.id)
    assert.are.same({ flask.id, potion.id }, Section.candidates())
  end)

  it("CA17.14: sin set elegido no hay candidatos", function()
    assert.are.same({}, Section.candidates())
  end)

  it("CA17.14: avisa del motivo si el set rechaza el objeto", function()
    Section.create("Raid")
    Section.addItem(elixir.id)
    Section.addItem(elixir.id)
    assert.are.same({ "Elixira: that drinkable is already in the set." }, api.__printed)
  end)

  it("CA17.17: añadir y quitar reescribe la macro si ya existe", function()
    Section.create("Raid")
    Section.addItem(potion.id)
    Section.addItem(flask.id)
    assert.are.same({ flask.id, potion.id }, db.sets[1].items)
    Section.removeItem(flask.id)
    assert.are.same({ potion.id }, db.sets[1].items)
    assert.are.same({ { "refresh", "Raid" }, { "refresh", "Raid" }, { "refresh", "Raid" } }, macroCalls)
  end)

  it("CA17.15: poner en la barra coge la macro y explica qué hacer", function()
    Section.create("Raid")
    Section.place()
    assert.are.same({ "pickup", "Raid" }, macroCalls[1])
    assert.are.same({ "Elixira: drop the macro ELX Raid on your action bar and bind a key to it." }, api.__printed)
  end)

  it("CA17.15: avisa en el chat si la macro no se puede crear", function()
    Section.create("Raid")
    macroStatus = "full"
    Section.place()
    assert.are.same({ "Elixira: no free character macro slots. Delete one in /macro." }, api.__printed)
  end)

  it("CA17.15: borrar un set quita su macro y elige el anterior", function()
    Section.create("Raid")
    Section.create("PvP")
    Section.delete()
    assert.are.same({ { name = "Raid", items = {} } }, db.sets)
    assert.are.same({ "remove", "PvP" }, macroCalls[1])
    assert.are.equal(1, Section.selected())
  end)

  it("CA17.15: en combate no borra el set", function()
    Section.create("Raid")
    macroStatus = "combat"
    Section.delete()
    assert.are.equal(1, #db.sets)
    assert.are.same({ "Elixira: macros can't be changed in combat." }, api.__printed)
  end)

  it("CA17.13: construye la sección sin errores y pinta el set", function()
    Section.create("Raid")
    Section.addItem(flask.id)
    local content = api.CreateFrame("Frame")
    Section.build(content)
    Section.render()
    assert.is_truthy(content.place)
  end)
end)
