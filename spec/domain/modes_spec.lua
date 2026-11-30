local loader = require("spec.support.loader")

describe("Modes", function()
  local ns = loader.loadFiles({ "Domain/Profile.lua", "Domain/Catalog.lua", "Domain/Modes.lua" })
  local Modes = ns.Modes
  local flask = { id = 1, category = "flask", group = "flask" }
  local bandage = { id = 2, category = "bandage" }
  local eat = { id = 3, category = "food", group = "health" }
  local wellFed = { id = 4, category = "food", group = "wellFed" }
  local scroll = { id = 5, category = "scroll", group = "agility" }

  it("lista los cuatro modos en el orden del panel", function()
    assert.are.same({ "all", "leveling", "pvp", "instances" }, Modes.LIST)
  end)

  it("CA10.1: 'all' acepta todo", function()
    for _, item in ipairs({ flask, bandage, eat, wellFed, scroll }) do
      assert.is_true(Modes.includes("all", item))
    end
  end)

  it("CA10.1: subir de nivel deja fuera los frascos", function()
    assert.is_false(Modes.includes("leveling", flask))
    assert.is_true(Modes.includes("leveling", bandage))
    assert.is_true(Modes.includes("leveling", eat))
  end)

  it("CA10.1: JcJ acepta la comida con Bien alimentado pero no la de recuperar", function()
    assert.is_true(Modes.includes("pvp", wellFed))
    assert.is_false(Modes.includes("pvp", eat))
    assert.is_true(Modes.includes("pvp", flask))
  end)

  it("CA10.1: mazmorras y bandas deja fuera las vendas", function()
    assert.is_false(Modes.includes("instances", bandage))
    assert.is_true(Modes.includes("instances", flask))
    assert.is_true(Modes.includes("instances", eat))
  end)

  it("CA14.3: los pergaminos entran en subir de nivel, JcJ y mazmorras", function()
    for _, mode in ipairs({ "leveling", "pvp", "instances" }) do
      assert.is_true(Modes.includes(mode, scroll), mode)
    end
  end)

  it("CA10.2: un modo desconocido se trata como 'all'", function()
    assert.is_true(Modes.includes("raro", bandage))
    assert.is_true(Modes.isValid("pvp"))
    assert.is_false(Modes.isValid("raro"))
    assert.is_false(Modes.isValid(nil))
  end)
end)
