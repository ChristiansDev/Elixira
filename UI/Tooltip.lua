local _, ns = ...

local Tooltip = {}

---Extrae el id de objeto de un enlace.
---@param link string|nil
---@return number|nil
local function itemIdFromLink(link)
  return link and tonumber(link:match("item:(%d+)"))
end

---Engancha los tooltips de objetos para añadir las líneas de Elixira al final, sin reemplazar nada (RF4).
---Usa TooltipDataProcessor si el cliente lo tiene, o el script OnTooltipSetItem si no.
---@param linesFor fun(itemId: number): ElixiraLine[] Líneas en caché por objeto.
---@param enabled fun(): boolean Indica si el jugador tiene activado el tooltip.
function Tooltip.install(linesFor, enabled)
  ---@param tooltip table
  ---@param itemId number|nil
  local function addLines(tooltip, itemId)
    if not itemId or not enabled() then
      return
    end
    for _, line in ipairs(linesFor(itemId)) do
      local color = ns.Format.COLORS[line.color]
      tooltip:AddLine(line.text, color[1], color[2], color[3], true)
    end
  end

  if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
      addLines(tooltip, data and data.id)
    end)
    return
  end
  for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
    tooltip:HookScript("OnTooltipSetItem", function(self)
      local _, link = self:GetItem()
      addLines(self, itemIdFromLink(link))
    end)
  end
end

ns.Tooltip = Tooltip
