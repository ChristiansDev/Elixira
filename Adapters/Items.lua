local _, ns = ...

---@class ElixiraItemInfo
---@field id number
---@field name string Nombre traducido por el cliente.
---@field icon number|string

local Items = {}

local cache = {}

---Pide el nombre y el icono de un objeto y llama al callback cuando el cliente los tiene (RF8).
---Si el objeto ya está cargado, responde al momento; si el id no existe en el cliente, no llama nunca.
---@param itemId number
---@param callback fun(info: ElixiraItemInfo)
function Items.load(itemId, callback)
  if cache[itemId] then
    callback(cache[itemId])
    return
  end
  local item = Item:CreateFromItemID(itemId)
  if item:IsItemEmpty() then
    return
  end
  item:ContinueOnItemLoad(function()
    cache[itemId] = { id = itemId, name = item:GetItemName(), icon = item:GetItemIcon() }
    callback(cache[itemId])
  end)
end

---Devuelve el nombre de un objeto si ya se cargó con Items.load.
---@param itemId number
---@return string|nil
function Items.cachedName(itemId)
  local info = cache[itemId]
  return info and info.name
end

ns.Items = Items
