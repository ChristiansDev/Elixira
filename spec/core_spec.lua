local loader = require("spec.support.loader")

---Carga el addon completo con un personaje de nivel 20 y sin talentos.
---@param overrides table|nil
---@return table ns
---@return table env
---@return table api
local function loadWithCharacter(overrides)
  local values = {
    UnitClass = function() return "Mago", "MAGE" end,
    UnitLevel = function() return 20 end,
    UnitFactionGroup = function() return "Horde" end,
    GetNumTalentTabs = function() return 0 end,
    GetNumSkillLines = function() return 0 end,
    GetSpellInfo = function() return nil end,
    C_Container = { GetContainerNumSlots = function() return 0 end },
    Item = {
      CreateFromItemID = function()
        return { IsItemEmpty = function() return true end }
      end,
    },
  }
  for key, value in pairs(overrides or {}) do
    values[key] = value
  end
  local ns, env, _, api = loader.loadAddon(values)
  return ns, env, api
end

describe("Core", function()
  it("al cargar el addon valida ElixiraDB y registra los eventos que invalidan la caché", function()
    local _, env, api = loadWithCharacter({ ElixiraDB = { tooltip = "roto" } })
    api.__fire("ADDON_LOADED", "Elixira")
    assert.is_true(env.ElixiraDB.tooltip)
    for _, event in ipairs({ "PLAYER_LEVEL_UP", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW" }) do
      assert.is_true(api.__events[event], "falta " .. event)
    end
  end)

  it("ignora el ADDON_LOADED de otros addons", function()
    local _, env, api = loadWithCharacter({ ElixiraDB = { tooltip = "roto" } })
    api.__fire("ADDON_LOADED", "OtroAddon")
    assert.are.equal("roto", env.ElixiraDB.tooltip)
  end)

  it("el comando imprime el resumen de recomendaciones", function()
    local _, _, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("")
    assert.truthy(api.__printed[1]:find("Elixira", 1, true))
  end)

  it("RF6: al subir de nivel solo avisa si el jugador lo tiene activado", function()
    local _, env, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    env.ElixiraDB.notifier = false
    api.__fire("PLAYER_LEVEL_UP", 21)
    assert.are.equal(0, #api.__printed)
  end)
end)
