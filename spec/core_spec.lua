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

  it("carga y registra /elx aunque el cliente no conozca CRAFT_SHOW", function()
    local registered = {}
    local frameMeta = { __index = function() return function() end end }
    local _, env = loadWithCharacter({
      CreateFrame = function()
        local frame = setmetatable({}, frameMeta)
        function frame.RegisterEvent(_, event)
          if event == "CRAFT_SHOW" then
            error('Attempt to register unknown event "CRAFT_SHOW"')
          end
          registered[event] = true
        end
        return frame
      end,
    })
    assert.is_function(env.SlashCmdList.ELIXIRA)
    for _, event in ipairs({ "ADDON_LOADED", "TRADE_SKILL_SHOW", "PLAYER_LEVEL_UP" }) do
      assert.is_true(registered[event], "falta " .. event)
    end
  end)

  it("ignora el ADDON_LOADED de otros addons", function()
    local _, env, api = loadWithCharacter({ ElixiraDB = { tooltip = "roto" } })
    api.__fire("ADDON_LOADED", "OtroAddon")
    assert.are.equal("roto", env.ElixiraDB.tooltip)
  end)

  it("/elx list imprime el resumen de recomendaciones", function()
    local _, _, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("list")
    assert.truthy(api.__printed[1]:find("Elixira", 1, true))
  end)

  it("RF6: al subir de nivel solo avisa si el jugador lo tiene activado", function()
    local _, env, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    env.ElixiraDB.notifier = false
    api.__fire("PLAYER_LEVEL_UP", 21)
    assert.are.equal(0, #api.__printed)
  end)

  it("/elx spec solo acepta especializaciones de la clase y auto vuelve a detectarla", function()
    local _, env, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("spec arms")
    assert.is_nil(env.ElixiraDB.forcedSpec)
    api.SlashCmdList.ELIXIRA("spec frost")
    assert.are.equal("frost", env.ElixiraDB.forcedSpec)
    api.SlashCmdList.ELIXIRA("spec auto")
    assert.is_nil(env.ElixiraDB.forcedSpec)
    assert.are.equal(3, #api.__printed)
  end)

  it("el panel no se abre en combate", function()
    local _, _, api = loadWithCharacter({ InCombatLockdown = function() return true end })
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("")
    assert.are.equal("Elixira: the panel can't open in combat.", api.__printed[1])
  end)

  it("el panel se pinta fuera de combate sin errores", function()
    local _, _, api = loadWithCharacter({
      InCombatLockdown = function() return false end,
      C_Item = { GetItemIconByID = function() return 1 end },
      UIParent = {},
      UISpecialFrames = {},
    })
    api.__fire("ADDON_LOADED", "Elixira")
    assert.has_no.errors(function()
      api.SlashCmdList.ELIXIRA("")
    end)
    assert.are.same({ "ElixiraPanel" }, api.UISpecialFrames)
  end)

  it("RF8: cuando el cliente carga el nombre de un objeto, vuelve a pintar el panel abierto", function()
    local pending, timers = {}, {}
    local ns, _, api = loadWithCharacter({
      InCombatLockdown = function() return false end,
      C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end },
      C_Item = { GetItemIconByID = function() return 1 end },
      UIParent = {},
      UISpecialFrames = {},
      Item = {
        CreateFromItemID = function()
          return {
            IsItemEmpty = function() return false end,
            ContinueOnItemLoad = function(_, callback) pending[#pending + 1] = callback end,
            GetItemName = function() return "Nombre" end,
            GetItemIcon = function() return 1 end,
            GetItemLink = function() return "link" end,
          }
        end,
      },
    })
    api.__fire("ADDON_LOADED", "Elixira")
    local refreshes = 0
    local refresh = ns.Panel.refresh
    ns.Panel.refresh = function(rows)
      refreshes = refreshes + 1
      refresh(rows)
    end
    api.SlashCmdList.ELIXIRA("")
    assert.is_true(#pending > 0)
    pending[1]()
    assert.are.equal(0, refreshes)
    timers[1]()
    assert.are.equal(1, refreshes)
  end)

  it("al cambiar de especialización repinta al momento y otra vez cuando el cliente aplica los talentos", function()
    local timers = {}
    local ns, _, api = loadWithCharacter({
      C_Timer = { After = function(delay, callback) timers[#timers + 1] = { delay = delay, run = callback } end },
    })
    api.__fire("ADDON_LOADED", "Elixira")
    local refreshes = 0
    ns.Panel.refresh = function()
      refreshes = refreshes + 1
    end
    for _, event in ipairs({ "ACTIVE_COMBAT_CONFIG_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" }) do
      assert.is_true(api.__events[event], "falta " .. event)
    end
    api.__fire("ACTIVE_COMBAT_CONFIG_CHANGED")
    assert.are.equal(1, refreshes)
    assert.are.equal(1, #timers)
    assert.is_true(timers[1].delay > 0)
    timers[1].run()
    assert.are.equal(2, refreshes)
  end)

  it("RF8: con objetos ya cargados en el cliente no repinta en bucle y junta los repintados en uno", function()
    local timers = {}
    local ns, _, api = loadWithCharacter({
      InCombatLockdown = function() return false end,
      C_Item = { GetItemIconByID = function() return 1 end },
      C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end },
      UIParent = {},
      UISpecialFrames = {},
      Item = {
        CreateFromItemID = function(_, id)
          return {
            IsItemEmpty = function() return false end,
            ContinueOnItemLoad = function(_, callback) callback() end,
            GetItemName = function() return id == 118 and nil or "Nombre" end,
            GetItemIcon = function() return 1 end,
            GetItemLink = function() return "link" end,
          }
        end,
      },
    })
    api.__fire("ADDON_LOADED", "Elixira")
    local refreshes = 0
    local refresh = ns.Panel.refresh
    ns.Panel.refresh = function(rows)
      refreshes = refreshes + 1
      refresh(rows)
    end
    api.SlashCmdList.ELIXIRA("")
    assert.are.equal(0, refreshes)
    assert.are.equal(1, #timers)
    timers[1]()
    assert.are.equal(1, refreshes)
    assert.are.equal(1, #timers)
  end)

  it("RV1/RV5: valida ElixiraVendors al cargar y aprende los vendedores de recetas al abrir su ventana", function()
    local refreshes = 0
    local ns, env, api = loadWithCharacter({
      ElixiraVendors = { vendors = { [7] = "roto" } },
      UnitGUID = function() return "Creature-0-1-0-1-3956-0000AB" end,
      UnitName = function() return "Merchant" end,
      GetMerchantNumItems = function() return 1 end,
      GetMerchantItemID = function() return 3396 end,
    })
    api.__fire("ADDON_LOADED", "Elixira")
    assert.are.same({ version = 1, vendors = {} }, env.ElixiraVendors)
    ns.Panel.refresh = function()
      refreshes = refreshes + 1
    end
    for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
      assert.is_true(api.__events[event], "falta " .. event)
    end
    api.__fire("MERCHANT_SHOW")
    assert.are.same({ [3396] = true }, env.ElixiraVendors.vendors[3956].recipes)
    assert.are.equal(1, refreshes)
    api.__fire("MERCHANT_UPDATE")
    assert.are.equal(1, refreshes)
  end)

  it("RV9: /elx vendors abre el texto de exportación, o avisa si aún no hay vendedores", function()
    local _, env, api = loadWithCharacter({
      UIParent = {},
      UISpecialFrames = {},
      ElixiraVendors = { vendors = { [5] = { name = "Ann", faction = "Horde", recipes = { [3396] = true } } } },
    })
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("vendors")
    assert.are.same({ "ElixiraExport" }, api.UISpecialFrames)
    assert.are.equal(0, #api.__printed)
    env.ElixiraVendors.vendors = {}
    api.SlashCmdList.ELIXIRA("vendors")
    assert.are.equal("Elixira: you haven't seen any recipe vendor yet.", api.__printed[1])
  end)
end)
