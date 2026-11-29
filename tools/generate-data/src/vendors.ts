export type Faction = "Alliance" | "Horde" | "Neutral";

export interface Vendor {
  npcId: number;
  name: string;
  faction: Faction;
  mapId?: number;
  x?: number;
  y?: number;
  recipes: number[];
}

const PREFIX = "ELXV1:";
const MAX_TEXT_LENGTH = 200_000;
const MAX_RECIPES = 200;
const FACTIONS: Record<string, Faction> = { A: "Alliance", H: "Horde", N: "Neutral" };
const NAME = /^[\p{L}\p{M}\p{N} '.-]{1,64}$/u;
const ID = /^[1-9]\d{0,8}$/;
const COORDINATE = /^\d{1,3}(\.\d)?$/;

/**
 * Lee un id entero positivo de un campo del texto exportado.
 * @param field Texto del campo.
 * @returns El id, o undefined si no es válido.
 */
function parseId(field: string): number | undefined {
  return ID.test(field) ? Number(field) : undefined;
}

/**
 * Lee una coordenada en porcentaje del mapa, con un decimal como mucho.
 * @param field Texto del campo.
 * @returns La coordenada, o undefined si no es válida.
 */
function parseCoordinate(field: string): number | undefined {
  const value = Number(field);
  return COORDINATE.test(field) && value <= 100 ? value : undefined;
}

/**
 * Lee una entrada "npcId,facción,mapa,x,y,receta+receta,nombre" del texto exportado.
 * @param entry Texto de la entrada.
 * @returns El vendedor, o undefined si algún campo no es válido.
 */
function parseEntry(entry: string): Vendor | undefined {
  const fields = entry.split(",");
  if (fields.length !== 7) return undefined;
  const [npc = "", code = "", map = "", x = "", y = "", recipeList = "", name = ""] = fields;
  const npcId = parseId(npc);
  const faction = FACTIONS[code];
  const recipes = recipeList.split("+").map(parseId);
  if (!npcId || !faction || !NAME.test(name) || recipes.length > MAX_RECIPES) return undefined;
  if (recipes.some((id) => id === undefined)) return undefined;
  const vendor: Vendor = { npcId, name, faction, recipes: [...new Set(recipes as number[])].sort((a, b) => a - b) };
  if (map !== "") {
    const mapId = parseId(map);
    if (!mapId) return undefined;
    vendor.mapId = mapId;
  }
  if (x !== "" || y !== "") {
    const px = parseCoordinate(x);
    const py = parseCoordinate(y);
    if (px === undefined || py === undefined || vendor.mapId === undefined) return undefined;
    vendor.x = px;
    vendor.y = py;
  }
  return vendor;
}

/**
 * Lee el texto que da /elx vendors en el juego. Es contenido de terceros: todo se valida y nada se interpreta.
 * @param text Texto pegado por un jugador en un issue.
 * @returns Los vendedores en el orden recibido.
 * @throws Si el texto es demasiado grande, no empieza por ELXV1: o alguna entrada no es válida.
 */
export function parseVendorExport(text: string): Vendor[] {
  if (text.length > MAX_TEXT_LENGTH) throw new Error("El texto es demasiado grande");
  const body = text.trim();
  if (!body.startsWith(PREFIX)) throw new Error(`El texto debe empezar por ${PREFIX}`);
  return body
    .slice(PREFIX.length)
    .split(";")
    .map((entry, index) => {
      const vendor = parseEntry(entry);
      if (!vendor) throw new Error(`La entrada ${index + 1} no es válida: ${entry.slice(0, 80)}`);
      return vendor;
    });
}

/**
 * Reúne los objetos de receta del catálogo generado.
 * @param consumablesLua Contenido de Data/Consumables.lua.
 * @returns Los ids de objeto de receta.
 */
export function catalogRecipes(consumablesLua: string): Set<number> {
  return new Set([...consumablesLua.matchAll(/recipe = (\d+)/g)].map((match) => Number(match[1])));
}

/**
 * Junta los vendedores publicados con los recibidos. Solo quedan recetas del catálogo y vendedores con alguna.
 * La ubicación ya publicada se conserva porque está revisada; la recibida solo completa la que falta.
 * @param existing Vendedores publicados (vendors.json).
 * @param incoming Vendedores recibidos.
 * @param recipes Objetos de receta del catálogo.
 * @returns Los vendedores ordenados por id de PNJ.
 */
export function mergeVendors(existing: Vendor[], incoming: Vendor[], recipes: Set<number>): Vendor[] {
  const byId = new Map<number, Vendor>();
  for (const vendor of [...existing, ...incoming]) {
    const known = byId.get(vendor.npcId);
    const merged: Vendor = known?.mapId !== undefined ? { ...known } : { ...vendor };
    const all = new Set([...(known?.recipes ?? []), ...vendor.recipes]);
    merged.recipes = [...all].filter((id) => recipes.has(id)).sort((a, b) => a - b);
    byId.set(vendor.npcId, merged);
  }
  return [...byId.values()].filter((vendor) => vendor.recipes.length > 0).sort((a, b) => a.npcId - b.npcId);
}

/**
 * Escribe un vendedor como entrada de tabla Lua con sus campos en orden fijo.
 * @param vendor Vendedor a escribir.
 * @returns La entrada Lua en una línea.
 */
function vendorToLua(vendor: Vendor): string {
  const fields = [`name = ${JSON.stringify(vendor.name)}`, `faction = ${JSON.stringify(vendor.faction)}`];
  if (vendor.mapId !== undefined) fields.push(`mapId = ${vendor.mapId}`);
  if (vendor.x !== undefined && vendor.y !== undefined) fields.push(`x = ${vendor.x}`, `y = ${vendor.y}`);
  const recipes = [...vendor.recipes].sort((a, b) => a - b).map((id) => `[${id}] = true`);
  fields.push(`recipes = { ${recipes.join(", ")} }`);
  return `  [${vendor.npcId}] = { ${fields.join(", ")} },`;
}

/**
 * Genera el contenido de Data/RecipeVendors.lua, ordenado por id de PNJ para revisar los cambios con facilidad.
 * @param vendors Vendedores publicados.
 * @returns El archivo Lua completo.
 */
export function vendorsToLua(vendors: Vendor[]): string {
  const lines = [...vendors].sort((a, b) => a.npcId - b.npcId).map(vendorToLua);
  return ["local _, ns = ...", "", "ns.RecipeVendors = {", ...lines, "}", ""].join("\n");
}
