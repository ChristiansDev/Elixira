local addonName, ns = ...

local Minimap = {}

local ICON = "Interface\\AddOns\\Elixira\\Media\\icon"

local dbIcon

---Crea el lanzador de LibDataBroker y el icono del minimapa con LibDBIcon (RF5).
---Si las librerías no están (por ejemplo en desarrollo sin empaquetar), no hace nada.
---@param db ElixiraMinimapSettings Ajustes del icono; LibDBIcon guarda en ellos la posición.
---@param onClick fun() Abre o cierra el panel.
---@return boolean installed
function Minimap.install(db, onClick)
  local broker = LibStub and LibStub("LibDataBroker-1.1", true)
  local icon = LibStub and LibStub("LibDBIcon-1.0", true)
  if not broker or not icon then
    return false
  end
  local launcher = broker:NewDataObject(addonName, {
    type = "launcher",
    text = addonName,
    icon = ICON,
    OnClick = function()
      onClick()
    end,
    OnTooltipShow = function(tooltip)
      tooltip:AddLine(addonName)
      tooltip:AddLine(ns.L.MINIMAP_HINT, 1, 1, 1)
    end,
  })
  icon:Register(addonName, launcher, db)
  dbIcon = icon
  return true
end

---Muestra u oculta el icono del minimapa si está instalado.
---@param hidden boolean
function Minimap.setHidden(hidden)
  if not dbIcon then
    return
  end
  if hidden then
    dbIcon:Hide(addonName)
  else
    dbIcon:Show(addonName)
  end
end

ns.Minimap = Minimap
