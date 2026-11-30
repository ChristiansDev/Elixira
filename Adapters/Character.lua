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

---Lee los nodos del árbol de talentos activo de C_Traits con su posición y los puntos comprados.
---@return { posX: number, ranks: number }[] nodes Vacía si el cliente no tiene configuración activa.
local function traitNodes()
  local configId = C_ClassTalents.GetActiveConfigID()
  local config = configId and C_Traits.GetConfigInfo(configId)
  local treeId = config and config.treeIDs and config.treeIDs[1]
  local nodes = {}
  if not treeId then
    return nodes
  end
  for _, nodeId in ipairs(C_Traits.GetTreeNodes(treeId) or {}) do
    local info = C_Traits.GetNodeInfo(configId, nodeId)
    if info and info.posX then
      nodes[#nodes + 1] = { posX = info.posX, ranks = info.ranksPurchased or 0 }
    end
  end
  return nodes
end

---Lee los árboles de talentos del grupo activo (especialización dual desde nivel 40).
---En WoW Forever los árboles vienen juntos en C_Traits y se separan por la posición de cada nodo.
---Si el cliente no tiene ninguna de las dos API, devuelve una lista vacía y la especialización queda sin detectar.
---@param class string Clase del personaje.
---@return ElixiraTalentTab[] tabs
function Character.talentTabs(class)
  local keys = ns.Profile.SPECS[class] or {}
  if not (GetNumTalentTabs and GetTalentTabInfo) then
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits then
      return ns.Profile.tabsFromPositions(keys, traitNodes())
    end
    return {}
  end
  local group = GetActiveTalentGroup and GetActiveTalentGroup() or 1
  local tabs = {}
  for tab = 1, math.min(GetNumTalentTabs(), #keys) do
    tabs[#tabs + 1] = { key = keys[tab], points = pointsInTab(tab, group) }
  end
  return tabs
end

---@class ElixiraIdentity
---@field name string|nil
---@field level number

---Lee el nombre del personaje con su apellido de WoW Forever, salvo que el jugador lo oculte en sus opciones.
---UnitPVPName devuelve el nombre y el apellido juntos, por ejemplo "El Apice"; UnitName solo el nombre.
---@return string|nil
local function displayName()
  local showSurname = C_PlayerInfo and C_PlayerInfo.ShouldDisplaySurname and C_PlayerInfo.ShouldDisplaySurname()
  if showSurname and UnitPVPName then
    return UnitPVPName("player")
  end
  return UnitName("player")
end

---Lee el nombre, con apellido si lo hay, y el nivel del personaje para el título del panel (RF11).
---@return ElixiraIdentity
function Character.identity()
  return { name = displayName(), level = UnitLevel("player") }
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
    forcedSpec = ns.Profile.isSpecOf(class, forcedSpec) and forcedSpec or nil,
    professions = ns.Professions.skills(),
  })
end

ns.Character = Character
