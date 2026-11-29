local addonName, ns = ...

local Options = {}

local category

---Crea una casilla de verificación que lee y escribe un ajuste booleano.
---@param parent table
---@param label string Texto traducido.
---@param offsetY number Posición vertical.
---@param get fun(): boolean
---@param set fun(value: boolean)
local function checkbox(parent, label, offsetY, get, set)
  local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  button:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, offsetY)
  local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", button, "RIGHT", 4, 0)
  text:SetText(label)
  button:SetScript("OnShow", function(self)
    self:SetChecked(get())
  end)
  button:SetScript("OnClick", function(self)
    set(self:GetChecked() == true)
  end)
end

---@class ElixiraOptionBindings
---@field db fun(): ElixiraSettings Ajustes actuales.
---@field onMinimapChanged fun(hidden: boolean)

---Registra el panel de ajustes en el menú de opciones del juego.
---Usa Settings.RegisterCanvasLayoutCategory si existe, o InterfaceOptions_AddCategory si no.
---@param bindings ElixiraOptionBindings
function Options.install(bindings)
  local panel = CreateFrame("Frame")
  panel.name = addonName
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(addonName)
  local L = ns.L
  checkbox(panel, L.OPTION_TOOLTIP, -48, function()
    return bindings.db().tooltip
  end, function(value)
    bindings.db().tooltip = value
  end)
  checkbox(panel, L.OPTION_NOTIFIER, -80, function()
    return bindings.db().notifier
  end, function(value)
    bindings.db().notifier = value
  end)
  checkbox(panel, L.OPTION_MINIMAP, -112, function()
    return not bindings.db().minimap.hide
  end, function(value)
    bindings.db().minimap.hide = not value
    bindings.onMinimapChanged(not value)
  end)
  checkbox(panel, L.OPTION_AUCTION, -144, function()
    return bindings.db().auction.enabled
  end, function(value)
    local auction = bindings.db().auction
    auction.enabled = value
    if value then
      auction.snoozed = {}
    end
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, addonName)
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    category = panel
  end
end

---Abre el panel de ajustes de Elixira.
function Options.open()
  if Settings and Settings.OpenToCategory and category and category.GetID then
    Settings.OpenToCategory(category:GetID())
  elseif InterfaceOptionsFrame_OpenToCategory and category then
    InterfaceOptionsFrame_OpenToCategory(category)
    InterfaceOptionsFrame_OpenToCategory(category)
  end
end

ns.Options = Options
