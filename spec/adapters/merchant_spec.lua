local loader = require("spec.support.loader")

---Crea una API de mercader simulada.
---@param overrides table|nil
---@return table
local function merchantApi(overrides)
  local api = {
    UnitGUID = function(unit)
      return unit == "npc" and "Creature-0-4372-0-1-3956-00001A2B3C" or nil
    end,
    UnitName = function() return "Merchant" end,
    UnitFactionGroup = function() return "Horde" end,
    GetMerchantNumItems = function() return 3 end,
    GetMerchantItemID = function(index) return ({ 3396, nil, 2678 })[index] end,
    GetMerchantItemLink = function(index) return index == 2 and "|Hitem:6211::::|h[Recipe]|h" or nil end,
    C_Map = {
      GetBestMapForUnit = function() return 1411 end,
      GetPlayerMapPosition = function()
        return { GetXY = function() return 0.50567, 0.40149 end }
      end,
      GetMapInfo = function(mapId) return mapId == 1411 and { name = "Durotar" } or nil end,
    },
  }
  for key, value in pairs(overrides or {}) do
    api[key] = value
  end
  return api
end

describe("Merchant", function()
  it("RV1: lee el PNJ, su facción, la posición del jugador y lo que vende", function()
    local Merchant = loader.loadFiles({ "Adapters/Merchant.lua" }, merchantApi()).Merchant
    assert.are.same({
      npcId = 3956, name = "Merchant", faction = "Horde", mapId = 1411, x = 50.6, y = 40.1,
      items = { 3396, 6211, 2678 },
    }, Merchant.sighting())
  end)

  it("RV3: ignora la ventana si no es de un PNJ", function()
    local api = merchantApi({ UnitGUID = function() return "Player-4372-0ABCDEF" end })
    assert.is_nil(loader.loadFiles({ "Adapters/Merchant.lua" }, api).Merchant.sighting())
  end)

  it("un PNJ sin facción es neutral y sin posición no guarda coordenadas", function()
    local api = merchantApi({
      UnitFactionGroup = function() return nil end,
      C_Map = { GetBestMapForUnit = function() return nil end },
    })
    local sighting = loader.loadFiles({ "Adapters/Merchant.lua" }, api).Merchant.sighting()
    assert.are.same({ "Neutral" }, { sighting.faction, sighting.mapId, sighting.x, sighting.y })
  end)

  it("devuelve el nombre traducido de la zona", function()
    local Merchant = loader.loadFiles({ "Adapters/Merchant.lua" }, merchantApi()).Merchant
    assert.are.equal("Durotar", Merchant.zoneName(1411))
    assert.is_nil(Merchant.zoneName(9999))
  end)
end)
