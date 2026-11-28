import { describe, expect, it } from "vitest";
import { assertBuild, latestBuild, wagoCsvUrl } from "../src/download.ts";

describe("wagoCsvUrl", () => {
  it("construye la URL de exportación de wago.tools", () => {
    expect(wagoCsvUrl("ItemSparse", "1.15.8.65000")).toBe("https://wago.tools/db2/ItemSparse/csv?build=1.15.8.65000");
  });

  it("rechaza compilaciones con un formato inesperado", () => {
    for (const build of ["", "1.15", "1.15.8.65000&x=1", "../1.2.3.4", "1.2.3.4 "]) {
      expect(() => assertBuild(build)).toThrow(/no válida/);
    }
  });
});

describe("latestBuild", () => {
  it("toma la compilación más reciente de WoW Forever (producto wowf) de la lista de wago.tools", () => {
    const builds = {
      wow_classic_era: [{ version: "1.15.9.70576" }],
      wowf: [{ version: "1.60.1.71139" }, { version: "1.60.1.71091" }],
    };
    expect(latestBuild(builds)).toBe("1.60.1.71139");
  });

  it("falla si wago.tools no lista el producto o la versión no tiene el formato esperado", () => {
    expect(() => latestBuild({})).toThrow(/wowf/);
    expect(() => latestBuild({ wowf: [] })).toThrow(/wowf/);
    expect(() => latestBuild(null)).toThrow(/wowf/);
    expect(() => latestBuild({ wowf: [{ version: "1.60.1.71139; rm -rf" }] })).toThrow(/no válida/);
  });
});
