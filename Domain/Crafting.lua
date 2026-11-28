local _, ns = ...

---@class ElixiraReagent
---@field id number Id del objeto material.
---@field count number Cantidad.

---@class ElixiraCraft
---@field profession string Clave de profesión, por ejemplo "alchemy".
---@field skill number Habilidad mínima para aprender la receta.
---@field reagents ElixiraReagent[] Materiales por fabricación.

---@class ElixiraCraftStatus
---@field kind "canCraft"|"availableForSkill"
---@field missing ElixiraReagent[]|nil Materiales que faltan en las bolsas, solo si kind es "canCraft".
---@field profession string|nil Profesión que alcanza la receta, solo si kind es "availableForSkill".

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

---Indica si el jugador puede fabricar un consumible con su profesión (RF9).
---Si conoce la receta devuelve "canCraft" con los materiales que faltan; si su habilidad la alcanza pero no la
---conoce, o nunca abrió la ventana de la profesión, devuelve "availableForSkill".
---@param consumable ElixiraConsumable
---@param profile ElixiraProfile
---@param knownRecipes table<string, table<number, boolean>> Objetos fabricables conocidos por profesión.
---@param inventory table<number, number> Cantidad por id de objeto en las bolsas.
---@return ElixiraCraftStatus|nil status nil si su profesión no lo fabrica o aún no le alcanza.
function Crafting.status(consumable, profile, knownRecipes, inventory)
  local craft = consumable.craft
  local skill = craft and profile.professions[craft.profession]
  if not skill then
    return nil
  end
  local known = knownRecipes[craft.profession]
  if known and known[consumable.id] then
    return { kind = "canCraft", missing = missingReagents(craft.reagents, inventory) }
  end
  if skill >= craft.skill then
    return { kind = "availableForSkill", profession = craft.profession }
  end
  return nil
end

ns.Crafting = Crafting
