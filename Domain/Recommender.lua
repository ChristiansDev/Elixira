local _, ns = ...

---@class ElixiraRecommendation
---@field slot string
---@field item ElixiraConsumable
---@field score number Puntuación para la especialización activa.
---@field classScore number Puntuación para cualquier especialización de la clase.
---@field best boolean|nil true si es el mejor de su slot; solo lo rellena Recommender.ranked.

---@class ElixiraVerdict
---@field kind "recommended"|"outclassed"|"notUseful"|"unusable"|"resistance"
---@field by ElixiraConsumable|nil Consumible que lo supera, solo si kind es "outclassed".

---@class ElixiraUpgrade
---@field slot string
---@field item ElixiraConsumable
---@field previous ElixiraConsumable|nil Lo que se recomendaba antes, o nil si el slot es nuevo.

local Recommender = {}

---Elige los pesos de estadísticas del perfil: los de su especialización o, si faltan, los de subida de nivel.
---@param statWeights table<string, table<string, table<string, number>>>
---@param profile ElixiraProfile
---@return table<string, number>
function Recommender.weightsFor(statWeights, profile)
  local byClass = statWeights[profile.class] or {}
  return (profile.spec and byClass[profile.spec]) or byClass.leveling or {}
end

---Puntúa un consumible: suma de peso por cantidad si sube estadísticas, o la recuperación útil si no.
---@param consumable ElixiraConsumable
---@param weights table<string, number>
---@param profile ElixiraProfile
---@return number score Cero significa que no aporta al perfil.
function Recommender.score(consumable, weights, profile)
  local score = 0
  if consumable.effects then
    for stat, amount in pairs(consumable.effects) do
      score = score + (weights[stat] or 0) * amount
    end
    return score
  end
  local restore = consumable.restore or {}
  score = restore.health or 0
  if ns.Profile.usesMana(profile) then
    score = score + (restore.mana or 0)
  end
  return score
end

---Une los pesos de todos los perfiles de la clase tomando el mayor peso de cada estadística (RF18).
---@param statWeights table<string, table<string, table<string, number>>>
---@param class string
---@return table<string, number>
function Recommender.classWeightsFor(statWeights, class)
  local merged = {}
  for _, weights in pairs(statWeights[class] or {}) do
    for stat, weight in pairs(weights) do
      merged[stat] = math.max(merged[stat] or 0, weight)
    end
  end
  return merged
end

---Indica si a es mejor candidato que b: más puntuación de la especialización, luego de la clase,
---luego menor nivel requerido, luego menor id.
---@param a ElixiraRecommendation
---@param b ElixiraRecommendation|nil
---@return boolean
local function isBetter(a, b)
  if not b then
    return true
  end
  if a.score ~= b.score then
    return a.score > b.score
  end
  if a.classScore ~= b.classScore then
    return a.classScore > b.classScore
  end
  if a.item.minLevel ~= b.item.minLevel then
    return a.item.minLevel < b.item.minLevel
  end
  return a.item.id < b.item.id
end

---Puntúa los consumibles usables y a su alcance que sirven a alguna especialización de la clase (RF18).
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return ElixiraRecommendation[] candidates Sin orden.
local function candidates(profile, catalog, statWeights)
  local specWeights = Recommender.weightsFor(statWeights, profile)
  local classWeights = Recommender.classWeightsFor(statWeights, profile.class)
  local list = {}
  for _, consumable in ipairs(ns.Catalog.recommendable(catalog, profile)) do
    local classScore = Recommender.score(consumable, classWeights, profile)
    if classScore > 0 then
      list[#list + 1] = {
        slot = ns.Catalog.slotOf(consumable),
        item = consumable,
        score = Recommender.score(consumable, specWeights, profile),
        classScore = classScore,
      }
    end
  end
  return list
end

---Recomienda el mejor consumible de cada slot para el perfil (RF2, RF3, RF18).
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return table<string, ElixiraRecommendation> recommendations Por slot; sin los slots que no sirven a la clase.
function Recommender.recommend(profile, catalog, statWeights)
  local best = {}
  for _, candidate in ipairs(candidates(profile, catalog, statWeights)) do
    if isBetter(candidate, best[candidate.slot]) then
      best[candidate.slot] = candidate
    end
  end
  return best
end

---Lista los consumibles útiles para la clase, usables y a su alcance, por slot y de mejor a peor,
---marcando el mejor de cada slot.
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return ElixiraRecommendation[] ranked Ordenados por slot y, dentro del slot, del mejor al peor.
function Recommender.ranked(profile, catalog, statWeights)
  local ranked = candidates(profile, catalog, statWeights)
  table.sort(ranked, function(a, b)
    if a.slot ~= b.slot then
      return a.slot < b.slot
    end
    return isBetter(a, b)
  end)
  for index, entry in ipairs(ranked) do
    entry.best = index == 1 or ranked[index - 1].slot ~= entry.slot
  end
  return ranked
end

---Dice qué opina Elixira de un objeto para el tooltip (RF4); la protección elemental es "resistance" (CA20.9).
---@param itemId number
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return ElixiraVerdict|nil verdict nil si el objeto no es un consumible conocido.
function Recommender.verdict(itemId, profile, catalog, statWeights)
  local consumable = ns.Catalog.byId(catalog)[itemId]
  if not consumable then
    return nil
  end
  if not ns.Catalog.isUsable(consumable, profile) then
    return { kind = "unusable" }
  end
  local candidate = {
    item = consumable,
    score = Recommender.score(consumable, Recommender.weightsFor(statWeights, profile), profile),
    classScore = Recommender.score(consumable, Recommender.classWeightsFor(statWeights, profile.class), profile),
  }
  if candidate.classScore <= 0 then
    return { kind = ns.Resistances.isOnly(consumable) and "resistance" or "notUseful" }
  end
  local best = Recommender.recommend(profile, catalog, statWeights)[ns.Catalog.slotOf(consumable)]
  if not best or best.item.id == itemId or isBetter(candidate, best) then
    return { kind = "recommended" }
  end
  return { kind = "outclassed", by = best.item }
end

---Compara las recomendaciones antes y después de subir de nivel y devuelve solo las mejoras (RF6).
---@param profile ElixiraProfile Perfil en el nivel anterior.
---@param newLevel number
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return ElixiraUpgrade[] upgrades Ordenadas por slot; vacía si no hay mejoras.
function Recommender.upgrades(profile, newLevel, catalog, statWeights)
  local before = Recommender.recommend(profile, catalog, statWeights)
  local after = Recommender.recommend(ns.Profile.atLevel(profile, newLevel), catalog, statWeights)
  local upgrades = {}
  for slot, rec in pairs(after) do
    local previous = before[slot] and before[slot].item
    if not previous or previous.id ~= rec.item.id then
      upgrades[#upgrades + 1] = { slot = slot, item = rec.item, previous = previous }
    end
  end
  table.sort(upgrades, function(a, b)
    return a.slot < b.slot
  end)
  return upgrades
end

ns.Recommender = Recommender
