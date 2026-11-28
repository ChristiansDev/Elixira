local loader = require("spec.support.loader")

---Crea un tooltip simulado que guarda las líneas añadidas.
---@param link string|nil Enlace del objeto que muestra.
---@return table
local function fakeTooltip(link)
  local tooltip = { lines = {}, scripts = {} }
  function tooltip:AddLine(text, r, g, b, wrap)
    self.lines[#self.lines + 1] = { text = text, r = r, g = g, b = b, wrap = wrap }
  end
  function tooltip.GetItem()
    return "Nombre", link
  end
  function tooltip:HookScript(name, handler)
    self.scripts[name] = handler
  end
  return tooltip
end

local LINES = { [118] = { { text = "Elixira: recommended for you", color = "good" } } }

---Devuelve las líneas simuladas de un objeto.
---@param id number
---@return table[]
local function linesFor(id)
  return LINES[id] or {}
end

describe("Tooltip", function()
  it("usa TooltipDataProcessor cuando existe y añade la línea sin reemplazar", function()
    local registered
    local api = {
      Enum = { TooltipDataType = { Item = 0 } },
      TooltipDataProcessor = {
        AddTooltipPostCall = function(kind, handler)
          registered = { kind = kind, handler = handler }
        end,
      },
    }
    local ns = loader.loadFiles({ "UI/Format.lua", "UI/Tooltip.lua" }, api)
    ns.Tooltip.install(linesFor, function() return true end)
    local tooltip = fakeTooltip()
    tooltip:AddLine("Original")
    registered.handler(tooltip, { id = 118 })
    assert.are.equal(0, registered.kind)
    assert.are.equal("Original", tooltip.lines[1].text)
    assert.are.same({ text = "Elixira: recommended for you", r = 0.25, g = 1, b = 0.25, wrap = true }, tooltip.lines[2])
  end)

  it("sin TooltipDataProcessor engancha OnTooltipSetItem y lee el id del enlace", function()
    local game, ref = fakeTooltip("|Hitem:118::::|h[Poción]|h"), fakeTooltip(nil)
    local ns = loader.loadFiles({ "UI/Format.lua", "UI/Tooltip.lua" }, { GameTooltip = game, ItemRefTooltip = ref })
    ns.Tooltip.install(linesFor, function() return true end)
    game.scripts.OnTooltipSetItem(game)
    ref.scripts.OnTooltipSetItem(ref)
    assert.are.equal(1, #game.lines)
    assert.are.equal(0, #ref.lines)
  end)

  it("no añade nada si el jugador desactivó el tooltip", function()
    local game = fakeTooltip("|Hitem:118::::|h[Poción]|h")
    local ns = loader.loadFiles({ "UI/Format.lua", "UI/Tooltip.lua" }, { GameTooltip = game })
    ns.Tooltip.install(linesFor, function() return false end)
    game.scripts.OnTooltipSetItem(game)
    assert.are.equal(0, #game.lines)
  end)
end)
