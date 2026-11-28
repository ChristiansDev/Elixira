import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { downloadTables } from "./download.ts";
import { generateFromDirectory } from "./generate.ts";

const ROOT = fileURLToPath(new URL("../", import.meta.url));

/**
 * Punto de entrada: descarga el DB2 de una compilación (o usa una carpeta local) y escribe Data/Consumables.lua.
 * Uso: node src/cli.ts --build 1.15.8.65000 [--input carpeta] [--out ruta].
 */
async function main(): Promise<void> {
  const { values } = parseArgs({
    options: {
      build: { type: "string" },
      input: { type: "string" },
      overrides: { type: "string", default: `${ROOT}overrides.json` },
      out: { type: "string", default: `${ROOT}../../Data/Consumables.lua` },
    },
    strict: true,
  });
  let input = values.input;
  if (!input) {
    if (!values.build) {
      throw new Error("Indica --build o --input");
    }
    input = `${ROOT}cache/${values.build}`;
    await downloadTables(values.build, input);
  }
  writeFileSync(values.out, generateFromDirectory(input, values.overrides));
  console.log(`Escrito ${values.out}`);
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});
