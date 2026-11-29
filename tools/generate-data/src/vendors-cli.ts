import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { catalogRecipes, mergeVendors, parseVendorExport, vendorsToLua, type Vendor } from "./vendors.ts";

const ROOT = fileURLToPath(new URL("../", import.meta.url));

/**
 * Punto de entrada: suma a vendors.json los vendedores de un texto de /elx vendors y regenera Data/RecipeVendors.lua.
 * Uso: node src/vendors-cli.ts --input export.txt [--vendors vendors.json] [--catalog ruta] [--out ruta].
 */
function main(): void {
  const { values } = parseArgs({
    options: {
      input: { type: "string" },
      vendors: { type: "string", default: `${ROOT}vendors.json` },
      catalog: { type: "string", default: `${ROOT}../../Data/Consumables.lua` },
      out: { type: "string", default: `${ROOT}../../Data/RecipeVendors.lua` },
    },
    strict: true,
  });
  if (!values.input) {
    throw new Error("Indica --input con el texto de /elx vendors");
  }
  const existing: Vendor[] = existsSync(values.vendors) ? JSON.parse(readFileSync(values.vendors, "utf8")) : [];
  const incoming = parseVendorExport(readFileSync(values.input, "utf8"));
  const merged = mergeVendors(existing, incoming, catalogRecipes(readFileSync(values.catalog, "utf8")));
  writeFileSync(values.vendors, `${JSON.stringify(merged, null, 2)}\n`);
  writeFileSync(values.out, vendorsToLua(merged));
  console.log(`${merged.length} vendedores en ${values.out}`);
}

try {
  main();
} catch (error: unknown) {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
}
