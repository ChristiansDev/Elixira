local addonName, ns = ...

local INVALIDATING_EVENTS = {
  "PLAYER_ENTERING_WORLD",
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
local TALENT_SETTLE_SECONDS = 1

local session
local invalidate
local recipeItems
local requestedNames = {}
local refreshQueued = false
local talentRefreshQueued = false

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
    vendors = function()
      return ns.Vendors.merge(ns.RecipeVendors, ElixiraVendors.vendors)
    end,
    names = { item = itemName, profession = ns.Professions.localizedName, zone = ns.Merchant.zoneName },
  })
end

---Vacía la caché y vuelve a pintar el panel si está abierto.
function invalidate()
  session.invalidate()
  ns.Panel.refresh(session.panelRows)
end

---Vuelve a leer el personaje al cambiar de especialización, y otra vez un momento después.
---El cliente avisa del cambio antes de terminar de aplicar los talentos nuevos, así que la primera lectura
---puede ver todavía los anteriores; la segunda, programada una sola vez aunque lleguen varios avisos, ya ve los nuevos.
local function onTalentsChanged()
  if not session then
    return
  end
  invalidate()
  if talentRefreshQueued then
    return
  end
  talentRefreshQueued = true
  C_Timer.After(TALENT_SETTLE_SECONDS, function()
    talentRefreshQueued = false
    invalidate()
  end)
end

---Abre o cierra el panel de recomendaciones; su botón de refrescar vuelve a leer el personaje.
local function togglePanel()
  ns.Panel.toggle(session.panelRows, invalidate)
end

---Prepara el addon cuando el cliente carga sus SavedVariables.
local function onAddonLoaded()
  ElixiraDB = ns.Settings.sanitize(ElixiraDB)
  ElixiraVendors = ns.Vendors.sanitize(ElixiraVendors)
  recipeItems = ns.Vendors.recipeItems(ns.Consumables)
  session = newSession()
  ns.Tooltip.install(function(itemId)
    return session.linesFor(itemId)
  end, function()
    return ElixiraDB.tooltip
  end)
  ns.Minimap.install(ElixiraDB.minimap, togglePanel)
  ns.Options.install({
    db = function()
      return ElixiraDB
    end,
    onMinimapChanged = ns.Minimap.setHidden,
  })
end

---Guarda las recetas de la ventana de profesión abierta y vacía la caché.
local function scanTradeSkill()
  ns.Professions.scanTradeSkill(ElixiraDB.recipes)
  invalidate()
end

---Aprende qué recetas del catálogo vende el mercader de la ventana abierta y repinta solo si hubo algo nuevo (RV1).
local function scanMerchant()
  local sighting = session and ns.Merchant.sighting()
  if sighting and ns.Vendors.record(ElixiraVendors.vendors, sighting, recipeItems) then
    invalidate()
  end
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
    invalidate()
  end,
  TRADE_SKILL_SHOW = scanTradeSkill,
  TRADE_SKILL_LIST_UPDATE = scanTradeSkill,
  MERCHANT_SHOW = scanMerchant,
  MERCHANT_UPDATE = scanMerchant,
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
  vendors = function()
    local text = ns.Vendors.encode(ElixiraVendors.vendors)
    if text then
      ns.ExportDialog.show(text)
    else
      print(ns.L.VENDORS_EMPTY)
    end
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
  handlers[event] = onTalentsChanged
  registerEvent(event)
end

SLASH_ELIXIRA1 = "/elixira"
SLASH_ELIXIRA2 = "/elx"
SlashCmdList.ELIXIRA = ns.onSlashCommand
