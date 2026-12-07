local _, ns = ...

---@class ElixiraSessionDeps
---@field catalog ElixiraConsumable[]
---@field weights table
---@field profile fun(): ElixiraProfile Lee el perfil actual del jugador.
---@field inventory fun(): table<number, number> Cuenta los objetos de las bolsas.
---@field recipes fun(): table<string, table<number, boolean>> Recetas conocidas guardadas.
---@field names ElixiraNames

---@class ElixiraSession
---@field linesFor fun(itemId: number): ElixiraLine[]
---@field upgradeLines fun(newLevel: number): string[]
---@field summaryLines fun(): string[]
---@field panelRows fun(): ElixiraPanelRow[]
---@field resistanceRows fun(): ElixiraPanelRow[]
---@field invalidate fun()

local Session = {}

---Crea la sesión que guarda en caché el perfil, las recomendaciones y las líneas de tooltip (RNF1).
---La caché se vacía con invalidate, que se llama en los eventos que cambian el perfil, las bolsas o las recetas.
---@param deps ElixiraSessionDeps
---@return ElixiraSession
function Session.new(deps)
  local Recommender, Crafting, Format = ns.Recommender, ns.Crafting, ns.Format
  local profile, recommendations, lines

  ---Calcula el perfil y las recomendaciones si la caché está vacía.
  local function ensure()
    if not profile then
      profile = deps.profile()
      recommendations = Recommender.recommend(profile, deps.catalog, deps.weights)
      lines = {}
    end
  end

  ---Calcula las líneas de tooltip de un objeto; la fabricación solo acompaña a la recomendación.
  ---@param itemId number
  ---@return ElixiraLine[]
  local function compute(itemId)
    local verdict = Recommender.verdict(itemId, profile, deps.catalog, deps.weights)
    local craft
    if verdict and verdict.kind == "recommended" then
      local item = ns.Catalog.byId(deps.catalog)[itemId]
      craft = Crafting.status(item, profile, deps.recipes(), deps.inventory())
    end
    return Format.verdictLines(verdict, craft, deps.names)
  end

  local session = {}

  function session.invalidate()
    profile, recommendations, lines = nil, nil, nil
  end

  function session.linesFor(itemId)
    ensure()
    if not lines[itemId] then
      lines[itemId] = compute(itemId)
    end
    return lines[itemId]
  end

  function session.upgradeLines(newLevel)
    ensure()
    local before = ns.Profile.atLevel(profile, newLevel - 1)
    local upgrades = Recommender.upgrades(before, newLevel, deps.catalog, deps.weights)
    return Format.upgradeLines(upgrades, newLevel, deps.names)
  end

  function session.summaryLines()
    ensure()
    return Format.summaryLines(recommendations, deps.names)
  end

  ---Construye filas del panel con las bolsas, las recetas y la fabricación del personaje.
  ---@param build function Format.panelRows o Format.resistanceRows.
  ---@param entries table[]
  ---@return ElixiraPanelRow[]
  local function rowsWith(build, entries)
    local recipes, inventory = deps.recipes(), deps.inventory()
    return build(entries, inventory, function(item)
      return Crafting.status(item, profile, recipes, inventory)
    end, deps.names, function(item)
      return Crafting.details(item, inventory)
    end)
  end

  function session.panelRows()
    ensure()
    return rowsWith(Format.panelRows, Recommender.ranked(profile, deps.catalog, deps.weights))
  end

  function session.resistanceRows()
    ensure()
    return rowsWith(Format.resistanceRows, ns.Resistances.list(profile, deps.catalog))
  end

  return session
end

ns.Session = Session
