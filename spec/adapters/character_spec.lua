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
  it("CA11.1: lee el nombre y el nivel del personaje", function()
    local api = characterApi({ class = "WARRIOR", level = 24, faction = "Horde", groups = { { 0, 0, 0 } } })
    api.UnitName = function(unit)
      return unit == "player" and "Garrosh" or nil
    end
    local Character = loader.loadFiles(FILES, api).Character
    assert.are.same({ name = "Garrosh", level = 24 }, Character.identity())
  end)

  it("CA11.1: en Forever muestra el nombre con el apellido si el jugador no lo ocultó", function()
    local api = characterApi({ class = "WARRIOR", level = 24, faction = "Horde", groups = { { 0, 0, 0 } } })
    local display = true
    api.UnitName = function() return "El" end
    api.UnitPVPName = function() return "El Apice" end
    api.C_PlayerInfo = { ShouldDisplaySurname = function() return display end }
    local Character = loader.loadFiles(FILES, api).Character
    assert.are.equal("El Apice", Character.identity().name)
    display = false
    assert.are.equal("El", Character.identity().name)
  end)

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

  describe("con el árbol de talentos de C_Traits de WoW Forever", function()
    ---Crea una API simulada sin árboles de Classic y con los talentos en un único árbol de C_Traits.
    ---Los tres árboles de la clase están uno al lado del otro: la posición horizontal dice a cuál pertenece cada nodo.
    ---@param class string
    ---@param nodes table[] Nodos { posX, ranks }.
    ---@param configId number|nil Configuración activa; nil si el cliente aún no la tiene.
    ---@return table api
    local function traitsApi(class, nodes, configId)
      local api = characterApi({ class = class, level = 45, faction = "Horde", groups = { { 0, 0, 0 } } })
      api.GetNumTalentTabs = nil
      api.GetTalentTabInfo = nil
      api.C_ClassTalents = {
        GetActiveConfigID = function()
          return configId
        end,
      }
      api.C_Traits = {
        GetConfigInfo = function(id)
          assert.are.equal(configId, id)
          return { ID = id, treeIDs = { 77 } }
        end,
        GetTreeNodes = function(treeId)
          assert.are.equal(77, treeId)
          local ids = {}
          for index in ipairs(nodes) do
            ids[index] = 1000 + index
          end
          return ids
        end,
        GetNodeInfo = function(_, nodeId)
          local node = nodes[nodeId - 1000]
          return { ID = nodeId, posX = node.posX, posY = 100, ranksPurchased = node.ranks }
        end,
      }
      return api
    end

    local PALADIN_TREE = {
      { posX = 1620, ranks = 0 },
      { posX = 2220, ranks = 5 },
      { posX = 3420, ranks = 0 },
      { posX = 5400, ranks = 0 },
      { posX = 7200, ranks = 0 },
      { posX = 9080, ranks = 2 },
      { posX = 9680, ranks = 14 },
      { posX = 10280, ranks = 12 },
      { posX = 10880, ranks = 6 },
    }

    it("un paladín con la mayoría de puntos en el árbol derecho es Reprensión", function()
      local profile = loader.loadFiles(FILES, traitsApi("PALADIN", PALADIN_TREE, 5)).Character.profile()
      assert.are.equal("retribution", profile.spec)
    end)

    it("reparte los puntos por árbol según la posición del nodo", function()
      local tabs = loader.loadFiles(FILES, traitsApi("PALADIN", PALADIN_TREE, 5)).Character.talentTabs("PALADIN")
      assert.are.same({
        { key = "holy", points = 5 },
        { key = "protection", points = 0 },
        { key = "retribution", points = 34 },
      }, tabs)
    end)

    it("sin configuración activa o sin puntos queda sin detectar", function()
      assert.is_nil(loader.loadFiles(FILES, traitsApi("PALADIN", PALADIN_TREE, nil)).Character.profile().spec)
      local empty = { { posX = 100, ranks = 0 }, { posX = 9000, ranks = 0 } }
      assert.is_nil(loader.loadFiles(FILES, traitsApi("PALADIN", empty, 5)).Character.profile().spec)
    end)

    it("la especialización elegida a mano manda sobre los talentos", function()
      local api = traitsApi("PALADIN", PALADIN_TREE, 5)
      local profile = loader.loadFiles(FILES, api).Character.profile({ forcedSpec = "holy" })
      assert.are.equal("holy", profile.spec)
    end)
  end)
end)
