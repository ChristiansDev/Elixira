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
