local loader = require("spec.support.loader")

local FILES = { "Domain/Profile.lua", "Adapters/Professions.lua", "Adapters/Character.lua" }

---Crea una API simulada de un personaje con talentos por grupo.
---@param options table class, level, faction, groups (puntos por árbol y grupo), activeGroup y legacyTalentInfo.
---@return table api
local function characterApi(options)
  return {
    UnitClass = function()
      return "Localized", options.class
    end,
    UnitLevel = function()
      return options.level
    end,
    UnitFactionGroup = function()
      return options.faction
    end,
    GetActiveTalentGroup = options.activeGroup and function()
      return options.activeGroup
    end or nil,
    GetNumTalentTabs = function()
      return 3
    end,
    GetTalentTabInfo = function(tab, _, _, group)
      local points = options.groups[group or 1][tab]
      if options.legacyTalentInfo then
        return "Tab" .. tab, "icon", points, "file"
      end
      return 100 + tab, "Tab" .. tab, "description", "icon", points, "background", 0, true
    end,
    GetNumSkillLines = function()
      return 0
    end,
    GetSpellInfo = function()
      return nil
    end,
  }
end

describe("Character", function()
  it("RF1: un guerrero nivel 24 con 15 puntos en Armas es Guerrero / Armas / 24", function()
    local api = characterApi({ class = "WARRIOR", level = 24, faction = "Horde", groups = { { 15, 0, 0 } } })
    local profile = loader.loadFiles(FILES, api).Character.profile()
    assert.are.equal("WARRIOR", profile.class)
    assert.are.equal("arms", profile.spec)
    assert.are.equal(24, profile.level)
    assert.are.equal("Horde", profile.faction)
  end)

  it("lee los talentos del grupo activo de la especialización dual", function()
    local api = characterApi({
      class = "PRIEST", level = 45, faction = "Alliance", activeGroup = 2, groups = { { 0, 0, 31 }, { 21, 10, 0 } },
    })
    assert.are.equal("discipline", loader.loadFiles(FILES, api).Character.profile().spec)
  end)

  it("acepta la firma antigua de GetTalentTabInfo y talentos repartidos", function()
    local api = characterApi({
      class = "MAGE", level = 40, faction = "Alliance", legacyTalentInfo = true, groups = { { 5, 10, 21 } },
    })
    assert.are.equal("frost", loader.loadFiles(FILES, api).Character.profile().spec)
  end)

  it("usa la especialización elegida a mano", function()
    local api = characterApi({ class = "WARRIOR", level = 40, faction = "Horde", groups = { { 31, 0, 0 } } })
    local profile = loader.loadFiles(FILES, api).Character.profile({ forcedSpec = "protection" })
    assert.are.equal("protection", profile.spec)
  end)

  it("ignora una especialización elegida que no existe para la clase", function()
    local api = characterApi({ class = "WARRIOR", level = 40, faction = "Horde", groups = { { 31, 0, 0 } } })
    local profile = loader.loadFiles(FILES, api).Character.profile({ forcedSpec = "frost" })
    assert.are.equal("arms", profile.spec)
  end)

  it("un personaje neutral (pandaren o similar) no tiene facción de bando", function()
    local api = characterApi({ class = "WARRIOR", level = 5, faction = "Neutral", groups = { { 0, 0, 0 } } })
    local profile = loader.loadFiles(FILES, api).Character.profile()
    assert.is_nil(profile.faction)
    assert.is_nil(profile.spec)
  end)

  it("sin API de árboles de talentos en el cliente no falla y deja la especialización sin detectar", function()
    local api = characterApi({ class = "MAGE", level = 20, faction = "Horde", groups = { { 0, 0, 0 } } })
    api.GetNumTalentTabs = nil
    api.GetTalentTabInfo = nil
    local profile = loader.loadFiles(FILES, api).Character.profile()
    assert.are.equal("MAGE", profile.class)
    assert.is_nil(profile.spec)
  end)

  describe("con la API moderna de especializaciones de WoW Forever", function()
    ---Crea una API simulada sin árboles de Classic y con C_SpecializationInfo.
    ---@param class string
    ---@param index number|nil Especialización activa que devuelve el cliente.
    ---@param count number|nil Especializaciones de la clase.
    ---@return table api
    local function modernApi(class, index, count)
      local api = characterApi({ class = class, level = 20, faction = "Horde", groups = { { 0, 0, 0 } } })
      api.GetNumTalentTabs = nil
      api.GetTalentTabInfo = nil
      api.GetNumSpecializations = function()
        return count or 3
      end
      api.C_SpecializationInfo = {
        GetSpecialization = function()
          return index
        end,
      }
      return api
    end

    it("usa la especialización activa del cliente", function()
      local profile = loader.loadFiles(FILES, modernApi("MAGE", 3)).Character.profile()
      assert.are.equal("frost", profile.spec)
    end)

    it("sin especialización elegida queda sin detectar", function()
      assert.is_nil(loader.loadFiles(FILES, modernApi("MAGE", nil)).Character.profile().spec)
      assert.is_nil(loader.loadFiles(FILES, modernApi("MAGE", 5)).Character.profile().spec)
    end)

    it("con cuatro especializaciones de druida, guardián cuenta como feral", function()
      assert.are.equal("feral", loader.loadFiles(FILES, modernApi("DRUID", 3, 4)).Character.profile().spec)
      assert.are.equal("restoration", loader.loadFiles(FILES, modernApi("DRUID", 4, 4)).Character.profile().spec)
    end)

    it("la especialización elegida a mano manda sobre la del cliente", function()
      local profile = loader.loadFiles(FILES, modernApi("MAGE", 3)).Character.profile({ forcedSpec = "fire" })
      assert.are.equal("fire", profile.spec)
    end)
  end)
end)
