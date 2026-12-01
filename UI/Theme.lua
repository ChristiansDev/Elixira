local _, ns = ...

local Theme = {}

Theme.COLORS = {
  background = { 0.071, 0.078, 0.102, 0.97 },
  header = { 0.094, 0.106, 0.137, 1 },
  sidebar = { 0.059, 0.067, 0.086, 1 },
  card = { 0.086, 0.098, 0.133, 1 },
  border = { 0.173, 0.192, 0.239, 1 },
  divider = { 0.133, 0.149, 0.192, 1 },
  selected = { 0.122, 0.141, 0.188, 1 },
  chipOn = { 0.078, 0.188, 0.161, 1 },
  hover = { 1, 1, 1, 0.05 },
  clear = { 0, 0, 0, 0 },
  text = { 0.91, 0.9, 0.875, 1 },
  muted = { 0.655, 0.678, 0.722, 1 },
  gold = { 0.941, 0.78, 0.369, 1 },
  accent = { 0.31, 0.82, 0.722, 1 },
  accentText = { 0.043, 0.09, 0.078, 1 },
}

local STYLES = {
  nav = { height = 32, padding = 12, font = "GameFontHighlight",
    off = { fill = "clear", text = "muted" }, on = { fill = "selected", text = "text" } },
  segment = { height = 24, padding = 12, font = "GameFontHighlightSmall",
    off = { fill = "clear", text = "muted" }, on = { fill = "accent", text = "accentText" } },
  chip = { height = 22, padding = 10, font = "GameFontHighlightSmall", bordered = true,
    off = { fill = "clear", text = "muted", border = "border" },
    on = { fill = "chipOn", text = "accent", border = "accent" } },
  plain = { height = 24, padding = 10, font = "GameFontHighlightSmall", bordered = true,
    off = { fill = "clear", text = "muted", border = "border" },
    on = { fill = "selected", text = "text", border = "border" } },
}

---Pinta un marco con un color plano que lo cubre entero.
---@param frame table
---@param color number[] Color RGBA de Theme.COLORS.
---@param layer string|nil Capa de dibujo; BACKGROUND por defecto.
---@return table texture
function Theme.fill(frame, color, layer)
  local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
  texture:SetAllPoints(frame)
  texture:SetColorTexture(unpack(color))
  return texture
end

---Dibuja una línea recta de 1 píxel pegada a un borde del marco.
---@param frame table
---@param color number[]
---@param side string "TOP", "BOTTOM", "LEFT" o "RIGHT".
---@return table texture
function Theme.line(frame, color, side)
  local texture = frame:CreateTexture(nil, "BORDER")
  texture:SetColorTexture(unpack(color))
  local horizontal = side == "TOP" or side == "BOTTOM"
  local first = horizontal and side .. "LEFT" or "TOP" .. side
  local second = horizontal and side .. "RIGHT" or "BOTTOM" .. side
  texture:SetPoint(first, frame, first)
  texture:SetPoint(second, frame, second)
  if horizontal then
    texture:SetHeight(1)
  else
    texture:SetWidth(1)
  end
  return texture
end

---Rodea un marco con un borde de 1 píxel y devuelve sus cuatro líneas.
---@param frame table
---@param color number[]
---@return table[] lines
function Theme.border(frame, color)
  local lines = {}
  for index, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    lines[index] = Theme.line(frame, color, side)
  end
  return lines
end

---Cambia los colores de un botón plano según esté elegido o no.
---@param button table Botón creado con Theme.button.
---@param selected boolean
function Theme.select(button, selected)
  local look = selected and button.style.on or button.style.off
  button.selected = selected
  button.background:SetColorTexture(unpack(Theme.COLORS[look.fill]))
  button.label:SetTextColor(unpack(Theme.COLORS[look.text]))
  for _, line in ipairs(button.edges) do
    line:SetColorTexture(unpack(Theme.COLORS[look.border]))
  end
end

---Crea un botón plano con fondo, texto y resaltado al pasar el ratón; su ancho se ajusta al texto.
---@param parent table
---@param kind string Estilo: "nav", "segment", "chip" o "plain".
---@param role string Nombre con el que se reconoce el botón.
---@param text string Texto ya traducido.
---@param onClick fun(button: table)
---@return table button
function Theme.button(parent, kind, role, text, onClick)
  local style = STYLES[kind]
  local button = CreateFrame("Button", nil, parent)
  button.role, button.style = role, style
  button.background = Theme.fill(button, Theme.COLORS.clear)
  button.edges = style.bordered and Theme.border(button, Theme.COLORS.border) or {}
  Theme.fill(button, Theme.COLORS.hover, "HIGHLIGHT")
  button.label = button:CreateFontString(nil, "OVERLAY", style.font)
  button.label:SetPoint(kind == "nav" and "LEFT" or "CENTER", button, kind == "nav" and "LEFT" or "CENTER",
    kind == "nav" and style.padding or 0, 0)
  button:SetFontString(button.label)
  button:SetText(text)
  button:SetSize(button.label:GetStringWidth() + style.padding * 2, style.height)
  button:SetScript("OnClick", onClick)
  Theme.select(button, false)
  return button
end

---Coloca botones de izquierda a derecha y salta de línea cuando no caben en el ancho.
---@param buttons table[]
---@param parent table
---@param left number Margen izquierdo dentro del padre.
---@param top number Distancia desde el borde superior del padre.
---@param width number Ancho disponible.
---@param gap number Separación entre botones y entre líneas.
---@return number bottom Distancia desde el borde superior hasta debajo de la última línea.
function Theme.flow(buttons, parent, left, top, width, gap)
  local x, y, lineHeight = 0, top, 0
  for _, button in ipairs(buttons) do
    local buttonWidth, buttonHeight = button:GetWidth(), button:GetHeight()
    if x > 0 and x + buttonWidth > width then
      x, y, lineHeight = 0, y + lineHeight + gap, 0
    end
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", left + x, -y)
    x = x + buttonWidth + gap
    lineHeight = math.max(lineHeight, buttonHeight)
  end
  return y + lineHeight
end

ns.Theme = Theme
