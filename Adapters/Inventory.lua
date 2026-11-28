local _, ns = ...

local Inventory = {}

local BACKPACK = 0

---Cuenta los objetos de la mochila y las bolsas equipadas.
---@return table<number, number> counts Cantidad por id de objeto.
function Inventory.counts()
  local counts = {}
  for bag = BACKPACK, NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.itemID then
        counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1)
      end
    end
  end
  return counts
end

ns.Inventory = Inventory
