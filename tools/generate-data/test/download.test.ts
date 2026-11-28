import { describe, expect, it } from "vitest";
import { assertBuild, wagoCsvUrl } from "../src/download.ts";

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
