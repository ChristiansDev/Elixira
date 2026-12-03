local addonName, ns = ...

local Options = {}

local category

local ROW_HEIGHT = 32
local HEADING_HEIGHT = 28
local SLIDER_HEIGHT = 48
local GROUP_GAP = 12
local LEFT = 16

---Crea una casilla de verificación que lee y escribe un ajuste booleano.
---@param parent table
---@param label string Texto traducido.
---@param offsetY number Posición vertical.
---@param get fun(): boolean
---@param set fun(value: boolean)
local function checkbox(parent, label, offsetY, get, set)
  local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  button:SetPoint("TOPLEFT", parent, "TOPLEFT", LEFT, offsetY)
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
  bar:SetPoint("TOPLEFT", parent, "TOPLEFT", LEFT + 8, offsetY - 16)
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

local bindings

---Escribe el título de un grupo de ajustes.
---@param parent table
---@param text string
---@param offsetY number
local function heading(parent, text, offsetY)
  local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("TOPLEFT", parent, "TOPLEFT", LEFT, offsetY)
  label:SetText(text)
end

---Describe los grupos de ajustes y sus controles, en el orden en que se muestran (RF16).
---@return table[] groups
local function groups()
  local L = ns.L
  local db = bindings.db
  return {
    { title = L.OPTION_GROUP_RECOMMENDATIONS, controls = {
      { kind = "check", label = L.OPTION_TOOLTIP, get = function() return db().tooltip end,
        set = function(value) db().tooltip = value end },
    } },
    { title = L.OPTION_GROUP_WARNINGS, controls = {
      { kind = "check", label = L.OPTION_NOTIFIER, get = function() return db().notifier end,
        set = function(value) db().notifier = value end },
      { kind = "check", label = L.OPTION_EXPIRY, get = function() return db().expiry.enabled end,
        set = function(value) db().expiry.enabled = value end },
      { kind = "slider", label = L.OPTION_EXPIRY_SECONDS, range = { 5, 60 }, accept = ns.Settings.expirySeconds,
        get = function() return db().expiry.seconds end, set = function(value) db().expiry.seconds = value end },
      { kind = "check", label = L.OPTION_UPDATES, get = function() return db().updates.enabled end,
        set = function(value) db().updates.enabled = value end },
    } },
    { title = L.OPTION_GROUP_INTERFACE, controls = {
      { kind = "check", label = L.OPTION_MINIMAP, get = function() return not db().minimap.hide end,
        set = function(value)
          db().minimap.hide = not value
          bindings.onMinimapChanged(not value)
        end },
    } },
  }
end

---Pone los ajustes de Elixira, agrupados, dentro de un marco: el del menú de opciones o la sección del panel.
---Necesita que antes se haya llamado a Options.install.
---@param parent table
---@param top number|nil Distancia desde el borde superior; 16 por defecto.
function Options.build(parent, top)
  local offsetY = -(top or 16)
  for _, group in ipairs(groups()) do
    heading(parent, group.title, offsetY)
    offsetY = offsetY - HEADING_HEIGHT
    for _, control in ipairs(group.controls) do
      if control.kind == "slider" then
        slider(parent, control.label, offsetY, control.range, control.get, control.accept, control.set)
        offsetY = offsetY - SLIDER_HEIGHT
      else
        checkbox(parent, control.label, offsetY, control.get, control.set)
        offsetY = offsetY - ROW_HEIGHT
      end
    end
    offsetY = offsetY - GROUP_GAP
  end
end

---Registra el panel de ajustes en el menú de opciones del juego.
---Usa Settings.RegisterCanvasLayoutCategory si existe, o InterfaceOptions_AddCategory si no.
---@param optionBindings ElixiraOptionBindings
function Options.install(optionBindings)
  bindings = optionBindings
  local panel = CreateFrame("Frame")
  panel.name = addonName
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", LEFT, -16)
  title:SetText(addonName)
  Options.build(panel, 52)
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
