local loader = require("spec.support.loader")

local FILES = { "Locales/enUS.lua", "Adapters/Auras.lua" }

---Carga el adaptador con buffs y encantamientos de arma simulados en el segundo 1000.
---@param buffs table[] Datos de aura que devuelve GetBuffDataByIndex.
---@param weapon table|nil Valores de GetWeaponEnchantInfo: hasMain, mainMs, hasOff, offMs.
---@param secret table<any, boolean>|nil Valores que el cliente marca como secretos.
---@return table Auras
local function loadAuras(buffs, weapon, secret)
  weapon = weapon or {}
  return loader.loadFiles(FILES, {
    GetLocale = function() return "enUS" end,
    GetTime = function() return 1000 end,
    C_UnitAuras = {
      GetBuffDataByIndex = function(unit, index)
        return unit == "player" and buffs[index] or nil
      end,
    },
    GetWeaponEnchantInfo = function()
      return weapon.hasMain, weapon.mainMs, 0, 0, weapon.hasOff, weapon.offMs, 0, 0
    end,
    issecretvalue = secret and function(value) return secret[value] == true end or nil,
  }).Auras
end

describe("Auras.active", function()
  it("CA13.2: solo devuelve los buffs de consumibles con los segundos que les quedan", function()
    local Auras = loadAuras({
      { spellId = 2367, name = "Lesser Strength", expirationTime = 1020 },
      { spellId = 1459, name = "Arcane Intellect", expirationTime = 2800 },
      { spellId = 5007, name = "Well Fed", expirationTime = 0 },
    })
    assert.are.same({
      { key = "spell:2367", name = "Lesser Strength", remaining = 20 },
      { key = "spell:5007", name = "Well Fed", remaining = 0 },
    }, Auras.active({ [2367] = 2454, [5007] = 3220 }))
  end)

  it("CA13.2: incluye los encantamientos temporales de arma", function()
    local Auras = loadAuras({}, { hasMain = true, mainMs = 12000, hasOff = false })
    assert.are.same({ { key = "weapon:main", name = "Main hand enhancement", remaining = 12 } }, Auras.active({}))
  end)

  it("CA13.6: ignora sin error los valores secretos del cliente", function()
    local buffs = { { spellId = 2367, name = "Lesser Strength", expirationTime = 1020 } }
    local Auras = loadAuras(buffs, nil, { [1020] = true })
    assert.are.same({}, Auras.active({ [2367] = 2454 }))
  end)
end)
