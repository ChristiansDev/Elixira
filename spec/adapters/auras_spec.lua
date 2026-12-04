local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Domain/Expiry.lua", "Adapters/Secrets.lua", "Adapters/Auras.lua" }

---Carga el adaptador con buffs y encantamientos de arma simulados en el segundo 1000.
---@param buffs table[] Datos de aura que devuelve GetBuffDataByIndex.
---@param weapon table|nil Valores de GetWeaponEnchantInfo: hasMain, mainMs, hasOff, offMs.
---@param secret table<any, boolean>|nil Valores que el cliente marca como secretos.
---@param options table|nil secrets: tabla C_Secrets simulada; now: función que da la hora de GetTime.
---@return table Auras
local function loadAuras(buffs, weapon, secret, options)
  weapon = weapon or {}
  options = options or {}
  return loader.loadFiles(FILES, {
    GetLocale = function() return "enUS" end,
    GetTime = function() return options.now and options.now() or 1000 end,
    C_UnitAuras = {
      GetBuffDataByIndex = function(unit, index)
        if buffs[index] and buffs[index].secret then
          error("Auras cannot be accessed when secret while tainted by 'Elixira'")
        end
        return unit == "player" and buffs[index] or nil
      end,
    },
    GetWeaponEnchantInfo = function()
      return weapon.hasMain, weapon.mainMs, 0, 0, weapon.hasOff, weapon.offMs, 0, 0
    end,
    GetInventoryItemTexture = function(unit, slot)
      return unit == "player" and slot == 16 and 135225 or nil
    end,
    issecretvalue = secret and function(value) return secret[value] == true end or nil,
    C_Secrets = options.secrets,
  }).Auras
end

describe("Auras.active", function()
  it("CA13.2: solo devuelve los buffs de consumibles con los segundos que les quedan", function()
    local Auras = loadAuras({
      { spellId = 2367, name = "Lesser Strength", icon = 134830, expirationTime = 1020 },
      { spellId = 1459, name = "Arcane Intellect", expirationTime = 2800 },
      { spellId = 5007, name = "Well Fed", expirationTime = 0 },
    })
    assert.are.same({
      { key = "spell:2367", name = "Lesser Strength", icon = 134830, remaining = 20 },
      { key = "spell:5007", name = "Well Fed", remaining = 0 },
    }, Auras.active({ [2367] = 2454, [5007] = 3220 }))
  end)

  it("CA13.2: incluye los encantamientos temporales de arma", function()
    local Auras = loadAuras({}, { hasMain = true, mainMs = 12000, hasOff = false })
    local expected = { { key = "weapon:main", name = "Main hand enhancement", icon = 135225, remaining = 12 } }
    assert.are.same(expected, Auras.active({}))
  end)

  it("CA13.6: ignora sin error los valores secretos del cliente", function()
    local buffs = { { spellId = 2367, name = "Lesser Strength", expirationTime = 1020 } }
    local Auras = loadAuras(buffs, nil, { [1020] = true })
    assert.are.same({}, Auras.active({ [2367] = 2454 }))
  end)

  it("CA13.6: no pide al cliente un aura secreta, porque fallaría", function()
    local buffs = {
      { secret = true },
      { spellId = 2367, name = "Lesser Strength", expirationTime = 1020 },
    }
    local Auras = loadAuras(buffs, nil, nil, {
      secrets = {
        ShouldAurasBeSecret = function() return false end,
        ShouldUnitAuraIndexBeSecret = function(unit, index) return unit == "player" and index == 1 end,
      },
    })
    local expected = { { key = "spell:2367", name = "Lesser Strength", remaining = 20 } }
    assert.are.same(expected, Auras.active({ [2367] = 2454 }))
  end)

  it("CA13.6: con todas las auras secretas solo lee las armas", function()
    local Auras = loadAuras({ { secret = true } }, { hasMain = true, mainMs = 12000 }, nil, {
      secrets = {
        ShouldAurasBeSecret = function() return true end,
        ShouldUnitAuraIndexBeSecret = function() return true end,
      },
    })
    local expected = { { key = "weapon:main", name = "Main hand enhancement", icon = 135225, remaining = 12 } }
    assert.are.same(expected, Auras.active({}))
  end)

  it("CA13.8: en combate, con las auras secretas, sigue contando los buffs leídos antes", function()
    local now, inCombat = 1000, false
    local buffs = { { spellId = 2367, name = "Lesser Strength", icon = 134830, expirationTime = 1030 } }
    local Auras = loadAuras(buffs, nil, nil, {
      now = function() return now end,
      secrets = {
        ShouldAurasBeSecret = function() return inCombat end,
        ShouldUnitAuraIndexBeSecret = function() return inCombat end,
      },
    })
    Auras.active({ [2367] = 2454 })
    now, inCombat = 1012, true
    local expected = { { key = "spell:2367", name = "Lesser Strength", icon = 134830, remaining = 18 } }
    assert.are.same(expected, Auras.active({ [2367] = 2454 }))
  end)

  it("CA13.8: con el arma secreta sigue contando el encantamiento leído antes", function()
    local now, secret = 1000, {}
    local Auras = loadAuras({}, { hasMain = true, mainMs = 30000 }, secret, { now = function() return now end })
    Auras.active({})
    now, secret[30000] = 1010, true
    local expected = { { key = "weapon:main", name = "Main hand enhancement", icon = 135225, remaining = 20 } }
    assert.are.same(expected, Auras.active({}))
  end)

  it("CA13.9: al morir olvida los buffs recordados pero no las armas", function()
    local inCombat = false
    local Auras = loadAuras({ { spellId = 2367, name = "Lesser Strength", expirationTime = 1030 } },
      { hasMain = true, mainMs = 30000 }, nil, {
        secrets = {
          ShouldAurasBeSecret = function() return inCombat end,
          ShouldUnitAuraIndexBeSecret = function() return inCombat end,
        },
      })
    Auras.active({ [2367] = 2454 })
    inCombat = true
    Auras.forgetBuffs()
    local expected = { { key = "weapon:main", name = "Main hand enhancement", icon = 135225, remaining = 30 } }
    assert.are.same(expected, Auras.active({ [2367] = 2454 }))
  end)
end)
