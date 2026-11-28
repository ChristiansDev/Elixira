import { describe, expect, it } from "vitest";
import { parseCsv } from "../src/csv.ts";

describe("parseCsv", () => {
  it("convierte filas en objetos por cabecera", () => {
    expect(parseCsv("ID,Name\n1,Foo\n2,Bar\n")).toEqual([
      { ID: "1", Name: "Foo" },
      { ID: "2", Name: "Bar" },
    ]);
  });

  it("respeta comillas, comas y comillas escapadas dentro de un campo", () => {
    expect(parseCsv('ID,Name\n1,"Elixir, ""mayor"""\r\n')).toEqual([{ ID: "1", Name: 'Elixir, "mayor"' }]);
  });

  it("falla si una fila no tiene el mismo número de columnas que la cabecera", () => {
    expect(() => parseCsv("ID,Name\n1\n")).toThrow(/columnas/);
  });
});
