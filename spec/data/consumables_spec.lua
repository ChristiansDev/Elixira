local loader = require("spec.support.loader")

local MIN_LEVEL, MAX_LEVEL, MAX_SKILL = 1, 60, 300

---Indica si todas las claves de la tabla pertenecen al conjunto permitido.
---@param values table|nil
---@param allowed table<string, boolean>
---@return boolean ok
---@return string|nil unknown La primera clave no permitida.
local function keysIn(values, allowed)
  for key in pairs(values or {}) do
    if not allowed[key] then
      return false, tostring(key)
    end
  end
  return true
end

describe("Data/Consumables.lua", function()
  local ns = loader.loadFiles({ "Domain/Profile.lua", "Domain/Catalog.lua", "Data/Consumables.lua" })
  local Catalog, consumables = ns.Catalog, ns.Consumables

  it("es una lista", function()
    assert.is_table(consumables)
  end)

  it("no repite ids y los ordena de menor a mayor", function()
    local previous = 0
    for _, item in ipairs(consumables) do
      assert.is_true(item.id > previous, "id repetido o desordenado: " .. tostring(item.id))
      previous = item.id
    end
  end)

  it("cada consumible tiene categoría válida, nivel entre 1 y 60 y efectos conocidos", function()
    for _, item in ipairs(consumables) do
      local label = "id " .. tostring(item.id)
      assert.is_true(Catalog.CATEGORIES[item.category] == true, label .. ": categoría " .. tostring(item.category))
      assert.is_true(item.minLevel >= MIN_LEVEL and item.minLevel <= MAX_LEVEL, label .. ": nivel")
      assert.is_true(item.effects ~= nil or item.restore ~= nil, label .. ": sin efectos ni recuperación")
      local ok, unknown = keysIn(item.effects, Catalog.STATS)
      assert.is_true(ok, label .. ": estadística desconocida " .. tostring(unknown))
      ok, unknown = keysIn(item.restore, Catalog.RESTORES)
      assert.is_true(ok, label .. ": recuperación desconocida " .. tostring(unknown))
      ok, unknown = keysIn(item.classes, Catalog.CLASSES)
      assert.is_true(ok, label .. ": clase desconocida " .. tostring(unknown))
      assert.is_true(item.faction == nil or Catalog.FACTIONS[item.faction] == true, label .. ": facción")
      assert.is_true(item.buff == nil or (type(item.buff) == "number" and item.buff > 0 and item.buff % 1 == 0),
        label .. ": buff")
      local requires = item.requires
      assert.is_true(requires == nil or (type(requires.profession) == "string" and requires.skill >= 1
        and requires.skill <= MAX_SKILL), label .. ": habilidad requerida")
    end
  end)

  it("cada receta tiene profesión, habilidad entre 1 y 300 y materiales con cantidad positiva", function()
    for _, item in ipairs(consumables) do
      for _, craft in ipairs(item.crafts or {}) do
        local label = "id " .. tostring(item.id)
        assert.is_string(craft.profession, label)
        assert.is_true(craft.skill >= 1 and craft.skill <= MAX_SKILL, label .. ": habilidad " .. tostring(craft.skill))
        for _, reagent in ipairs(craft.reagents) do
          assert.is_true(reagent.id > 0 and reagent.count > 0, label .. ": material")
        end
      end
    end
  end)
end)

describe("Data/StatWeights.lua", function()
  local ns = loader.loadFiles({ "Domain/Profile.lua", "Domain/Catalog.lua", "Data/StatWeights.lua" })
  local Catalog, statWeights = ns.Catalog, ns.StatWeights

  it("tiene perfil de subida de nivel para las nueve clases", function()
    for class in pairs(Catalog.CLASSES) do
      assert.is_table(statWeights[class], class)
      assert.is_table(statWeights[class].leveling, class .. ".leveling")
    end
  end)

  it("tiene las tres especializaciones de cada clase", function()
    for class in pairs(Catalog.CLASSES) do
      local specs = 0
      for spec in pairs(statWeights[class]) do
        if spec ~= "leveling" then
          specs = specs + 1
        end
      end
      assert.are.equal(3, specs, class)
    end
  end)

  it("las especializaciones que hacen daño con una escuela de magia valoran el elixir de esa escuela", function()
    local expected = {
      { "PALADIN", "protection", "holyPower" },
      { "PALADIN", "retribution", "holyPower" },
      { "PRIEST", "shadow", "shadowPower" },
      { "SHAMAN", "elemental", "naturePower" },
      { "MAGE", "arcane", "arcanePower" },
      { "MAGE", "fire", "firePower" },
      { "MAGE", "frost", "frostPower" },
      { "WARLOCK", "affliction", "shadowPower" },
      { "WARLOCK", "demonology", "shadowPower" },
      { "WARLOCK", "destruction", "shadowPower" },
      { "DRUID", "balance", "arcanePower" },
      { "DRUID", "balance", "naturePower" },
    }
    for _, case in ipairs(expected) do
      local class, spec, stat = case[1], case[2], case[3]
      assert.is_true((statWeights[class][spec][stat] or 0) > 0, class .. "." .. spec .. "." .. stat)
    end
    assert.is_nil(statWeights.PALADIN.holy.holyPower)
  end)

  it("los tanques con arma valoran las piedras de afilar y de peso: su daño también genera amenaza", function()
    for _, class in ipairs({ "WARRIOR", "PALADIN" }) do
      assert.is_true((statWeights[class].protection.weaponDamage or 0) > 0, class .. ".protection.weaponDamage")
    end
  end)

  it("solo usa estadísticas conocidas con pesos entre 0 y 1", function()
    for class, specs in pairs(statWeights) do
      for spec, weights in pairs(specs) do
        for stat, weight in pairs(weights) do
          local label = class .. "." .. spec .. "." .. tostring(stat)
          assert.is_true(Catalog.STATS[stat] == true, label)
          assert.is_true(weight >= 0 and weight <= 1, label)
        end
      end
    end
  end)
end)
