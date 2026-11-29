local loader = require("spec.support.loader")

local NOW = 1000000
local STORMWIND, ORGRIMMAR, ELWYNN, GADGETZAN = 1453, 1454, 1429, 1446

---Crea una recomendación de prueba para un slot.
---@param slot string
---@param id number
---@return table
local function rec(slot, id)
  return { slot = slot, item = { id = id }, score = 1 }
end

describe("AuctionReminder", function()
  local AuctionReminder

  before_each(function()
    AuctionReminder = loader.loadFiles({ "Domain/AuctionReminder.lua" }).AuctionReminder
  end)

  describe("isAuctionMap", function()
    it("AR2: reconoce las capitales de la facción del jugador y no las de la otra", function()
      assert.is_true(AuctionReminder.isAuctionMap(STORMWIND, "Alliance", {}))
      assert.is_false(AuctionReminder.isAuctionMap(ORGRIMMAR, "Alliance", {}))
      assert.is_true(AuctionReminder.isAuctionMap(ORGRIMMAR, "Horde", {}))
      assert.is_false(AuctionReminder.isAuctionMap(ELWYNN, "Horde", {}))
    end)

    it("AR2: reconoce los mapas donde el jugador abrió la subasta", function()
      assert.is_true(AuctionReminder.isAuctionMap(GADGETZAN, "Horde", { [GADGETZAN] = true }))
      assert.is_false(AuctionReminder.isAuctionMap(nil, "Horde", {}))
    end)
  end)

  describe("isArrival", function()
    it("AR1: solo es llegada al pasar de un mapa sin subasta a uno con subasta", function()
      assert.is_true(AuctionReminder.isArrival(ELWYNN, STORMWIND, "Alliance", {}))
      assert.is_true(AuctionReminder.isArrival(nil, STORMWIND, "Alliance", {}))
      assert.is_false(AuctionReminder.isArrival(STORMWIND, STORMWIND, "Alliance", {}))
      assert.is_false(AuctionReminder.isArrival(STORMWIND, ELWYNN, "Alliance", {}))
    end)
  end)

  describe("canRemind", function()
    it("AR4: espera 30 minutos entre avisos", function()
      assert.is_true(AuctionReminder.canRemind(nil, NOW))
      assert.is_false(AuctionReminder.canRemind(NOW - 29 * 60, NOW))
      assert.is_true(AuctionReminder.canRemind(NOW - 30 * 60, NOW))
    end)
  end)

  describe("missing", function()
    it("AR3: lista las recomendaciones que no están en las bolsas ni pospuestas, por slot", function()
      local recommendations = {
        ["potion/health"] = rec("potion/health", 2001),
        ["elixir/agility"] = rec("elixir/agility", 1001),
        ["potion/mana"] = rec("potion/mana", 2010),
        ["food/wellFed"] = rec("food/wellFed", 5001),
      }
      local inventory = { [2010] = 3 }
      local snoozed = { [5001] = NOW + 1, [1001] = NOW - 1 }
      local ids = {}
      for _, item in ipairs(AuctionReminder.missing(recommendations, inventory, snoozed, NOW)) do
        ids[#ids + 1] = item.id
      end
      assert.are.same({ 1001, 2001 }, ids)
    end)

    it("AR3: muestra como mucho 8 consumibles", function()
      local recommendations = {}
      for index = 1, 12 do
        local slot = ("slot%02d"):format(index)
        recommendations[slot] = rec(slot, index)
      end
      assert.are.equal(8, #AuctionReminder.missing(recommendations, {}, {}, NOW))
    end)
  end)

  describe("snooze y prune", function()
    it("AR6: pospone los objetos marcados 24 horas", function()
      local snoozed = {}
      AuctionReminder.snooze(snoozed, { 2001, 1001 }, NOW)
      assert.are.same({ [2001] = NOW + 86400, [1001] = NOW + 86400 }, snoozed)
    end)

    it("AR8: quita los aplazamientos vencidos", function()
      local snoozed = { [1] = NOW - 1, [2] = NOW, [3] = NOW + 1 }
      AuctionReminder.prune(snoozed, NOW)
      assert.are.same({ [3] = NOW + 1 }, snoozed)
    end)
  end)

  describe("learn", function()
    it("AR2: aprende mapas nuevos hasta 20 y dice si guardó algo", function()
      local maps = {}
      assert.is_true(AuctionReminder.learn(maps, GADGETZAN))
      assert.is_false(AuctionReminder.learn(maps, GADGETZAN))
      assert.is_false(AuctionReminder.learn(maps, nil))
      for mapId = 1, 30 do
        AuctionReminder.learn(maps, mapId)
      end
      local count = 0
      for _ in pairs(maps) do
        count = count + 1
      end
      assert.are.equal(20, count)
      assert.is_true(maps[GADGETZAN])
    end)
  end)
end)
