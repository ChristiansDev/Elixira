local loader = require("spec.support.loader")

local FILES = { "Adapters/Secrets.lua", "Adapters/Comms.lua" }

---Crea una API simulada de mensajes de addon que guarda lo enviado.
---@param overrides table|nil
---@return table api
---@return table sent Mensajes enviados como { prefix, message, channel }.
local function chatApi(overrides)
  local sent, now = {}, { value = 100 }
  local api = {
    GetTime = function() return now.value end,
    IsInGuild = function() return false end,
    IsInGroup = function() return false end,
    IsInRaid = function() return false end,
    C_ChatInfo = {
      RegisterAddonMessagePrefix = function(prefix) sent.registered = prefix return 0 end,
      AreOutgoingAddonChatMessagesRestricted = function() return false end,
      SendAddonMessage = function(prefix, message, channel)
        sent[#sent + 1] = { prefix, message, channel }
        return 0
      end,
    },
    __now = now,
  }
  for key, value in pairs(overrides or {}) do
    api[key] = value
  end
  return api, sent
end

describe("Comms", function()
  it("CA19.6: registra el prefijo Elixira y no falla sin C_ChatInfo", function()
    local api, sent = chatApi()
    assert.is_true(loader.loadFiles(FILES, api).Comms.register())
    assert.are.equal("Elixira", sent.registered)
    assert.is_false(loader.loadFiles(FILES, {}).Comms.register())
  end)

  it("CA19.7: elige hermandad y el canal del grupo", function()
    local api = chatApi()
    local Comms = loader.loadFiles(FILES, api).Comms
    assert.are.same({}, Comms.channels())
    api.IsInGuild = function() return true end
    api.IsInGroup = function() return true end
    assert.are.same({ "GUILD", "PARTY" }, Comms.channels())
    api.IsInRaid = function() return true end
    assert.are.same({ "GUILD", "RAID" }, Comms.channels())
    api.LE_PARTY_CATEGORY_INSTANCE = 2
    api.IsInGroup = function(category) return category == 2 end
    assert.are.same({ "GUILD", "INSTANCE_CHAT" }, Comms.channels())
    assert.are.equal("INSTANCE_CHAT", Comms.groupChannel())
  end)

  it("CA19.8: envía como mucho un mensaje por canal cada 60 s", function()
    local api, sent = chatApi()
    local send = loader.loadFiles(FILES, api).Comms.newSender()
    assert.is_true(send("GUILD", "VER:0.2.3"))
    assert.is_false(send("GUILD", "VER:0.2.3"))
    assert.is_true(send("PARTY", "VER:0.2.3"))
    api.__now.value = 160
    assert.is_true(send("GUILD", "VER:0.2.3"))
    assert.are.same({ "Elixira", "VER:0.2.3", "GUILD" }, sent[1])
    assert.are.equal(3, #sent)
  end)

  it("CA19.8: no envía si el reino lo prohíbe y sobrevive a un error del cliente", function()
    local api, sent = chatApi()
    api.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = function() return true end
    local send = loader.loadFiles(FILES, api).Comms.newSender()
    assert.is_false(send("GUILD", "VER:0.2.3"))
    assert.are.equal(0, #sent)
    api.C_ChatInfo.AreOutgoingAddonChatMessagesRestricted = nil
    api.C_ChatInfo.SendAddonMessage = function() error("no se puede") end
    assert.is_false(send("PARTY", "VER:0.2.3"))
  end)

  it("CA19.9: acepta solo el prefijo propio, canales de grupo o hermandad y valores legibles", function()
    local api = chatApi()
    local Comms = loader.loadFiles(FILES, api).Comms
    assert.are.equal("VER:1.0.0", Comms.accept("Elixira", "VER:1.0.0", "GUILD"))
    assert.is_nil(Comms.accept("Otro", "VER:1.0.0", "GUILD"))
    assert.is_nil(Comms.accept("Elixira", "VER:1.0.0", "WHISPER"))
    assert.is_nil(Comms.accept("Elixira", "VER:1.0.0", "CHANNEL"))
    api.issecretvalue = function(value) return value == "VER:1.0.0" end
    assert.is_nil(Comms.accept("Elixira", "VER:1.0.0", "RAID"))
  end)
end)
