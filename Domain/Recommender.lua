local _, ns = ...

---@class ElixiraRecommendation
---@field slot string
---@field item ElixiraConsumable
---@field score number
---@field best boolean|nil true si es el mejor de su slot; solo lo rellena Recommender.ranked.

---@class ElixiraVerdict
---@field kind "recommended"|"outclassed"|"notUseful"|"unusable"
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

---Indica si a es mejor candidato que b: más puntuación, luego menor nivel requerido, luego menor id.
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
  if a.item.minLevel ~= b.item.minLevel then
    return a.item.minLevel < b.item.minLevel
  end
  return a.item.id < b.item.id
end

---Recomienda el mejor consumible de cada slot para el perfil (RF2, RF3).
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return table<string, ElixiraRecommendation> recommendations Por slot; los slots sin nada útil no aparecen.
function Recommender.recommend(profile, catalog, statWeights)
  local weights = Recommender.weightsFor(statWeights, profile)
  local best = {}
  for _, consumable in ipairs(ns.Catalog.recommendable(catalog, profile)) do
    local candidate = {
      slot = ns.Catalog.slotOf(consumable),
      item = consumable,
      score = Recommender.score(consumable, weights, profile),
    }
    if candidate.score > 0 and isBetter(candidate, best[candidate.slot]) then
      best[candidate.slot] = candidate
    end
  end
  return best
end

---Lista los consumibles útiles, usables y a su alcance, por slot y de mejor a peor, marcando el mejor de cada slot.
---@param profile ElixiraProfile
---@param catalog ElixiraConsumable[]
---@param statWeights table
---@return ElixiraRecommendation[] ranked Ordenados por slot y, dentro del slot, del mejor al peor.
function Recommender.ranked(profile, catalog, statWeights)
  local weights = Recommender.weightsFor(statWeights, profile)
  local ranked = {}
  for _, consumable in ipairs(ns.Catalog.recommendable(catalog, profile)) do
    local score = Recommender.score(consumable, weights, profile)
    if score > 0 then
      ranked[#ranked + 1] = { slot = ns.Catalog.slotOf(consumable), item = consumable, score = score }
    end
  end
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

---Dice qué opina Elixira de un objeto para el tooltip (RF4).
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
  local score = Recommender.score(consumable, Recommender.weightsFor(statWeights, profile), profile)
  if score <= 0 then
    return { kind = "notUseful" }
  end
  local best = Recommender.recommend(profile, catalog, statWeights)[ns.Catalog.slotOf(consumable)]
  if not best or best.item.id == itemId or score > best.score then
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
