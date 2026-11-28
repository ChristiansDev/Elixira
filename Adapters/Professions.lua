local _, ns = ...

local Professions = {}

Professions.SPELLS = {
  alchemy = 2259,
  blacksmithing = 2018,
  cooking = 2550,
  enchanting = 7411,
  firstAid = 3273,
}

Professions.SKILL_LINES = {
  [129] = "firstAid",
  [164] = "blacksmithing",
  [171] = "alchemy",
  [185] = "cooking",
  [333] = "enchanting",
  [2937] = "alchemy",
  [2938] = "blacksmithing",
  [2939] = "cooking",
  [2940] = "enchanting",
  [2942] = "firstAid",
}

---Devuelve el nombre traducido de un hechizo con la API que tenga el cliente.
---@param spellId number
---@return string|nil name
local function spellName(spellId)
  if C_Spell and C_Spell.GetSpellName then
    return C_Spell.GetSpellName(spellId)
  end
  return GetSpellInfo and (GetSpellInfo(spellId))
end

---Asocia el nombre traducido de cada profesión con su clave, usando el nombre del hechizo base que da el cliente.
---@return table<string, string> keyByName
local function keysByLocalizedName()
  local keys = {}
  for key, spellId in pairs(Professions.SPELLS) do
    local name = spellName(spellId)
    if name then
      keys[name] = key
    end
  end
  return keys
end

---Devuelve el nombre traducido de una profesión.
---@param key string Clave de profesión, por ejemplo "alchemy".
---@return string name El nombre del cliente, o la propia clave si no se conoce.
function Professions.localizedName(key)
  local spellId = Professions.SPELLS[key]
  return (spellId and spellName(spellId)) or key
end

---Agrupa valores de retorno en una tabla que conserva los nil intermedios en su campo n.
---@param ... any
---@return table values
local function pack(...)
  return { n = select("#", ...), ... }
end

---Lee el nivel de las profesiones con la API moderna (GetProfessions), por id de línea de habilidad.
---@return table<string, number> skills Nivel por clave de profesión.
local function modernSkills()
  local skills = {}
  local indexes = pack(GetProfessions())
  for slot = 1, indexes.n do
    local index = indexes[slot]
    if index then
      local _, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
      local key = Professions.SKILL_LINES[skillLine]
      if key then
        skills[key] = rank
      end
    end
  end
  return skills
end

---Lee el nivel de las profesiones con la API de Classic (líneas de habilidad), por nombre traducido.
---@return table<string, number> skills Nivel por clave de profesión.
local function classicSkills()
  local skills = {}
  local keys = keysByLocalizedName()
  for index = 1, GetNumSkillLines() do
    local name, isHeader, _, rank = GetSkillLineInfo(index)
    local key = keys[name]
    if key and not isHeader then
      skills[key] = rank
    end
  end
  return skills
end

---Lee el nivel de habilidad de las profesiones que fabrican consumibles con la API que tenga el cliente.
---@return table<string, number> skills Nivel por clave de profesión; vacía si el cliente no tiene ninguna API conocida.
function Professions.skills()
  if GetProfessions and GetProfessionInfo then
    return modernSkills()
  end
  if GetNumSkillLines and GetSkillLineInfo then
    return classicSkills()
  end
  return {}
end

---Extrae el id de objeto de un enlace de objeto.
---@param link string|nil
---@return number|nil
local function itemIdFromLink(link)
  return link and tonumber(link:match("item:(%d+)"))
end

---Guarda los objetos que fabrican las recetas de una ventana de profesión abierta.
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
---@param key string|nil Clave de la profesión de la ventana; si es nil no se guarda nada.
---@param count number Número de filas de la ventana.
---@param rowAt fun(index: number): string|nil, string|nil Devuelve el tipo de fila y el enlace del objeto.
local function scan(store, key, count, rowAt)
  if not key then
    return
  end
  local known = {}
  for index = 1, count do
    local kind, link = rowAt(index)
    local itemId = kind ~= "header" and itemIdFromLink(link)
    if itemId then
      known[itemId] = true
    end
  end
  store[key] = known
end

---Guarda las recetas aprendidas con la API moderna (C_TradeSkillUI).
---Ignora la ventana si aún no cargó o si es la profesión enlazada de otro jugador.
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
---@param api table C_TradeSkillUI del cliente.
local function scanModernTradeSkill(store, api)
  if api.IsTradeSkillReady and not api.IsTradeSkillReady() then
    return
  end
  if api.IsTradeSkillLinked and api.IsTradeSkillLinked() then
    return
  end
  local info = api.GetBaseProfessionInfo()
  local key = info and Professions.SKILL_LINES[info.professionID]
  if not key then
    return
  end
  local known = {}
  for _, recipeId in ipairs(api.GetAllRecipeIDs() or {}) do
    local recipe = api.GetRecipeInfo(recipeId)
    local schematic = recipe and recipe.learned and api.GetRecipeSchematic(recipeId, false)
    if schematic and schematic.outputItemID then
      known[schematic.outputItemID] = true
    end
  end
  store[key] = known
end

---Guarda las recetas conocidas de la ventana de profesión (TRADE_SKILL_SHOW) con la API que tenga el cliente.
---En Classic las recetas solo se pueden leer con la ventana abierta, por eso se guardan por personaje.
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
function Professions.scanTradeSkill(store)
  local api = C_TradeSkillUI
  if api and api.GetAllRecipeIDs and api.GetRecipeInfo and api.GetRecipeSchematic and api.GetBaseProfessionInfo then
    scanModernTradeSkill(store, api)
    return
  end
  if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillItemLink) then
    return
  end
  scan(store, keysByLocalizedName()[GetTradeSkillLine()], GetNumTradeSkills(), function(index)
    local _, kind = GetTradeSkillInfo(index)
    return kind, GetTradeSkillItemLink(index)
  end)
end

---Guarda las recetas conocidas de la ventana de encantamiento, que en Classic usa la API de Craft (CRAFT_SHOW).
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
function Professions.scanCraft(store)
  if not (GetCraftDisplaySkillLine and GetNumCrafts and GetCraftInfo and GetCraftItemLink) then
    return
  end
  scan(store, keysByLocalizedName()[GetCraftDisplaySkillLine()], GetNumCrafts(), function(index)
    local _, _, kind = GetCraftInfo(index)
    return kind, GetCraftItemLink(index)
  end)
end

ns.Professions = Professions
