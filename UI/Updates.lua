local _, ns = ...

local Updates = {}

Updates.DOWNLOAD_URL = "https://www.curseforge.com/projects/1837946"

local ANNOUNCE_DELAY_SECONDS = 10
local REPLY_MIN_SECONDS, REPLY_MAX_SECONDS = 1, 5

local checker, current, db, send
local announced = false
local pendingReplies = {}

---Devuelve la línea del chat que avisa de una versión nueva (CA19.12).
---@param newest string
---@return string
local function noticeText(newest)
  return ns.L.UPDATE_AVAILABLE:format(newest, ns.Version.format(current), Updates.DOWNLOAD_URL)
end

---Avisa en el chat de una versión nueva si el jugador no lo desactivó (CA19.16).
---@param newest string|nil
local function notify(newest)
  if newest and db.enabled then
    print(noticeText(newest))
  end
end

---Guarda la versión más nueva conocida para la próxima sesión (CA19.13).
local function remember()
  db.latest = checker.latest()
end

---Comparte la versión instalada por un canal.
---@param channel string|nil
local function announce(channel)
  if channel then
    send(channel, ns.Version.encode(current))
  end
end

---Responde por un canal tras una espera aleatoria, salvo que otro jugador ya lo haya hecho (CA19.11).
---@param channel string
local function scheduleReply(channel)
  if pendingReplies[channel] then
    return
  end
  pendingReplies[channel] = true
  C_Timer.After(math.random(REPLY_MIN_SECONDS, REPLY_MAX_SECONDS), function()
    if pendingReplies[channel] then
      pendingReplies[channel] = nil
      announce(channel)
    end
  end)
end

---Activa el aviso de nuevas versiones si la versión instalada es X.Y.Z (CA19.14).
---@param installed any Versión del .toc, por ejemplo "v0.2.3".
---@param settings ElixiraUpdateSettings ElixiraDB.updates; se modifica.
---@return boolean active
function Updates.start(installed, settings)
  current = ns.Version.parse(installed)
  if not current or not ns.Comms.register() then
    current = nil
    return false
  end
  db = settings
  checker = ns.Version.newChecker(current, db.latest)
  send = ns.Comms.newSender()
  remember()
  return true
end

---La primera vez que entra al mundo en la sesión: comparte la versión por todos los canales
---y avisa de lo guardado (CA19.10, CA19.12). Cambiar de zona no lo repite.
function Updates.onEnteringWorld()
  if not current or announced then
    return
  end
  announced = true
  notify(checker.pending())
  C_Timer.After(ANNOUNCE_DELAY_SECONDS, function()
    for _, channel in ipairs(ns.Comms.channels()) do
      announce(channel)
    end
  end)
end

---Al cambiar el grupo: comparte la versión por el canal del grupo (CA19.10).
function Updates.onRosterChanged()
  if current then
    announce(ns.Comms.groupChannel())
  end
end

---Atiende un mensaje de addon recibido de otro jugador (CA19.4, CA19.9, CA19.11).
---@param prefix any
---@param text any
---@param channel any
function Updates.onMessage(prefix, text, channel)
  if not current then
    return
  end
  local accepted = ns.Comms.accept(prefix, text, channel)
  if not accepted then
    return
  end
  if checker.isCurrentOrNewer(accepted) then
    pendingReplies[channel] = nil
  end
  local result = checker.receive(accepted)
  remember()
  notify(result.notify)
  if result.reply then
    scheduleReply(channel)
  end
end

---Devuelve las líneas de /elx version: la instalada y, si se conoce, la más nueva (CA19.17).
---@param installed any Versión del .toc.
---@return string[]
function Updates.versionLines(installed)
  local version = ns.Version.parse(installed)
  if not version then
    return { ns.L.VERSION_DEV }
  end
  local lines = { ns.L.VERSION_CURRENT:format(ns.Version.format(version)) }
  local newest = checker and checker.latest()
  if newest then
    lines[#lines + 1] = noticeText(newest)
  end
  return lines
end

ns.Updates = Updates
