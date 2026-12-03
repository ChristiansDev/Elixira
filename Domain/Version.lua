local _, ns = ...

---@class ElixiraVersion
---@field major number
---@field minor number
---@field patch number

---@class ElixiraVersionResult
---@field notify string|nil Versión nueva que hay que avisar en el chat.
---@field reply boolean|nil true si el otro jugador tiene una versión más antigua y conviene responderle.

---@class ElixiraVersionChecker
---@field receive fun(message: any): ElixiraVersionResult
---@field pending fun(): string|nil
---@field latest fun(): string|nil
---@field isCurrentOrNewer fun(message: any): boolean

local Version = {}

local MAX_TEXT_LENGTH = 16
local MAX_MESSAGE_LENGTH = 32
local MESSAGE_TAG = "VER:"
local MAX_MAJOR_JUMP = 1

---Lee una versión X.Y.Z o vX.Y.Z con partes de 1 a 3 cifras (CA19.1).
---@param text any
---@return ElixiraVersion|nil
function Version.parse(text)
  if type(text) ~= "string" or #text > MAX_TEXT_LENGTH then
    return nil
  end
  local major, minor, patch = text:match("^v?(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
  if not major then
    return nil
  end
  return { major = tonumber(major), minor = tonumber(minor), patch = tonumber(patch) }
end

---Compara dos versiones por mayor, menor y parche (CA19.2).
---@param a ElixiraVersion
---@param b ElixiraVersion
---@return number -1 si a es menor, 0 si son iguales, 1 si a es mayor.
function Version.compare(a, b)
  for _, part in ipairs({ "major", "minor", "patch" }) do
    if a[part] ~= b[part] then
      return a[part] < b[part] and -1 or 1
    end
  end
  return 0
end

---Escribe una versión como X.Y.Z.
---@param version ElixiraVersion
---@return string
function Version.format(version)
  return ("%d.%d.%d"):format(version.major, version.minor, version.patch)
end

---Crea el mensaje de addon que comparte una versión (CA19.3).
---@param version ElixiraVersion
---@return string
function Version.encode(version)
  return MESSAGE_TAG .. Version.format(version)
end

---Lee un mensaje de addon recibido de otro jugador; solo acepta VER:X.Y.Z (CA19.3).
---@param message any
---@return ElixiraVersion|nil
function Version.decode(message)
  if type(message) ~= "string" or #message > MAX_MESSAGE_LENGTH then
    return nil
  end
  if message:sub(1, #MESSAGE_TAG) ~= MESSAGE_TAG then
    return nil
  end
  local text = message:sub(#MESSAGE_TAG + 1)
  if text:sub(1, 1) == "v" then
    return nil
  end
  return Version.parse(text)
end

---Indica si una versión es mayor que la instalada sin un salto de versión mayor sospechoso (CA19.4).
---@param remote ElixiraVersion|nil
---@param current ElixiraVersion
---@return boolean
local function isPlausibleUpgrade(remote, current)
  return remote ~= nil
    and Version.compare(remote, current) > 0
    and remote.major <= current.major + MAX_MAJOR_JUMP
end

---Crea el comprobador de versiones de una sesión (CA19.4, CA19.5).
---@param current ElixiraVersion Versión instalada.
---@param saved string|nil Versión más nueva guardada en una sesión anterior.
---@return ElixiraVersionChecker
function Version.newChecker(current, saved)
  local savedVersion = Version.parse(saved)
  local newest = isPlausibleUpgrade(savedVersion, current) and savedVersion or nil
  local notified = false

  ---Marca el aviso de la sesión como dado y devuelve la versión a avisar, o nil si ya se dio.
  ---@return string|nil
  local function notifyOnce()
    if notified or not newest then
      return nil
    end
    notified = true
    return Version.format(newest)
  end

  local checker = {}

  function checker.receive(message)
    local remote = Version.decode(message)
    if not remote then
      return {}
    end
    if isPlausibleUpgrade(remote, current) then
      if not newest or Version.compare(remote, newest) > 0 then
        newest = remote
      end
      return { notify = notifyOnce() }
    end
    if Version.compare(remote, current) < 0 then
      return { reply = true }
    end
    return {}
  end

  function checker.isCurrentOrNewer(message)
    local remote = Version.decode(message)
    return remote ~= nil and Version.compare(remote, current) >= 0
  end

  function checker.pending()
    return notifyOnce()
  end

  function checker.latest()
    return newest and Version.format(newest) or nil
  end

  return checker
end

ns.Version = Version
