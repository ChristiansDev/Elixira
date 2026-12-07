local addonName, ns = ...

local INVALIDATING_EVENTS = {
  "CHARACTER_POINTS_CHANGED",
  "SKILL_LINES_CHANGED",
  "BAG_UPDATE_DELAYED",
}
local TALENT_EVENTS = {
  "ACTIVE_TALENT_GROUP_CHANGED",
  "PLAYER_TALENT_UPDATE",
  "PLAYER_SPECIALIZATION_CHANGED",
  "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
  "ACTIVE_COMBAT_CONFIG_CHANGED",
  "SELECTED_LOADOUT_CHANGED",
  "TRAIT_CONFIG_UPDATED",
  "TRAIT_TREE_CHANGED",
}
local SETTLE_SECONDS = 1
local EXPIRY_TICK_SECONDS = 1
local WARNING_COLOR = { 1, 0.82, 0 }
local WARNING_INFO = { r = 1, g = 0.82, b = 0 }

local session
local invalidate
local requestedNames = {}
local refreshQueued = false
local settleRefreshQueued = false
local buffSpells = {}
local warnedEffects = {}

---Programa un único repintado para el siguiente fotograma, aunque lleguen muchos nombres a la vez.
---El cliente entrega al momento los objetos que ya tiene, en medio del cálculo de las filas;
---repintar ahí mismo vaciaría la caché a mitad de cálculo y volvería a entrar en el panel sin fin.
local function queueRefresh()
  if refreshQueued then
    return
  end
  refreshQueued = true
  C_Timer.After(0, function()
    refreshQueued = false
    invalidate()
  end)
end

---Devuelve el nombre de un objeto, o un texto provisional mientras el cliente lo carga (RF8).
---Pide cada objeto una sola vez; al llegar el nombre se repinta el panel abierto en el siguiente fotograma.
---@param itemId number
---@return string
local function itemName(itemId)
  local name = ns.Items.cachedName(itemId)
  if name then
    return name
  end
  if not requestedNames[itemId] then
    requestedNames[itemId] = true
    ns.Items.load(itemId, queueRefresh)
  end
  return ns.L.ITEM_FALLBACK:format(itemId)
end

---Imprime varias líneas en el chat.
---@param lines string[]
local function printLines(lines)
  for _, line in ipairs(lines) do
    print(line)
  end
end

---Crea la sesión con los datos del juego y los ajustes guardados.
---@return ElixiraSession
local function newSession()
  return ns.Session.new({
    catalog = ns.Consumables,
    weights = ns.StatWeights,
    profile = function()
      return ns.Character.profile({ forcedSpec = ElixiraDB.forcedSpec })
    end,
    inventory = ns.Inventory.counts,
    recipes = function()
      return ElixiraDB.recipes
    end,
    names = { item = itemName, profession = ns.Professions.localizedName },
  })
end

---Vacía la caché y vuelve a pintar el panel si está abierto.
function invalidate()
  session.invalidate()
  ns.Panel.refresh(session.panelRows)
end

---Vuelve a leer el personaje al momento y otra vez un segundo después.
---El cliente avisa de un cambio de especialización o de nivel antes de aplicarlo, así que la primera lectura
---puede ver todavía el valor anterior; la segunda, programada una sola vez aunque lleguen varios avisos,
---ya ve el nuevo.
local function invalidateNowAndSoon()
  if not session then
    return
  end
  invalidate()
  if settleRefreshQueued then
    return
  end
  settleRefreshQueued = true
  C_Timer.After(SETTLE_SECONDS, function()
    settleRefreshQueued = false
    invalidate()
  end)
end

---Muestra un aviso en el centro de la pantalla como los avisos de banda, con su sonido;
---si el cliente no tiene ese marco, usa el de errores en pantalla.
---@param text string
local function showOnScreen(text)
  if RaidWarningFrame and RaidNotice_AddMessage then
    RaidNotice_AddMessage(RaidWarningFrame, text, WARNING_INFO)
  elseif UIErrorsFrame then
    UIErrorsFrame:AddMessage(text, unpack(WARNING_COLOR))
  end
  if SOUNDKIT and PlaySound then
    PlaySound(SOUNDKIT.RAID_WARNING)
  end
end

---Avisa en el chat y en el centro de la pantalla de los buffs de consumibles a punto de expirar (RF13).
local function checkExpiry()
  local settings = ElixiraDB.expiry
  if not settings.enabled then
    return
  end
  for _, expiring in ipairs(ns.Expiry.due(ns.Auras.active(buffSpells), settings.seconds, warnedEffects)) do
    local text = ns.Format.expiryWarning(expiring)
    print(text)
    showOnScreen(text)
  end
end

---Lee la versión instalada del .toc, por ejemplo "v0.2.3".
---@return string|nil
local function installedVersion()
  local read = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
  return read and read(addonName, "Version")
end

---Abre o cierra el panel de recomendaciones; su botón de refrescar vuelve a leer el personaje.
local function togglePanel()
  ns.Panel.toggle(session.panelRows, invalidate)
end

