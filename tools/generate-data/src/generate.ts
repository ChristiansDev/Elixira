import { readTables } from "./db2.ts";
import { toLuaModule } from "./lua.ts";
import { readOverrides } from "./overrides.ts";
import { buildCatalog } from "./transform.ts";

/**
 * Genera Data/Consumables.lua a partir de una carpeta con los CSV de DB2 y del archivo de correcciones.
 * @param db2Directory Carpeta con los CSV.
 * @param overridesPath Ruta de overrides.json.
 * @returns El contenido Lua generado.
 */
export function generateFromDirectory(db2Directory: string, overridesPath: string): string {
  return toLuaModule(buildCatalog(readTables(db2Directory), readOverrides(overridesPath)));
}
