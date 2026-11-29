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

  describe("aviso de subasta", function()
    local DUROTAR, ORGRIMMAR, GADGETZAN = 1411, 1454, 1446

    ---Carga el addon con un mapa y una hora controlables y las bolsas vacías.
    ---@param state table Campos mapId, now y combat; se leen en cada llamada.
    ---@return table ns
    ---@return table env
    ---@return table api
    local function loadInCity(state)
      local ns, env, api = loadWithCharacter({
        C_Map = { GetBestMapForUnit = function() return state.mapId end },
        C_Timer = { After = function(_, callback) callback() end },
        C_Item = { GetItemIconByID = function() return 1 end },
        UIParent = {},
        UISpecialFrames = {},
        InCombatLockdown = function() return state.combat == true end,
        time = function() return state.now end,
      })
      api.__fire("ADDON_LOADED", "Elixira")
      return ns, env, api
    end

    it("AR1: avisa al llegar a una capital y no otra vez dentro de la misma ciudad", function()
      local state = { mapId = DUROTAR, now = 100000 }
      local ns, _, api = loadInCity(state)
      api.__fire("PLAYER_ENTERING_WORLD")
      assert.is_nil(ns.AuctionPrompt.mode())
      state.mapId = ORGRIMMAR
      api.__fire("ZONE_CHANGED_NEW_AREA")
      assert.are.equal("reminder", ns.AuctionPrompt.mode())
      ns.AuctionPrompt.hide()
      state.now = state.now + 3600
      api.__fire("ZONE_CHANGED_NEW_AREA")
      assert.is_nil(ns.AuctionPrompt.mode())
    end)

    it("AR4: no avisa dos veces en 30 minutos ni en combate", function()
      local state = { mapId = ORGRIMMAR, now = 100000 }
      local ns, _, api = loadInCity(state)
      api.__fire("PLAYER_ENTERING_WORLD")
      assert.are.equal("reminder", ns.AuctionPrompt.mode())
      ns.AuctionPrompt.hide()
      state.mapId = DUROTAR
      api.__fire("ZONE_CHANGED_NEW_AREA")
      state.mapId, state.now = ORGRIMMAR, state.now + 60
      api.__fire("ZONE_CHANGED_NEW_AREA")
      assert.is_nil(ns.AuctionPrompt.mode())
      state.mapId = DUROTAR
      api.__fire("ZONE_CHANGED_NEW_AREA")
      state.mapId, state.now, state.combat = ORGRIMMAR, state.now + 3600, true
      api.__fire("ZONE_CHANGED_NEW_AREA")
      assert.is_nil(ns.AuctionPrompt.mode())
    end)

    it("AR7: con el aviso desactivado no avisa", function()
      local state = { mapId = ORGRIMMAR, now = 100000 }
      local ns, env, api = loadInCity(state)
      env.ElixiraDB.auction.enabled = false
      api.__fire("PLAYER_ENTERING_WORLD")
      assert.is_nil(ns.AuctionPrompt.mode())
    end)

    it("AR2, AR5, AR6: aprende el mapa de la subasta y al cerrarla pregunta qué no encontró", function()
      local state = { mapId = GADGETZAN, now = 100000 }
      local ns, env, api = loadInCity(state)
      api.__fire("PLAYER_ENTERING_WORLD")
      assert.is_nil(ns.AuctionPrompt.mode())
      api.__fire("AUCTION_HOUSE_SHOW")
      assert.is_true(env.ElixiraDB.auction.maps[GADGETZAN])
      state.mapId = DUROTAR
      api.__fire("ZONE_CHANGED_NEW_AREA")
      state.mapId = ORGRIMMAR
      api.__fire("ZONE_CHANGED_NEW_AREA")
      api.__fire("AUCTION_HOUSE_SHOW")
      assert.is_nil(ns.AuctionPrompt.mode())
      api.__fire("AUCTION_HOUSE_CLOSED")
      assert.are.equal("followUp", ns.AuctionPrompt.mode())
      for _, frame in ipairs(api.__frames) do
        if frame.role == "snooze" then
          frame.scripts.OnClick()
        end
      end
      local count = 0
      for _, untilTime in pairs(env.ElixiraDB.auction.snoozed) do
        assert.are.equal(state.now + 86400, untilTime)
        count = count + 1
      end
      assert.is_true(count > 0)
      api.__fire("AUCTION_HOUSE_SHOW")
      api.__fire("AUCTION_HOUSE_CLOSED")
      assert.is_nil(ns.AuctionPrompt.mode())
    end)

    it("AR5: tras Omitir no pregunta al cerrar la subasta", function()
      local state = { mapId = ORGRIMMAR, now = 100000 }
      local ns, _, api = loadInCity(state)
      api.__fire("PLAYER_ENTERING_WORLD")
      for _, frame in ipairs(api.__frames) do
        if frame.role == "skip" then
          frame.scripts.OnClick()
        end
      end
      api.__fire("AUCTION_HOUSE_SHOW")
      api.__fire("AUCTION_HOUSE_CLOSED")
      assert.is_nil(ns.AuctionPrompt.mode())
    end)
  end)
end)
