local loader = require("spec.support.loader")

---Crea una API simulada de Item cuyos datos llegan cuando el test lo decide.
---@param names table<number, string> Nombre por id de los objetos que existen.
---@return table api
---@return function deliver Entrega los datos pendientes, como hace el servidor.
local function itemApi(names)
  local pending = {}
  local api = {
    Item = {
      CreateFromItemID = function(_, id)
        return {
          IsItemEmpty = function()
            return names[id] == nil
          end,
          ContinueOnItemLoad = function(_, callback)
            pending[#pending + 1] = callback
          end,
          GetItemName = function()
            return names[id]
          end,
          GetItemIcon = function()
            return 1000 + id
          end,
          GetItemLink = function()
            return "|Hitem:" .. id .. "|h[" .. tostring(names[id]) .. "]|h"
          end,
        }
      end,
    },
  }
  return api, function()
    local callbacks = pending
    pending = {}
    for _, callback in ipairs(callbacks) do
      callback()
    end
  end
end

describe("Items", function()
  it("RF8: no llama al callback hasta que el cliente carga el objeto, y no lanza errores", function()
    local api, deliver = itemApi({ [118] = "Poción de sanación menor" })
    local Items = loader.loadFiles({ "Adapters/Items.lua" }, api).Items
    local received
    assert.has_no.errors(function()
      Items.load(118, function(info)
        received = info
      end)
    end)
    assert.is_nil(received)
    deliver()
    assert.are.same({
      id = 118,
      name = "Poción de sanación menor",
      icon = 1118,
      link = "|Hitem:118|h[Poción de sanación menor]|h",
    }, received)
    assert.are.equal(received.link, Items.cachedLink(118))
  end)

  it("responde al momento desde la caché cuando el objeto ya se cargó", function()
    local api, deliver = itemApi({ [118] = "Poción" })
    local Items = loader.loadFiles({ "Adapters/Items.lua" }, api).Items
    Items.load(118, function() end)
    deliver()
    local received
    Items.load(118, function(info)
      received = info
    end)
    assert.are.equal("Poción", received.name)
  end)

  it("ignora ids que no existen en el cliente", function()
    local api, deliver = itemApi({})
    local Items = loader.loadFiles({ "Adapters/Items.lua" }, api).Items
    local called = false
    Items.load(999999, function()
      called = true
    end)
    deliver()
    assert.is_false(called)
  end)

  it("no guarda ni avisa de un objeto que el cliente entrega sin nombre", function()
    local api, deliver = itemApi({ [118] = false })
    api.Item.CreateFromItemID = (function(create)
      return function(self, id)
        local item = create(self, id)
        item.IsItemEmpty = function() return false end
        item.GetItemName = function() return nil end
        return item
      end
    end)(api.Item.CreateFromItemID)
    local Items = loader.loadFiles({ "Adapters/Items.lua" }, api).Items
    local called = false
    Items.load(118, function()
      called = true
    end)
    deliver()
    assert.is_false(called)
    assert.is_nil(Items.cachedName(118))
  end)

  it("cachedName solo devuelve el nombre de objetos ya cargados", function()
    local api, deliver = itemApi({ [118] = "Poción" })
    local Items = loader.loadFiles({ "Adapters/Items.lua" }, api).Items
    assert.is_nil(Items.cachedName(118))
    Items.load(118, function() end)
    deliver()
    assert.are.equal("Poción", Items.cachedName(118))
  end)

  it("lee el icono con C_Item en el cliente moderno y con GetItemIcon en Classic", function()
    local modern = loader.loadFiles({ "Adapters/Items.lua" }, {
      C_Item = { GetItemIconByID = function(id) return 2000 + id end },
    }).Items
    local classic = loader.loadFiles({ "Adapters/Items.lua" }, {
      GetItemIcon = function(id) return 3000 + id end,
    }).Items
    assert.are.equal(2118, modern.icon(118))
    assert.are.equal(3118, classic.icon(118))
  end)

  it("sin API de iconos devuelve nil", function()
    assert.is_nil(loader.loadFiles({ "Adapters/Items.lua" }, {}).Items.icon(118))
  end)
end)
