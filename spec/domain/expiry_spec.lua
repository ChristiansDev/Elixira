local loader = require("spec.support.loader")

describe("Expiry.due", function()
  local Expiry = loader.loadFiles({ "Domain/Expiry.lua" }).Expiry

  it("CA13.3: avisa una vez cuando quedan entre 0 y el umbral de segundos", function()
    local warned = {}
    local active = { { key = "spell:1", name = "Elixir", icon = 134830, remaining = 30 } }
    assert.are.same({}, Expiry.due(active, 15, warned))
    active[1].remaining = 14.2
    local due = Expiry.due(active, 15, warned)
    assert.are.equal(1, #due)
    assert.are.equal("Elixir", due[1].name)
    assert.are.equal(15, due[1].seconds)
    assert.are.equal(134830, due[1].icon)
    active[1].remaining = 9
    assert.are.same({}, Expiry.due(active, 15, warned))
  end)

  it("CA13.3: vuelve a avisar si el efecto desaparece o se renueva por encima del umbral", function()
    local warned = {}
    local aura = { key = "spell:1", name = "Elixir", remaining = 5 }
    assert.are.equal(1, #Expiry.due({ aura }, 15, warned))
    assert.are.same({}, Expiry.due({}, 15, warned))
    assert.are.equal(1, #Expiry.due({ aura }, 15, warned))
    aura.remaining = 3600
    Expiry.due({ aura }, 15, warned)
    aura.remaining = 10
    assert.are.equal(1, #Expiry.due({ aura }, 15, warned))
  end)

  it("ignora efectos sin duración", function()
    assert.are.same({}, Expiry.due({ { key = "spell:2", name = "Aura", remaining = 0 } }, 15, {}))
  end)
end)

describe("Expiry.track", function()
  local Expiry = loader.loadFiles({ "Domain/Expiry.lua" }).Expiry

  it("CA13.8: una lectura completa reemplaza lo recordado", function()
    local known = {}
    local fresh = { { key = "spell:1", name = "Elixir", icon = 134830, expires = 1030 } }
    assert.are.same({ { key = "spell:1", name = "Elixir", icon = 134830, remaining = 30 } },
      Expiry.track(known, fresh, true, 1000))
    assert.are.same({}, Expiry.track(known, {}, true, 1010))
  end)

  it("CA13.8: con una lectura incompleta sigue contando los efectos recordados hasta que expiran", function()
    local known = {}
    Expiry.track(known, { { key = "spell:1", name = "Elixir", expires = 1030 } }, true, 1000)
    assert.are.same({ { key = "spell:1", name = "Elixir", remaining = 18 } }, Expiry.track(known, {}, false, 1012))
    assert.are.same({}, Expiry.track(known, {}, false, 1030))
    assert.are.same({}, Expiry.track(known, {}, false, 1031))
  end)

  it("CA13.8: una lectura incompleta suma y actualiza lo que sí pudo leer", function()
    local known = {}
    Expiry.track(known, { { key = "spell:1", name = "Elixir", expires = 1030 } }, true, 1000)
    local fresh = {
      { key = "spell:2", name = "Flask", expires = 1100 },
      { key = "spell:1", name = "Elixir", expires = 1300 },
    }
    assert.are.same({
      { key = "spell:1", name = "Elixir", remaining = 290 },
      { key = "spell:2", name = "Flask", remaining = 90 },
    }, Expiry.track(known, fresh, false, 1010))
  end)

  it("CA13.8: recuerda los efectos sin duración mientras la lectura sea incompleta", function()
    local known = {}
    Expiry.track(known, { { key = "spell:5", name = "Well Fed", expires = 0 } }, true, 1000)
    assert.are.same({ { key = "spell:5", name = "Well Fed", remaining = 0 } }, Expiry.track(known, {}, false, 1500))
  end)
end)
