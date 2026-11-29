local _, ns = ...

---@class ElixiraSessionDeps
---@field catalog ElixiraConsumable[]
---@field weights table
---@field profile fun(): ElixiraProfile Lee el perfil actual del jugador.
---@field inventory fun(): table<number, number> Cuenta los objetos de las bolsas.
---@field recipes fun(): table<string, table<number, boolean>> Recetas conocidas guardadas.
---@field vendors fun(): table<number, ElixiraVendor> Vendedores de recetas conocidos: publicados y aprendidos.
---@field names ElixiraNames

---@class ElixiraSession
---@field linesFor fun(itemId: number): ElixiraLine[]
---@field upgradeLines fun(newLevel: number): string[]
---@field summaryLines fun(): string[]
---@field panelRows fun(): ElixiraPanelRow[]
---@field invalidate fun()

local Session = {}

---Crea la sesión que guarda en caché el perfil, las recomendaciones y las líneas de tooltip (RNF1).
---La caché se vacía con invalidate, que se llama en los eventos que cambian el perfil, las bolsas o las recetas.
---@param deps ElixiraSessionDeps
---@return ElixiraSession
function Session.new(deps)
  local Recommender, Crafting, Format, Vendors = ns.Recommender, ns.Crafting, ns.Format, ns.Vendors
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

  ---Describe cómo se fabrica un consumible y, para las recetas que el jugador no conoce, quién las vende (RV6).
  ---@param item ElixiraConsumable
  ---@param recipes table<string, table<number, boolean>>
  ---@param inventory table<number, number>
  ---@param vendors table<number, ElixiraVendor>
  ---@return ElixiraCraftDetail[]
  local function detailsFor(item, recipes, inventory, vendors)
    local details = Crafting.details(item, inventory)
    for _, detail in ipairs(details) do
      if detail.recipe and not Crafting.knows(recipes, detail.profession, item.id) then
        detail.vendors = Vendors.sellersOf(vendors, detail.recipe, profile.faction)
      end
    end
    return details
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

  function session.panelRows()
    ensure()
    local recipes, inventory, vendors = deps.recipes(), deps.inventory(), deps.vendors()
    return Format.panelRows(Recommender.ranked(profile, deps.catalog, deps.weights), inventory, function(item)
      return Crafting.status(item, profile, recipes, inventory)
    end, deps.names, function(item)
      return detailsFor(item, recipes, inventory, vendors)
    end)
  end

  return session
end

ns.Session = Session
