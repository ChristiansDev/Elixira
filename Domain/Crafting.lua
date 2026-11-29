local _, ns = ...

---@class ElixiraReagent
---@field id number Id del objeto material.
---@field count number Cantidad.

---@class ElixiraCraft
---@field profession string Clave de profesión, por ejemplo "alchemy".
---@field skill number Habilidad mínima para aprender la receta.
---@field recipe number|nil Objeto de receta que la enseña; nil si se aprende de otra forma, como con el instructor.
---@field reagents ElixiraReagent[] Materiales por fabricación.

---@class ElixiraCraftStatus
---@field kind "canCraft"|"availableForSkill"
---@field missing ElixiraReagent[]|nil Materiales que faltan en las bolsas, solo si kind es "canCraft".
---@field profession string|nil Profesión que alcanza la receta, solo si kind es "availableForSkill".

---@class ElixiraCraftDetail
---@field profession string
---@field skill number
---@field recipe number|nil
---@field reagents { id: number, count: number, owned: number }[] Materiales con lo que hay en las bolsas.
---@field vendors table[]|nil Vendedores conocidos de la receta, si el jugador aún no la conoce (RV6).

local Crafting = {}

---Calcula los materiales que faltan en las bolsas para una fabricación, ordenados por id.
---@param reagents ElixiraReagent[]
---@param inventory table<number, number> Cantidad por id de objeto en las bolsas.
---@return ElixiraReagent[]
local function missingReagents(reagents, inventory)
  local missing = {}
  for _, reagent in ipairs(reagents) do
    local lacking = reagent.count - (inventory[reagent.id] or 0)
    if lacking > 0 then
      missing[#missing + 1] = { id = reagent.id, count = lacking }
    end
  end
  table.sort(missing, function(a, b)
    return a.id < b.id
  end)
  return missing
end

---Indica si el jugador conoce la receta de un objeto para una profesión.
---Una profesión sin datos guardados cuenta como receta no conocida.
---@param knownRecipes table<string, table<number, boolean>>
---@param profession string
---@param itemId number
---@return boolean
function Crafting.knows(knownRecipes, profession, itemId)
  local known = knownRecipes[profession]
  return known ~= nil and known[itemId] == true
end

---Indica si el jugador puede fabricar un consumible con alguna de sus profesiones (RF9).
---Si conoce una de sus recetas devuelve "canCraft" con los materiales que faltan; si su habilidad alcanza una
---pero no la conoce, o nunca abrió la ventana de la profesión, devuelve "availableForSkill" con esa profesión.
---@param consumable ElixiraConsumable
---@param profile ElixiraProfile
---@param knownRecipes table<string, table<number, boolean>> Objetos fabricables conocidos por profesión.
---@param inventory table<number, number> Cantidad por id de objeto en las bolsas.
---@return ElixiraCraftStatus|nil status nil si sus profesiones no lo fabrican o aún no les alcanza.
function Crafting.status(consumable, profile, knownRecipes, inventory)
  local available
  for _, craft in ipairs(consumable.crafts or {}) do
    local skill = profile.professions[craft.profession]
    if skill and Crafting.knows(knownRecipes, craft.profession, consumable.id) then
      return { kind = "canCraft", missing = missingReagents(craft.reagents, inventory) }
    end
    if skill and skill >= craft.skill and not available then
      available = { kind = "availableForSkill", profession = craft.profession }
    end
  end
  return available
end

---Describe cómo se fabrica un consumible: cada receta con su objeto de receta y sus materiales.
---@param consumable ElixiraConsumable
---@param inventory table<number, number> Cantidad por id de objeto en las bolsas.
---@return ElixiraCraftDetail[] details Vacía si no se fabrica.
function Crafting.details(consumable, inventory)
  local details = {}
  for index, craft in ipairs(consumable.crafts or {}) do
    local reagents = {}
    for position, reagent in ipairs(craft.reagents) do
      reagents[position] = { id = reagent.id, count = reagent.count, owned = inventory[reagent.id] or 0 }
    end
    details[index] = { profession = craft.profession, skill = craft.skill, recipe = craft.recipe, reagents = reagents }
  end
  return details
end

ns.Crafting = Crafting
