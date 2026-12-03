local _, ns = ...

local Comms = {}

Comms.PREFIX = "Elixira"

local THROTTLE_SECONDS = 60
local ACCEPTED_CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }

---Registra el prefijo de los mensajes de addon de Elixira (CA19.6).
---@return boolean registered false si el cliente no tiene C_ChatInfo.
function Comms.register()
  if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then
    return false
  end
  C_ChatInfo.RegisterAddonMessagePrefix(Comms.PREFIX)
  return true
end

---Devuelve el canal del grupo actual: instancia, banda o grupo, o nil si va solo (CA19.7).
---@return string|nil
function Comms.groupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
    return "INSTANCE_CHAT"
  end
  if IsInRaid() then
    return "RAID"
  end
  if IsInGroup() then
    return "PARTY"
  end
  return nil
end

---Devuelve los canales por los que se puede compartir la versión ahora (CA19.7).
---@return string[]
function Comms.channels()
  local channels = {}
  if IsInGuild() then
    channels[#channels + 1] = "GUILD"
  end
  channels[#channels + 1] = Comms.groupChannel()
  return channels
end

---Indica si el reino prohíbe a los addons enviar mensajes ahora.
---@return boolean
local function restricted()
  local check = C_ChatInfo.AreOutgoingAddonChatMessagesRestricted
  return check ~= nil and check() == true
end

---Crea una función de envío limitada a un mensaje por canal cada 60 s (CA19.8).
---@return fun(channel: string, message: string): boolean send true si el mensaje salió.
function Comms.newSender()
  local lastSent = {}
  return function(channel, message)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) or restricted() then
      return false
    end
    local now = GetTime()
    if lastSent[channel] and now - lastSent[channel] < THROTTLE_SECONDS then
      return false
    end
    if not pcall(C_ChatInfo.SendAddonMessage, Comms.PREFIX, message, channel) then
      return false
    end
    lastSent[channel] = now
    return true
  end
end

---Filtra un mensaje de addon recibido: prefijo propio, canal de grupo o hermandad y valores legibles (CA19.9).
---@param prefix any
---@param text any
---@param channel any
---@return string|nil text El texto si se acepta.
function Comms.accept(prefix, text, channel)
  if not ns.Secrets.readable(prefix, text, channel) then
    return nil
  end
  if prefix ~= Comms.PREFIX or not ACCEPTED_CHANNELS[channel] then
    return nil
  end
  return text
end

ns.Comms = Comms
