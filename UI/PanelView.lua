local _, ns = ...

---@class ElixiraPanelState
---@field category string "all" o una categoría del catálogo.
---@field query string Texto del buscador.
---@field onlyBest boolean Muestra solo el mejor de cada slot.
---@field inBags boolean Muestra solo lo que hay en las bolsas.
---@field craftable boolean Muestra solo lo que el jugador sabe fabricar.

---@class ElixiraPanelSection
---@field category string
---@field rows ElixiraPanelRow[]

---@class ElixiraPanelList
---@field sections ElixiraPanelSection[] Grupos por categoría, en el orden de las chips (RF15).
---@field total number Filas visibles en todas las secciones.

local PanelView = {}

PanelView.CATEGORIES = { "all", "potion", "elixir", "flask", "scroll", "food", "bandage", "weaponBuff" }

---Devuelve el estado con el que se abre el panel: todas las categorías y solo lo mejor.
---@return ElixiraPanelState
function PanelView.defaultState()
  return { category = "all", query = "", onlyBest = true, inBags = false, craftable = false }
end

---Devuelve un estado que lo muestra todo, sin pestaña, búsqueda ni filtros, como en Resistencias (RF20).
---@return ElixiraPanelState
function PanelView.allState()
  return { category = "all", query = "", onlyBest = false, inBags = false, craftable = false }
end

---Dice si una fila pasa la pestaña, el buscador y los filtros del estado.
---@param row ElixiraPanelRow
---@param state ElixiraPanelState
---@param query string Texto buscado ya en minúsculas.
---@return boolean
local function matches(row, state, query)
  if state.category ~= "all" and row.category ~= state.category then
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

---Devuelve la posición de una categoría en las chips; las desconocidas van al final.
---@param category string
---@return number
local function categoryOrder(category)
  for index, known in ipairs(PanelView.CATEGORIES) do
    if known == category then
      return index
    end
  end
  return #PanelView.CATEGORIES + 1
end

---Filtra las filas según el estado y las agrupa por categoría, manteniendo su orden dentro de cada grupo (RF15).
---@param rows ElixiraPanelRow[]
---@param state ElixiraPanelState
---@return ElixiraPanelList
function PanelView.view(rows, state)
  local query = string.lower(state.query or "")
  local sections, byCategory, total = {}, {}, 0
  for _, row in ipairs(rows) do
    if matches(row, state, query) then
      local category = row.category or "other"
      local section = byCategory[category]
      if not section then
        section = { category = category, rows = {}, order = categoryOrder(category), first = #sections }
        byCategory[category] = section
        sections[#sections + 1] = section
      end
      section.rows[#section.rows + 1] = row
      total = total + 1
    end
  end
  table.sort(sections, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.first < b.first
  end)
  for index, section in ipairs(sections) do
    sections[index] = { category = section.category, rows = section.rows }
  end
  return { sections = sections, total = total }
end

ns.PanelView = PanelView
