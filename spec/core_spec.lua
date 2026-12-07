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
    UnitName = function() return "Jaina" end,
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

  it("CA20.11: la sección Resistencias se abre con el addon completo sin errores", function()
    local _, _, api = loadWithCharacter({
      InCombatLockdown = function() return false end,
      C_Item = { GetItemIconByID = function() return 1 end },
      UIParent = {},
      UISpecialFrames = {},
    })
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("")
    local nav
    for _, frame in ipairs(api.__frames) do
      nav = frame.role == "section:resistances" and frame or nav
    end
    assert.truthy(nav)
    assert.has_no.errors(function()
      nav.scripts.OnClick(nav)
    end)
  end)

  it("RF8: cuando el cliente carga el nombre de un objeto, vuelve a pintar el panel abierto", function()
    local pending, timers = {}, {}
    local ns, _, api = loadWithCharacter({
      InCombatLockdown = function() return false end,
      C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end, NewTicker = function() end },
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
      C_Timer = {
        After = function(delay, callback) timers[#timers + 1] = { delay = delay, run = callback } end,
        NewTicker = function() end,
      },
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
      C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end, NewTicker = function() end },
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

  it("CA12.4: registra la entrada en combate y cierra el panel", function()
    local ns, _, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    local hidden = 0
    ns.Panel.hide = function()
      hidden = hidden + 1
    end
    assert.is_true(api.__events.PLAYER_REGEN_DISABLED)
    api.__fire("PLAYER_REGEN_DISABLED")
    assert.are.equal(1, hidden)
  end)

  it("CA11.2: al subir de nivel repinta al momento y otra vez un momento después", function()
    local ns, _, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    local refreshes = 0
    ns.Panel.refresh = function()
      refreshes = refreshes + 1
    end
    api.__fire("PLAYER_LEVEL_UP", 21)
    assert.are.equal(1, refreshes)
    assert.are.equal(1, #api.__timers)
    api.__timers[1].run()
    assert.are.equal(2, refreshes)
  end)

  it("CA13.5: /elx warn cambia el umbral, rechaza valores fuera de rango y off lo desactiva", function()
    local _, env, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    api.SlashCmdList.ELIXIRA("warn 10")
    assert.are.same({ enabled = true, seconds = 10 }, env.ElixiraDB.expiry)
    api.SlashCmdList.ELIXIRA("warn 90")
    assert.are.equal(10, env.ElixiraDB.expiry.seconds)
    assert.are.equal("Elixira: pick between 5 and 60 seconds.", api.__printed[2])
    api.SlashCmdList.ELIXIRA("warn off")
    assert.is_false(env.ElixiraDB.expiry.enabled)
  end)

  it("CA13.4: cada segundo revisa los efectos y avisa una vez como aviso de banda, con icono y sonido", function()
    local shown, sounds = {}, {}
    local warningFrame = {}
    local _, _, api = loadWithCharacter({
      GetTime = function() return 0 end,
      C_UnitAuras = { GetBuffDataByIndex = function() return nil end },
      GetWeaponEnchantInfo = function() return true, 9500 end,
      GetInventoryItemTexture = function() return 135225 end,
      RaidWarningFrame = warningFrame,
      RaidNotice_AddMessage = function(frame, text) shown[#shown + 1] = frame == warningFrame and text end,
      SOUNDKIT = { RAID_WARNING = 8959 },
      PlaySound = function(sound) sounds[#sounds + 1] = sound end,
    })
    api.__fire("ADDON_LOADED", "Elixira")
    local ticker = assert(api.__tickers[1])
    assert.are.equal(1, ticker.seconds)
    ticker.run()
    ticker.run()
    local text = "|T135225:20:20|t Elixira: Main hand enhancement expires in 10 s"
    assert.are.same({ text }, api.__printed)
    assert.are.same({ text }, shown)
    assert.are.same({ 8959 }, sounds)
  end)

  it("CA13.8: en combate avisa de un buff leído antes de entrar, aunque las auras sean secretas", function()
    local now, inCombat = 1000, false
    local shown = {}
    local warningFrame = {}
    local _, _, api = loadWithCharacter({
      GetTime = function() return now end,
      InCombatLockdown = function() return inCombat end,
      C_Secrets = {
        ShouldAurasBeSecret = function() return inCombat end,
        ShouldUnitAuraIndexBeSecret = function() return inCombat end,
      },
      C_UnitAuras = {
        GetBuffDataByIndex = function(_, index)
          if inCombat then
            error("Auras cannot be accessed when secret while tainted by 'Elixira'")
          end
          local aura = { spellId = 2367, name = "Lesser Strength", icon = 134830, expirationTime = 1060 }
          return index == 1 and aura or nil
        end,
      },
      GetWeaponEnchantInfo = function() return false end,
      RaidWarningFrame = warningFrame,
      RaidNotice_AddMessage = function(_, text) shown[#shown + 1] = text end,
    })
    api.__fire("ADDON_LOADED", "Elixira")
    api.__tickers[1].run()
    inCombat = true
    api.__fire("PLAYER_REGEN_DISABLED")
    now = 1045
    api.__tickers[1].run()
    assert.are.same({ "|T134830:20:20|t Elixira: Lesser Strength expires in 15 s" }, shown)
  end)

  it("CA13.9: al morir olvida los buffs recordados", function()
    local ns, _, api = loadWithCharacter()
    api.__fire("ADDON_LOADED", "Elixira")
    local forgotten = 0
    ns.Auras.forgetBuffs = function()
      forgotten = forgotten + 1
    end
    assert.is_true(api.__events.PLAYER_DEAD)
    api.__fire("PLAYER_DEAD")
    assert.are.equal(1, forgotten)
  end)

  it("CA13.4: sin marco de avisos de banda usa el de errores en pantalla", function()
    local shown = {}
    local _, _, api = loadWithCharacter({
      GetTime = function() return 0 end,
      C_UnitAuras = { GetBuffDataByIndex = function() return nil end },
      GetWeaponEnchantInfo = function() return true, 9500 end,
      GetInventoryItemTexture = function() return nil end,
      UIErrorsFrame = { AddMessage = function(_, text) shown[#shown + 1] = text end },
    })
    api.__fire("ADDON_LOADED", "Elixira")
    api.__tickers[1].run()
    assert.are.same({ "Elixira: Main hand enhancement expires in 10 s" }, shown)
  end)

  it("CA13.5: con el aviso desactivado no revisa los efectos", function()
    local _, env, api = loadWithCharacter({
      GetTime = function() return 0 end,
      C_UnitAuras = { GetBuffDataByIndex = function() return nil end },
      GetWeaponEnchantInfo = function() return true, 9500 end,
    })
    api.__fire("ADDON_LOADED", "Elixira")
    env.ElixiraDB.expiry.enabled = false
    api.__tickers[1].run()
    assert.are.same({}, api.__printed)
  end)

  it("CA19.12 y CA19.17: avisa en el chat de una versión más nueva recibida por hermandad", function()
    local _, env, api = loadWithCharacter({
      C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "v0.2.3" or nil end },
      C_ChatInfo = { RegisterAddonMessagePrefix = function() return 0 end, SendAddonMessage = function() return 0 end },
      IsInGuild = function() return true end,
      IsInGroup = function() return false end,
      IsInRaid = function() return false end,
      GetTime = function() return 0 end,
    })
    api.__fire("ADDON_LOADED", "Elixira")
    assert.is_true(api.__events.CHAT_MSG_ADDON)
    assert.is_true(api.__events.GROUP_ROSTER_UPDATE)
    api.__fire("CHAT_MSG_ADDON", "Elixira", "VER:0.3.0", "GUILD", "Otro-Reino")
    assert.truthy(api.__printed[#api.__printed]:find("0.3.0", 1, true))
    assert.are.equal("0.3.0", env.ElixiraDB.updates.latest)
    local printed = #api.__printed
    env.SlashCmdList.ELIXIRA("version")
    assert.are.equal("Elixira 0.2.3.", api.__printed[printed + 1])
  end)
end)
