import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { generateFromDirectory } from "../src/generate.ts";

const fixtures = fileURLToPath(new URL("./fixtures/", import.meta.url));

describe("generateFromDirectory", () => {
  it("una muestra pequeña de DB2 produce el Lua esperado", () => {
    const lua = generateFromDirectory(`${fixtures}db2`, `${fixtures}overrides.json`);
    expect(lua).toBe(readFileSync(`${fixtures}expected.lua`, "utf8"));
  });

  it("falla con un mensaje claro si a una tabla le falta una columna", () => {
    expect(() => generateFromDirectory(`${fixtures}db2-broken`, `${fixtures}overrides.json`)).toThrow(
      /ItemSparse.*AllowableRace_0/,
    );
  });
});
