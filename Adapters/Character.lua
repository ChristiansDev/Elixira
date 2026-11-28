local _, ns = ...

local Character = {}

local FACTIONS = {
  Alliance = true,
  Horde = true,
}

---Lee los puntos gastados en un árbol.
---Acepta la firma antigua (name, icon, points) y la nueva (id, name, description, icon, points).
---@param tab number Índice del árbol.
---@param group number Grupo de talentos activo.
---@return number points
local function pointsInTab(tab, group)
  local _, _, third, _, fifth = GetTalentTabInfo(tab, false, false, group)
  if type(third) == "number" then
    return third
  end
  return tonumber(fifth) or 0
end

---Lee los árboles de talentos del grupo activo (especialización dual desde nivel 40).
---Si el cliente no tiene la API de árboles, devuelve una lista vacía y la especialización queda sin detectar.
---@param class string Clase del personaje.
---@return ElixiraTalentTab[] tabs
function Character.talentTabs(class)
  if not (GetNumTalentTabs and GetTalentTabInfo) then
    return {}
  end
  local keys = ns.Profile.SPECS[class] or {}
  local group = GetActiveTalentGroup and GetActiveTalentGroup() or 1
  local tabs = {}
  for tab = 1, math.min(GetNumTalentTabs(), #keys) do
    tabs[#tabs + 1] = { key = keys[tab], points = pointsInTab(tab, group) }
  end
  return tabs
end

local DRUID_WITH_GUARDIAN = { "balance", "feral", "feral", "restoration" }

---Lee la especialización elegida en el cliente moderno de WoW Forever (C_SpecializationInfo).
---Si el druida tiene cuatro especializaciones, guardián cuenta como feral.
---@param class string Clase del personaje.
---@return string|nil spec La especialización, o nil si el cliente no la informa o no hay ninguna elegida.
function Character.activeSpec(class)
  local api = C_SpecializationInfo
  if not (api and api.GetSpecialization) then
    return nil
  end
  local index = api.GetSpecialization()
  local keys = ns.Profile.SPECS[class] or {}
  if class == "DRUID" and GetNumSpecializations and GetNumSpecializations() == 4 then
    keys = DRUID_WITH_GUARDIAN
  end
  return index and keys[index]
end

---Construye el perfil del jugador con los datos actuales del cliente (RF1).
---Una especialización elegida que no es de su clase se ignora.
---@param options { forcedSpec: string|nil }|nil Ajustes del jugador.
---@return ElixiraProfile profile
function Character.profile(options)
  local _, class = UnitClass("player")
  local faction = UnitFactionGroup("player")
  local forcedSpec = options and options.forcedSpec
  return ns.Profile.new({
    class = class,
    level = UnitLevel("player"),
    faction = FACTIONS[faction] and faction or nil,
    tabs = Character.talentTabs(class),
    activeSpec = Character.activeSpec(class),
    forcedSpec = ns.Profile.isSpecOf(class, forcedSpec) and forcedSpec or nil,
    professions = ns.Professions.skills(),
  })
end

ns.Character = Character
