import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { downloadTables, fetchLatestBuild } from "./download.ts";
import { generateFromDirectory } from "./generate.ts";

const ROOT = fileURLToPath(new URL("../", import.meta.url));

/**
 * Punto de entrada: descarga el DB2 de una compilación (o usa una carpeta local) y escribe Data/Consumables.lua.
 * Con --build latest usa la compilación más reciente de WoW Forever; --print-latest-build solo la muestra.
 * Uso: node src/cli.ts --build 1.60.1.70959|latest [--input carpeta] [--out ruta].
 */
async function main(): Promise<void> {
  const { values } = parseArgs({
    options: {
      build: { type: "string" },
      "print-latest-build": { type: "boolean", default: false },
      input: { type: "string" },
      overrides: { type: "string", default: `${ROOT}overrides.json` },
      out: { type: "string", default: `${ROOT}../../Data/Consumables.lua` },
    },
    strict: true,
  });
  if (values["print-latest-build"]) {
    console.log(await fetchLatestBuild());
    return;
  }
  let input = values.input;
  if (!input) {
    if (!values.build) {
      throw new Error("Indica --build o --input");
    }
    const build = values.build === "latest" ? await fetchLatestBuild() : values.build;
    console.log(`Compilación ${build}`);
    input = `${ROOT}cache/${build}`;
    await downloadTables(build, input);
  }
  writeFileSync(values.out, generateFromDirectory(input, values.overrides));
  console.log(`Escrito ${values.out}`);
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});
