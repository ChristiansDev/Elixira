local _, ns = ...

---@class ElixiraPanelState
---@field category string "all" o una categoría del catálogo.
---@field mode string Modo de juego (RF10).
---@field query string Texto del buscador.
---@field onlyBest boolean Muestra solo el mejor de cada slot.
---@field inBags boolean Muestra solo lo que hay en las bolsas.
---@field craftable boolean Muestra solo lo que el jugador sabe fabricar.
---@field page number Página pedida, empezando en 1.

---@class ElixiraPanelPage
---@field rows ElixiraPanelRow[] Filas de la página.
---@field page number Página mostrada, ya corregida.
---@field pages number Total de páginas; al menos 1.

local PanelView = {}

PanelView.PAGE_SIZE = 20
PanelView.CATEGORIES = { "all", "potion", "elixir", "flask", "scroll", "food", "bandage", "weaponBuff" }

---Devuelve el estado con el que se abre el panel: todos los modos y categorías, y solo lo mejor.
---@return ElixiraPanelState
function PanelView.defaultState()
  return { category = "all", mode = "all", query = "", onlyBest = true, inBags = false, craftable = false, page = 1 }
end

---Dice si una fila pasa el modo, la pestaña, el buscador y los filtros del estado.
---@param row ElixiraPanelRow
---@param state ElixiraPanelState
---@param query string Texto buscado ya en minúsculas.
---@return boolean
local function matches(row, state, query)
  if state.category ~= "all" and row.category ~= state.category then
    return false
  end
  if not ns.Modes.includes(state.mode, row) then
    return false
  end
  if state.onlyBest and not row.best then
    return false
  end
  if state.inBags and (row.ownedCount or 0) <= 0 then
    return false
  end
  if state.craftable and not row.craftable then
    return false
  end
  return query == "" or string.find(string.lower(row.name or ""), query, 1, true) ~= nil
end

---Filtra las filas según el estado y devuelve la página pedida, corrigiéndola si se sale del rango.
---@param rows ElixiraPanelRow[]
---@param state ElixiraPanelState
---@return ElixiraPanelPage
function PanelView.view(rows, state)
  local query = string.lower(state.query or "")
  local filtered = {}
  for _, row in ipairs(rows) do
    if matches(row, state, query) then
      filtered[#filtered + 1] = row
    end
  end
  local pages = math.max(1, math.ceil(#filtered / PanelView.PAGE_SIZE))
  local page = math.min(math.max(state.page or 1, 1), pages)
  local first = (page - 1) * PanelView.PAGE_SIZE
  local visible = {}
  for index = first + 1, math.min(first + PanelView.PAGE_SIZE, #filtered) do
    visible[#visible + 1] = filtered[index]
  end
  return { rows = visible, page = page, pages = pages }
end

ns.PanelView = PanelView
