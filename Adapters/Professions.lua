local _, ns = ...

local Professions = {}

Professions.SPELLS = {
  alchemy = 2259,
  blacksmithing = 2018,
  cooking = 2550,
  enchanting = 7411,
  firstAid = 3273,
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

---Lee el nivel de habilidad de las profesiones que fabrican consumibles.
---Si el cliente no tiene la API de líneas de habilidad, devuelve una tabla vacía.
---@return table<string, number> skills Nivel por clave de profesión.
function Professions.skills()
  local skills = {}
  if not (GetNumSkillLines and GetSkillLineInfo) then
    return skills
  end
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

---Extrae el id de objeto de un enlace de objeto.
---@param link string|nil
---@return number|nil
local function itemIdFromLink(link)
  return link and tonumber(link:match("item:(%d+)"))
end

---Guarda los objetos que fabrican las recetas de una ventana de profesión abierta.
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
---@param lineName string|nil Nombre traducido de la profesión de la ventana.
---@param count number Número de filas de la ventana.
---@param rowAt fun(index: number): string|nil, string|nil Devuelve el tipo de fila y el enlace del objeto.
local function scan(store, lineName, count, rowAt)
  local key = keysByLocalizedName()[lineName]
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

---Guarda las recetas conocidas de la ventana de profesión (TRADE_SKILL_SHOW).
---En Classic las recetas solo se pueden leer con la ventana abierta, por eso se guardan por personaje.
---@param store table<string, table<number, boolean>> Recetas guardadas por profesión; se modifica.
function Professions.scanTradeSkill(store)
  if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillItemLink) then
    return
  end
  scan(store, GetTradeSkillLine(), GetNumTradeSkills(), function(index)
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
  scan(store, GetCraftDisplaySkillLine(), GetNumCrafts(), function(index)
    local _, _, kind = GetCraftInfo(index)
    return kind, GetCraftItemLink(index)
  end)
end

ns.Professions = Professions
