local _, ns = ...

---@class ElixiraItemInfo
---@field id number
---@field name string Nombre traducido por el cliente.
---@field icon number|string
---@field link string|nil Enlace del objeto para el chat o la subasta.

local Items = {}

local cache = {}

---Pide el nombre y el icono de un objeto y llama al callback cuando el cliente los tiene (RF8).
---Si el objeto ya está cargado, responde al momento; si el id no existe o llega sin nombre, no llama nunca.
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
    local name = item:GetItemName()
    if not name then
      return
    end
    cache[itemId] = { id = itemId, name = name, icon = item:GetItemIcon(), link = item:GetItemLink() }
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

---Devuelve el enlace de un objeto si ya se cargó con Items.load.
---@param itemId number
---@return string|nil
function Items.cachedLink(itemId)
  local info = cache[itemId]
  return info and info.link
end

---Devuelve el icono de un objeto con la API que tenga el cliente.
---@param itemId number
---@return number|string|nil icon Id o ruta de la textura, o nil si el cliente no la conoce.
function Items.icon(itemId)
  if C_Item and C_Item.GetItemIconByID then
    return C_Item.GetItemIconByID(itemId)
  end
  return GetItemIcon and GetItemIcon(itemId) or nil
end

ns.Items = Items
