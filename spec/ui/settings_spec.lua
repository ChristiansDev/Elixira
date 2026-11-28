local loader = require("spec.support.loader")

describe("Settings.sanitize", function()
  local Settings

  before_each(function()
    Settings = loader.loadFiles({ "UI/Settings.lua" }).Settings
  end)

  it("sin datos guardados devuelve los valores por defecto en una tabla nueva", function()
    local first, second = Settings.sanitize(nil), Settings.sanitize("corrupto")
    assert.are.same(Settings.defaults(), first)
    assert.are.same(Settings.defaults(), second)
    first.tooltip = false
    assert.is_true(Settings.sanitize(nil).tooltip)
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
end)
