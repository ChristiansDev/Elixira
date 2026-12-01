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

---Crea un deslizador de segundos enteros con su etiqueta, que lee y escribe un ajuste numérico.
---Los valores que `accept` rechaza no se guardan.
---@param parent table
---@param format string Texto traducido con un %d para los segundos.
---@param offsetY number Posición vertical.
---@param range number[] Mínimo y máximo.
---@param get fun(): number
---@param accept fun(value: number): number|nil Devuelve el valor válido o nil.
---@param set fun(value: number)
local function slider(parent, format, offsetY, range, get, accept, set)
  local bar = CreateFrame("Slider", nil, parent)
  bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 24, offsetY)
  bar:SetSize(220, 16)
  bar:SetOrientation("HORIZONTAL")
  bar:SetMinMaxValues(range[1], range[2])
  bar:SetValueStep(1)
  bar:SetObeyStepOnDrag(true)
  bar:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetPoint("LEFT", bar, "LEFT", 0, 0)
  track:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  track:SetHeight(6)
  track:SetColorTexture(0, 0, 0, 0.6)
  bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.label:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 4)
  bar:SetScript("OnShow", function(self)
    local value = get()
    self:SetValue(value)
    self.label:SetText(format:format(value))
  end)
  bar:SetScript("OnValueChanged", function(self, value)
    local seconds = accept(math.floor(value + 0.5))
    if seconds then
      set(seconds)
      self.label:SetText(format:format(seconds))
    end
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
  checkbox(panel, L.OPTION_EXPIRY, -144, function()
    return bindings.db().expiry.enabled
  end, function(value)
    bindings.db().expiry.enabled = value
  end)
  slider(panel, L.OPTION_EXPIRY_SECONDS, -196, { 5, 60 }, function()
    return bindings.db().expiry.seconds
  end, ns.Settings.expirySeconds, function(value)
    bindings.db().expiry.seconds = value
  end)
  checkbox(panel, L.OPTION_MINIMAP, -112, function()
    return not bindings.db().minimap.hide
  end, function(value)
    bindings.db().minimap.hide = not value
    bindings.onMinimapChanged(not value)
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
