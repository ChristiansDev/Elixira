local _, ns = ...

local Modes = {}

Modes.LIST = { "all", "leveling", "pvp", "instances" }

local INCLUDED = {
  leveling = { food = true, bandage = true, potion = true, elixir = true, scroll = true, weaponBuff = true },
  pvp = {
    potion = true, bandage = true, elixir = true, flask = true, scroll = true, weaponBuff = true,
    ["food/wellFed"] = true,
  },
  instances = { potion = true, elixir = true, flask = true, scroll = true, weaponBuff = true, food = true },
}

---Indica si un valor es la clave de un modo conocido.
---@param mode any
---@return boolean
function Modes.isValid(mode)
  return mode == "all" or INCLUDED[mode] ~= nil
end

---Indica si un consumible cuenta en un modo de juego por su categoría o su slot (RF10).
---Un modo desconocido, como "all", acepta todo.
---@param mode string|nil
---@param consumable ElixiraConsumable
---@return boolean
function Modes.includes(mode, consumable)
  local included = INCLUDED[mode]
  if not included then
    return true
  end
  return included[consumable.category] == true or included[ns.Catalog.slotOf(consumable)] == true
end

ns.Modes = Modes
