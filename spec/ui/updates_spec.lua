local loader = require("spec.support.loader")
local wowApi = require("spec.support.wow_api")

local FILES = {
  "Locales/enUS.lua", "Domain/Version.lua", "Adapters/Secrets.lua", "Adapters/Comms.lua", "UI/Updates.lua",
}

---Carga el flujo de avisos con una API simulada de hermandad y grupo que guarda los mensajes enviados.
---@return table Updates
---@return table api
---@return table sent
local function load()
  local sent = {}
  local api = wowApi.new({
    GetTime = function() return 0 end,
    IsInGuild = function() return true end,
    IsInGroup = function() return true end,
    IsInRaid = function() return false end,
    C_ChatInfo = {
      RegisterAddonMessagePrefix = function() return 0 end,
      SendAddonMessage = function(_, message, channel)
        sent[#sent + 1] = channel .. " " .. message
        return 0
      end,
    },
  })
  return loader.loadFiles(FILES, api).Updates, api, sent
end

---Ejecuta los temporizadores pendientes y los quita de la lista.
---@param api table
local function runTimers(api)
  local timers = api.__timers
  while #timers > 0 do
    table.remove(timers, 1).run()
  end
end

describe("Updates", function()
  local Updates, api, sent, db

  before_each(function()
    Updates, api, sent = load()
    db = { enabled = true }
  end)

  it("CA19.14: una versión instalada que no es X.Y.Z deja la función apagada", function()
    assert.is_false(Updates.start("v0.2.3-4-gabc1234", db))
    Updates.onEnteringWorld()
    Updates.onMessage("Elixira", "VER:9.0.0", "GUILD")
    runTimers(api)
    assert.are.same({}, sent)
    assert.are.same({}, api.__printed)
    assert.are.same({ "Elixira: development build, update checks are off." }, Updates.versionLines("@project-version@"))
  end)

  it("CA19.10: comparte la versión por hermandad y grupo diez segundos después de entrar", function()
    assert.is_true(Updates.start("v0.2.3", db))
    Updates.onEnteringWorld()
    assert.are.equal(10, api.__timers[1].delay)
    runTimers(api)
    assert.are.same({ "GUILD VER:0.2.3", "PARTY VER:0.2.3" }, sent)
    Updates.onEnteringWorld()
    assert.are.equal(0, #api.__timers)
  end)

  it("CA19.10: comparte la versión por el grupo al cambiar el grupo", function()
    Updates.start("0.2.3", db)
    Updates.onRosterChanged()
    assert.are.same({ "PARTY VER:0.2.3" }, sent)
  end)

  it("CA19.12 y CA19.13: avisa una vez con la dirección de descarga y guarda la versión", function()
    Updates.start("0.2.3", db)
    Updates.onMessage("Elixira", "VER:0.3.0", "GUILD")
    Updates.onMessage("Elixira", "VER:0.3.1", "PARTY")
    assert.are.equal(1, #api.__printed)
    assert.truthy(api.__printed[1]:find("0.3.0", 1, true))
    assert.truthy(api.__printed[1]:find("0.2.3", 1, true))
    assert.truthy(api.__printed[1]:find(Updates.DOWNLOAD_URL, 1, true))
    assert.are.equal("0.3.1", db.latest)
  end)

  it("CA19.12: avisa al entrar de una versión guardada en la sesión anterior", function()
    db.latest = "0.3.0"
    Updates.start("0.2.3", db)
    Updates.onEnteringWorld()
    assert.are.equal(1, #api.__printed)
  end)

  it("CA19.13: olvida la versión guardada cuando la instalada ya la alcanza", function()
    db.latest = "0.3.0"
    Updates.start("0.3.0", db)
    assert.is_nil(db.latest)
  end)

  it("CA19.16: con el aviso desactivado no imprime, pero sigue guardando y compartiendo", function()
    db.enabled = false
    Updates.start("0.2.3", db)
    Updates.onMessage("Elixira", "VER:0.3.0", "GUILD")
    Updates.onRosterChanged()
    assert.are.same({}, api.__printed)
    assert.are.equal("0.3.0", db.latest)
    assert.are.same({ "PARTY VER:0.2.3" }, sent)
  end)

  it("CA19.11: responde a una versión antigua tras una espera aleatoria de 1 a 5 s", function()
    Updates.start("0.2.3", db)
    Updates.onMessage("Elixira", "VER:0.1.0", "GUILD")
    Updates.onMessage("Elixira", "VER:0.1.0", "GUILD")
    assert.are.equal(1, #api.__timers)
    local delay = api.__timers[1].delay
    assert.is_true(delay >= 1 and delay <= 5)
    runTimers(api)
    assert.are.same({ "GUILD VER:0.2.3" }, sent)
  end)

  it("CA19.11: no responde si otro jugador ya compartió una versión igual o mayor en ese canal", function()
    Updates.start("0.2.3", db)
    Updates.onMessage("Elixira", "VER:0.1.0", "GUILD")
    Updates.onMessage("Elixira", "VER:0.2.3", "GUILD")
    runTimers(api)
    assert.are.same({}, sent)
  end)

  it("CA19.9: ignora susurros, otros prefijos y textos inválidos sin imprimirlos", function()
    Updates.start("0.2.3", db)
    Updates.onMessage("Elixira", "VER:0.3.0", "WHISPER")
    Updates.onMessage("Otro", "VER:0.3.0", "GUILD")
    Updates.onMessage("Elixira", "|cffff0000hola", "GUILD")
    runTimers(api)
    assert.are.same({}, api.__printed)
    assert.are.same({}, sent)
  end)

  it("CA19.17: /elx version muestra la instalada y la más nueva conocida", function()
    Updates.start("v0.2.3", db)
    assert.are.same({ "Elixira 0.2.3." }, Updates.versionLines("v0.2.3"))
    Updates.onMessage("Elixira", "VER:0.3.0", "GUILD")
    local lines = Updates.versionLines("v0.2.3")
    assert.are.equal(2, #lines)
    assert.are.equal(api.__printed[1], lines[2])
  end)
end)
