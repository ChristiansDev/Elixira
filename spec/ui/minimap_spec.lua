local loader = require("spec.support.loader")

---Crea LibStub simulado con LibDataBroker y LibDBIcon que guardan lo registrado.
---@return table api
---@return table state Objetos creados y registrados.
local function libsApi()
  local state = {}
  local libs = {
    ["LibDataBroker-1.1"] = {
      NewDataObject = function(_, name, object)
        state.name, state.object = name, object
        return object
      end,
    },
    ["LibDBIcon-1.0"] = {
      Register = function(_, name, object, db)
        state.registered = { name = name, object = object, db = db }
      end,
    },
  }
  local api = {
    LibStub = function(name, silent)
      assert(silent, "LibStub debe llamarse en modo silencioso")
      return libs[name]
    end,
  }
  return api, state
end

describe("Minimap", function()
  local FILES = { "Locales/enUS.lua", "UI/Minimap.lua" }

  it("registra el lanzador y el icono con los ajustes guardados, y el clic abre el panel", function()
    local api, state = libsApi()
    local ns = loader.loadFiles(FILES, api)
    local clicks, db = 0, { hide = false }
    assert.is_true(ns.Minimap.install(db, function() clicks = clicks + 1 end))
    assert.are.equal("Elixira", state.name)
    assert.are.equal("launcher", state.object.type)
    assert.are.equal(db, state.registered.db)
    state.object.OnClick()
    assert.are.equal(1, clicks)
  end)

  it("sin las librerías no falla y avisa que no se instaló", function()
    local ns = loader.loadFiles(FILES, {})
    assert.is_false(ns.Minimap.install({ hide = false }, function() end))
  end)
end)
