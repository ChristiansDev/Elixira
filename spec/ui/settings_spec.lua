local loader = require("spec.support.loader")

describe("Settings.sanitize", function()
  local Settings

  before_each(function()
    Settings = loader.loadFiles({ "Domain/Sets.lua", "Domain/Version.lua", "UI/Settings.lua" }).Settings
  end)

  it("sin datos guardados devuelve los valores por defecto en una tabla nueva", function()
    local first, second = Settings.sanitize(nil), Settings.sanitize("corrupto")
    assert.are.same(Settings.defaults(), first)
    assert.are.same(Settings.defaults(), second)
    first.tooltip = false
    assert.is_true(Settings.sanitize(nil).tooltip)
  end)

  it("CA19.15: limpia el aviso de nuevas versiones", function()
    assert.are.same({ enabled = true }, Settings.sanitize(nil).updates)
    assert.are.same({ enabled = false, latest = "0.3.0" },
      Settings.sanitize({ updates = { enabled = false, latest = "0.3.0" } }).updates)
    assert.are.same({ enabled = true },
      Settings.sanitize({ updates = { enabled = "no", latest = "|cff0000ff9.9.9" } }).updates)
    assert.are.same({ enabled = true }, Settings.sanitize({ updates = "roto" }).updates)
  end)

  it("conserva los ajustes válidos y fija la versión actual", function()
    local db = Settings.sanitize({
      version = 0, tooltip = false, notifier = false, forcedSpec = "frost",
      minimap = { hide = true, minimapPos = 200 },
    })
    assert.are.equal(Settings.VERSION, db.version)
    assert.is_false(db.tooltip)
    assert.is_false(db.notifier)
    assert.are.equal("frost", db.forcedSpec)
    assert.are.same({ hide = true, minimapPos = 200 }, db.minimap)
  end)

  it("reemplaza los valores con tipo o rango incorrecto por los de defecto", function()
    local db = Settings.sanitize({
      tooltip = "sí", notifier = 1, forcedSpec = "frost<script>",
      minimap = { hide = "no", minimapPos = 9000 },
    })
    assert.is_true(db.tooltip)
    assert.is_true(db.notifier)
    assert.is_nil(db.forcedSpec)
    assert.are.same({ hide = false }, db.minimap)
  end)

  it("solo guarda recetas con profesión de texto e ids enteros positivos", function()
    local db = Settings.sanitize({
      recipes = {
        alchemy = { [118] = true, [-1] = true, [2.5] = true, nombre = true, [929] = "sí" },
        [7] = { [118] = true },
        cooking = "roto",
      },
    })
    assert.are.same({ alchemy = { [118] = true } }, db.recipes)
  end)

  it("CA15.6: guarda las categorías plegadas y descarta valores no válidos", function()
    assert.are.same({}, Settings.defaults().collapsed)
    local saved = { collapsed = { potion = true, food = false, [3] = true, ["x<y"] = true } }
    assert.are.same({ potion = true }, Settings.sanitize(saved).collapsed)
    assert.are.same({}, Settings.sanitize({ collapsed = "roto" }).collapsed)
  end)

  it("CA10.3: no guarda modo de juego y descarta el que quedara de versiones anteriores", function()
    assert.is_nil(Settings.defaults().mode)
    assert.is_nil(Settings.sanitize({ mode = "pvp" }).mode)
  end)

  it("CA13.5: el aviso de expiración está activo a 20 s y acepta de 5 a 60 s enteros", function()
    assert.are.same({ enabled = true, seconds = 20 }, Settings.defaults().expiry)
    local saved = Settings.sanitize({ expiry = { enabled = false, seconds = 30 } })
    assert.are.same({ enabled = false, seconds = 30 }, saved.expiry)
    for _, wrong in ipairs({ 4, 61, 7.5, "10" }) do
      assert.are.equal(20, Settings.sanitize({ expiry = { seconds = wrong } }).expiry.seconds)
    end
    assert.are.same({ enabled = true, seconds = 20 }, Settings.sanitize({ expiry = "roto" }).expiry)
    assert.are.equal(5, Settings.expirySeconds(5))
    assert.is_nil(Settings.expirySeconds(90))
  end)
  it("CA17.7: los sets empiezan vacíos y se guardan los válidos", function()
    assert.are.same({}, Settings.defaults().sets)
    local db = Settings.sanitize({ sets = { { name = " Raid ", items = { 13510, 13452 } } } })
    assert.are.same({ { name = "Raid", items = { 13510, 13452 } } }, db.sets)
  end)

  it("CA17.7: descarta sets con nombre no válido o repetido y ids incorrectos", function()
    local db = Settings.sanitize({
      sets = {
        { name = "", items = { 1 } },
        { name = "JcJ", items = { 1, 1, -2, 2.5, "x", 3 } },
        { name = "JcJ", items = { 4 } },
        { name = "Banda", items = "roto" },
        "roto",
      },
    })
    assert.are.same({ { name = "JcJ", items = { 1, 3 } }, { name = "Banda", items = {} } }, db.sets)
  end)

  it("CA17.7: como máximo diez sets de diez objetos", function()
    local sets, items = {}, {}
    for index = 1, 12 do
      sets[index] = { name = "S" .. index, items = {} }
      items[index] = index
    end
    sets[1].items = items
    local db = Settings.sanitize({ sets = sets })
    assert.are.equal(10, #db.sets)
    assert.are.equal(10, #db.sets[1].items)
  end)
end)
