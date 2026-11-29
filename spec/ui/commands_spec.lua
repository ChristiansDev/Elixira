local loader = require("spec.support.loader")

describe("Commands.parse", function()
  local Commands

  before_each(function()
    Commands = loader.loadFiles({ "UI/Commands.lua" }).Commands
  end)

  it("sin texto abre o cierra el panel", function()
    assert.are.same({ action = "toggle" }, Commands.parse(""))
    assert.are.same({ action = "toggle" }, Commands.parse("   "))
  end)

  it("reconoce list, config y help sin importar mayúsculas ni espacios", function()
    assert.are.same({ action = "list" }, Commands.parse(" LIST "))
    assert.are.same({ action = "config" }, Commands.parse("config"))
    assert.are.same({ action = "help" }, Commands.parse("help"))
    assert.are.same({ action = "vendors" }, Commands.parse("Vendors"))
  end)

  it("spec acepta una clave alfabética o auto para volver a la detección", function()
    assert.are.same({ action = "spec", spec = "frost" }, Commands.parse("spec Frost"))
    assert.are.same({ action = "spec" }, Commands.parse("spec auto"))
    assert.are.same({ action = "help" }, Commands.parse("spec"))
    assert.are.same({ action = "help" }, Commands.parse("spec fr0st"))
  end)

  it("cualquier otra cosa muestra la ayuda", function()
    assert.are.same({ action = "help" }, Commands.parse("borrar todo"))
  end)
end)