---Prepara el addon cuando el cliente carga sus SavedVariables.
local function onAddonLoaded()
  ElixiraDB = ns.Settings.sanitize(ElixiraDB)
  session = newSession()
  ns.Tooltip.install(function(itemId)
    return session.linesFor(itemId)
  end, function()
    return ElixiraDB.tooltip
  end)
  ns.Panel.configure({
    character = ns.Character.identity,
    collapsed = function()
      return ElixiraDB.collapsed
    end,
    resistanceRows = function()
      return session.resistanceRows()
    end,
  })
  ns.SetsSection.configure({
    sets = function()
      return ElixiraDB.sets
    end,
    byId = ns.Catalog.byId(ns.Consumables),
    counts = ns.Inventory.counts,
  })
  ns.Minimap.install(ElixiraDB.minimap, togglePanel)
  ns.Options.install({
    db = function()
      return ElixiraDB
    end,
    onMinimapChanged = ns.Minimap.setHidden,
  })
  buffSpells = ns.Catalog.buffSpells(ns.Consumables)
  C_Timer.NewTicker(EXPIRY_TICK_SECONDS, checkExpiry)
  ns.Updates.start(installedVersion(), ElixiraDB.updates)
end

---Guarda las recetas de la ventana de profesión abierta y vacía la caché.
local function scanTradeSkill()
  ns.Professions.scanTradeSkill(ElixiraDB.recipes)
  invalidate()
end

local handlers = {
  ADDON_LOADED = function(name)
    if name == addonName then
      onAddonLoaded()
    end
  end,
  PLAYER_LEVEL_UP = function(newLevel)
    if ElixiraDB.notifier then
      printLines(session.upgradeLines(newLevel))
    end
    invalidateNowAndSoon()
  end,
  PLAYER_ENTERING_WORLD = function()
    if session then
      invalidate()
    end
    ns.Updates.onEnteringWorld()
  end,
  GROUP_ROSTER_UPDATE = function()
    ns.Updates.onRosterChanged()
  end,
  CHAT_MSG_ADDON = function(...)
    ns.Updates.onMessage(...)
  end,
  PLAYER_REGEN_DISABLED = function()
    ns.Panel.hide()
  end,
  PLAYER_DEAD = function()
    ns.Auras.forgetBuffs()
  end,
  TRADE_SKILL_SHOW = scanTradeSkill,
  TRADE_SKILL_LIST_UPDATE = scanTradeSkill,
  CRAFT_SHOW = function()
    ns.Professions.scanCraft(ElixiraDB.recipes)
    invalidate()
  end,
}

---Reparte los eventos del cliente; los que no tienen manejador propio solo vacían la caché.
---@param _ table Marco que recibe el evento.
---@param event string
---@param ... any Argumentos del evento.
local function onEvent(_, event, ...)
  local handler = handlers[event]
  if handler then
    handler(...)
  elseif session then
    invalidate()
  end
end

---Fija la especialización a mano si es de la clase del jugador, o vuelve a detectarla con nil.
---@param spec string|nil
local function setSpec(spec)
  local _, class = UnitClass("player")
  if spec and not ns.Profile.isSpecOf(class, spec) then
    print(ns.L.SPEC_UNKNOWN:format(spec))
    return
  end
  ElixiraDB.forcedSpec = spec
  invalidate()
  print(spec and ns.L.SPEC_SET:format(spec) or ns.L.SPEC_AUTO)
end

---Cambia el umbral del aviso de expiración o lo desactiva (RF13).
---@param command ElixiraCommand
local function setWarning(command)
  local settings = ElixiraDB.expiry
  if command.off then
    settings.enabled = false
    print(ns.L.WARN_OFF)
    return
  end
  local seconds = ns.Settings.expirySeconds(command.seconds)
  if not seconds then
    print(ns.L.WARN_RANGE)
    return
  end
  settings.enabled, settings.seconds = true, seconds
  print(ns.L.WARN_SET:format(seconds))
end

local commands = {
  toggle = togglePanel,
  list = function()
    printLines(session.summaryLines())
  end,
  config = function()
    ns.Options.open()
  end,
  spec = function(command)
    setSpec(command.spec)
  end,
  warn = setWarning,
  version = function()
    printLines(ns.Updates.versionLines(installedVersion()))
  end,
  help = function()
    print(ns.L.HELP)
  end,
}

---Atiende los comandos /elixira y /elx: panel, lista en el chat, ajustes y especialización.
---@param message string Texto escrito tras el comando.
function ns.onSlashCommand(message)
  if not session then
    print(ns.L.SLASH_HELP)
    return
  end
  local command = ns.Commands.parse(message)
  commands[command.action](command)
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", onEvent)
---Registra un evento sin abortar la carga si el cliente no lo conoce, como CRAFT_SHOW en WoW Forever.
---@param event string
local function registerEvent(event)
  pcall(frame.RegisterEvent, frame, event)
end
for event in pairs(handlers) do
  registerEvent(event)
end
for _, event in ipairs(INVALIDATING_EVENTS) do
  registerEvent(event)
end
for _, event in ipairs(TALENT_EVENTS) do
  handlers[event] = invalidateNowAndSoon
  registerEvent(event)
end

SLASH_ELIXIRA1 = "/elixira"
SLASH_ELIXIRA2 = "/elx"
SlashCmdList.ELIXIRA = ns.onSlashCommand
