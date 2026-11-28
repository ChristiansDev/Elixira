local loader = require("spec.support.loader")

local FILES = { "Adapters/Professions.lua" }
local SPELL_NAMES = { [2259] = "Alquimia", [2550] = "Cocina", [3273] = "Primeros auxilios" }

---Crea una API simulada con líneas de habilidad y, opcionalmente, una ventana de profesión abierta.
---@param skills table[] Filas { name, isHeader, rank }.
---@param window table|nil { line = nombre, recipes = { { name, type, link } } }
---@return table api
local function professionsApi(skills, window)
  window = window or { recipes = {} }
  return {
    GetSpellInfo = function(id)
      return SPELL_NAMES[id]
    end,
    GetNumSkillLines = function()
      return #skills
    end,
    GetSkillLineInfo = function(index)
      local row = skills[index]
      return row.name, row.isHeader, true, row.rank
    end,
    GetTradeSkillLine = function()
      return window.line, 150, 300
    end,
    GetNumTradeSkills = function()
      return #window.recipes
    end,
    GetTradeSkillInfo = function(index)
      return window.recipes[index].name, window.recipes[index].type
    end,
    GetTradeSkillItemLink = function(index)
      return window.recipes[index].link
    end,
  }
end

describe("Professions", function()
  it("devuelve el nivel de las profesiones conocidas usando sus nombres traducidos", function()
    local api = professionsApi({
      { name = "Profesiones", isHeader = true, rank = 0 },
      { name = "Alquimia", isHeader = false, rank = 150 },
      { name = "Minería", isHeader = false, rank = 90 },
      { name = "Primeros auxilios", isHeader = false, rank = 225 },
    })
    local skills = loader.loadFiles(FILES, api).Professions.skills()
    assert.are.same({ alchemy = 150, firstAid = 225 }, skills)
  end)

  it("guarda los objetos que fabrican las recetas conocidas al abrir la ventana de profesión", function()
    local api = professionsApi({}, {
      line = "Alquimia",
      recipes = {
        { name = "Pociones", type = "header" },
        { name = "Elixir", type = "optimal", link = "|cffffffff|Hitem:2454::::::::24:::::|h[Elixir]|h|r" },
        { name = "Poción", type = "easy", link = "|cffffffff|Hitem:118::::::::24:::::|h[Poción]|h|r" },
        { name = "Sin enlace", type = "trivial" },
      },
    })
    local store = {}
    loader.loadFiles(FILES, api).Professions.scanTradeSkill(store)
    assert.are.same({ alchemy = { [2454] = true, [118] = true } }, store)
  end)

  it("guarda los objetos de la ventana de encantamiento, que usa la API de Craft", function()
    local api = {
      GetSpellInfo = function(id)
        return id == 7411 and "Encantamiento" or nil
      end,
      GetCraftDisplaySkillLine = function()
        return "Encantamiento", 200, 300
      end,
      GetNumCrafts = function()
        return 2
      end,
      GetCraftInfo = function(index)
        return "Receta " .. index, nil, index == 1 and "header" or "optimal"
      end,
      GetCraftItemLink = function(index)
        return index == 2 and "|Hitem:20744::::|h[Aceite]|h" or nil
      end,
    }
    local store = {}
    loader.loadFiles(FILES, api).Professions.scanCraft(store)
    assert.are.same({ enchanting = { [20744] = true } }, store)
  end)

  it("no guarda nada si la ventana es de una profesión que no interesa", function()
    local recipes = { { name = "x", type = "easy", link = "|Hitem:1|h" } }
    local api = professionsApi({}, { line = "Peletería", recipes = recipes })
    local store = {}
    loader.loadFiles(FILES, api).Professions.scanTradeSkill(store)
    assert.are.same({}, store)
  end)

  it("traduce el nombre de una profesión con el cliente, o deja la clave si no lo conoce", function()
    local Professions = loader.loadFiles(FILES, professionsApi({})).Professions
    assert.are.equal("Alquimia", Professions.localizedName("alchemy"))
    assert.are.equal("blacksmithing", Professions.localizedName("blacksmithing"))
    assert.are.equal("mining", Professions.localizedName("mining"))
  end)

  it("usa C_Spell.GetSpellName cuando el cliente no tiene GetSpellInfo", function()
    local api = professionsApi({ { name = "Alquimia", isHeader = false, rank = 150 } })
    api.GetSpellInfo = nil
    api.C_Spell = {
      GetSpellName = function(id)
        return SPELL_NAMES[id]
      end,
    }
    local Professions = loader.loadFiles(FILES, api).Professions
    assert.are.same({ alchemy = 150 }, Professions.skills())
    assert.are.equal("Cocina", Professions.localizedName("cooking"))
  end)

  it("sin API de habilidades ni de ventana de profesión no falla y no lee nada", function()
    local api = professionsApi({})
    for _, name in ipairs({ "GetNumSkillLines", "GetSkillLineInfo", "GetTradeSkillLine", "GetNumTradeSkills" }) do
      api[name] = nil
    end
    local Professions = loader.loadFiles(FILES, api).Professions
    local store = {}
    assert.are.same({}, Professions.skills())
    Professions.scanTradeSkill(store)
    Professions.scanCraft(store)
    assert.are.same({}, store)
  end)

  describe("con la API moderna de WoW Forever", function()
    ---Crea una API simulada sin las funciones de Classic y con GetProfessions y C_TradeSkillUI.
    ---@param professions table[] Filas { skillLine, rank } en el orden de GetProfessions, con huecos nil.
    ---@param window table|nil { professionID, ready, linked, recipes = { { id, learned, itemId } } }
    ---@return table api
    local function modernApi(professions, window)
      window = window or { recipes = {} }
      local api = {
        C_Spell = {
          GetSpellName = function(id)
            return SPELL_NAMES[id]
          end,
        },
        GetProfessions = function()
          return 1, nil, nil, 2, 3
        end,
        GetProfessionInfo = function(index)
          local row = professions[index]
          return "Nombre", "icono", row.rank, 300, 10, 0, row.skillLine
        end,
        C_TradeSkillUI = {
          IsTradeSkillReady = function()
            return window.ready ~= false
          end,
          IsTradeSkillLinked = function()
            return window.linked == true
          end,
          GetBaseProfessionInfo = function()
            return { professionID = window.professionID }
          end,
          GetAllRecipeIDs = function()
            local ids = {}
            for _, recipe in ipairs(window.recipes) do
              ids[#ids + 1] = recipe.id
            end
            return ids
          end,
          GetRecipeInfo = function(id)
            for _, recipe in ipairs(window.recipes) do
              if recipe.id == id then
                return { recipeID = id, learned = recipe.learned }
              end
            end
          end,
          GetRecipeSchematic = function(id)
            for _, recipe in ipairs(window.recipes) do
              if recipe.id == id then
                return { recipeID = id, outputItemID = recipe.itemId }
              end
            end
          end,
        },
      }
      return api
    end

    it("lee el nivel de las profesiones por su línea de habilidad, sin depender del idioma", function()
      local api = modernApi({
        { skillLine = 171, rank = 150 },
        { skillLine = 186, rank = 90 },
        { skillLine = 185, rank = 75 },
      })
      local skills = loader.loadFiles(FILES, api).Professions.skills()
      assert.are.same({ alchemy = 150, cooking = 75 }, skills)
    end)

    it("reconoce las líneas de habilidad propias de Forever, como Primeros auxilios 2942", function()
      local api = modernApi({
        { skillLine = 2937, rank = 150 },
        { skillLine = 2942, rank = 40 },
        { skillLine = 2939, rank = 75 },
      })
      local skills = loader.loadFiles(FILES, api).Professions.skills()
      assert.are.same({ alchemy = 150, firstAid = 40, cooking = 75 }, skills)
    end)

    it("guarda solo las recetas aprendidas de la ventana de profesión abierta", function()
      local api = modernApi({}, {
        professionID = 171,
        recipes = {
          { id = 2330, learned = true, itemId = 118 },
          { id = 3170, learned = false, itemId = 3382 },
          { id = 2331, learned = true, itemId = nil },
        },
      })
      local store = {}
      loader.loadFiles(FILES, api).Professions.scanTradeSkill(store)
      assert.are.same({ alchemy = { [118] = true } }, store)
    end)

    it("no guarda nada si la ventana no está lista o es de otro jugador", function()
      local recipes = { { id = 2330, learned = true, itemId = 118 } }
      for _, window in ipairs({
        { professionID = 171, ready = false, recipes = recipes },
        { professionID = 171, linked = true, recipes = recipes },
        { professionID = 186, recipes = recipes },
      }) do
        local store = {}
        loader.loadFiles(FILES, modernApi({}, window)).Professions.scanTradeSkill(store)
        assert.are.same({}, store)
      end
    end)
  end)
end)
