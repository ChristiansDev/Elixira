local loader = require("spec.support.loader")

describe("Macros", function()
  local macros, calls, combat, characterCount

  local function load()
    local api = {
      MAX_CHARACTER_MACROS = 18,
      InCombatLockdown = function()
        return combat
      end,
      GetNumMacros = function()
        return 5, characterCount
      end,
      GetMacroIndexByName = function(name)
        return macros[name] or 0
      end,
      CreateMacro = function(name, icon, body, perCharacter)
        calls[#calls + 1] = { "create", name, icon, body, perCharacter }
        macros[name] = 121
        return 121
      end,
      EditMacro = function(index, name, icon, body)
        calls[#calls + 1] = { "edit", index, name, icon, body }
        return index
      end,
      DeleteMacro = function(index)
        calls[#calls + 1] = { "delete", index }
      end,
      PickupMacro = function(index)
        calls[#calls + 1] = { "pickup", index }
      end,
    }
    return loader.loadFiles({ "Domain/Sets.lua", "Adapters/Macros.lua" }, api).Macros
  end

  local set = { name = "Raid", items = { 13510, 13452 } }
  local body = "#showtooltip\n/castsequence reset=combat item:13510, item:13452"

  before_each(function()
    macros, calls, combat, characterCount = {}, {}, false, 3
  end)

  it("CA17.8: crea la macro de personaje si no existe", function()
    assert.are.equal("ok", load().sync(set))
    assert.are.same({ { "create", "ELX Raid", 134400, body, true } }, calls)
  end)

  it("CA17.8: reescribe el cuerpo si la macro ya existe", function()
    macros["ELX Raid"] = 125
    assert.are.equal("ok", load().sync(set))
    assert.are.same({ { "edit", 125, "ELX Raid", nil, body } }, calls)
  end)

  it("CA17.8: en combate no toca nada", function()
    combat = true
    assert.are.equal("combat", load().sync(set))
    assert.are.same({}, calls)
  end)

  it("CA17.8: avisa si no quedan huecos de macro de personaje", function()
    characterCount = 18
    assert.are.equal("full", load().sync(set))
    assert.are.same({}, calls)
  end)

  it("CA17.9: pone la macro en el cursor tras sincronizarla", function()
    assert.are.equal("ok", load().pickup(set))
    assert.are.same({ "pickup", 121 }, calls[2])
  end)

  it("CA17.9: no coge nada si la sincronización falla", function()
    combat = true
    assert.are.equal("combat", load().pickup(set))
    assert.are.same({}, calls)
  end)

  it("CA17.10: borra la macro del set si existe", function()
    macros["ELX Raid"] = 125
    assert.are.equal("ok", load().remove(set))
    assert.are.same({ { "delete", 125 } }, calls)
  end)

  it("CA17.10: no borra en combate", function()
    macros["ELX Raid"] = 125
    combat = true
    assert.are.equal("combat", load().remove(set))
    assert.are.same({}, calls)
  end)

  it("CA17.17: refresh solo reescribe macros que ya existen", function()
    local Macros = load()
    Macros.refresh(set)
    assert.are.same({}, calls)
    macros["ELX Raid"] = 125
    Macros.refresh(set)
    assert.are.same({ { "edit", 125, "ELX Raid", nil, body } }, calls)
  end)
end)
