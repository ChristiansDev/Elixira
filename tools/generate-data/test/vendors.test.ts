import { describe, expect, it } from "vitest";
import { catalogRecipes, mergeVendors, parseVendorExport, vendorsToLua, type Vendor } from "../src/vendors.ts";

describe("parseVendorExport", () => {
  it("lee el texto de /elx vendors con y sin ubicación", () => {
    expect(parseVendorExport("  ELXV1:3,N,1411,50.6,40,8+9,Ann;20,A,,,,7,Zé O'Neil-Jr.\n")).toEqual([
      { npcId: 3, name: "Ann", faction: "Neutral", mapId: 1411, x: 50.6, y: 40, recipes: [8, 9] },
      { npcId: 20, name: "Zé O'Neil-Jr.", faction: "Alliance", recipes: [7] },
    ]);
  });

  it("rechaza un texto sin cabecera o con entradas mal formadas, indicando cuál", () => {
    expect(() => parseVendorExport("3,N,,,,8,Ann")).toThrow(/ELXV1/);
    expect(() => parseVendorExport("ELXV1:3,X,,,,8,Ann")).toThrow(/entrada 1/);
    expect(() => parseVendorExport("ELXV1:3,N,,,,8,Ann;0,N,,,,8,Bob")).toThrow(/entrada 2/);
    expect(() => parseVendorExport("ELXV1:3,N,1,500,1,8,Ann")).toThrow(/entrada 1/);
    expect(() => parseVendorExport("ELXV1:3,N,,,,8,<script>")).toThrow(/entrada 1/);
    expect(() => parseVendorExport("ELXV1:3,N,,,,8+x,Ann")).toThrow(/entrada 1/);
    expect(() => parseVendorExport("ELXV1:3,N,1,,5,8,Ann")).toThrow(/entrada 1/);
  });

  it("rechaza textos demasiado grandes", () => {
    expect(() => parseVendorExport(`ELXV1:${"x".repeat(300_000)}`)).toThrow(/grande/);
  });
});

describe("catalogRecipes", () => {
  it("reúne los objetos de receta de Data/Consumables.lua", () => {
    const lua = "{ id = 1, crafts = { { profession = \"alchemy\", skill = 1, recipe = 3396, reagents = {} } } },\n" +
      "{ id = 2, crafts = { { recipe = 6211 }, { recipe = 3396 } } },";
    expect(catalogRecipes(lua)).toEqual(new Set([3396, 6211]));
  });
});

describe("mergeVendors", () => {
  const recipes = new Set([7, 8, 9]);

  it("suma recetas del catálogo, conserva la ubicación revisada y completa la que falta", () => {
    const existing: Vendor[] = [
      { npcId: 3, name: "Ann", faction: "Neutral", mapId: 1, x: 1, y: 1, recipes: [8] },
      { npcId: 4, name: "Bob", faction: "Horde", recipes: [7] },
    ];
    const incoming: Vendor[] = [
      { npcId: 4, name: "Bob", faction: "Horde", mapId: 2, x: 3, y: 4, recipes: [9, 99] },
      { npcId: 3, name: "Ann", faction: "Neutral", mapId: 5, x: 5, y: 5, recipes: [9] },
      { npcId: 1, name: "Cid", faction: "Horde", recipes: [99] },
    ];
    expect(mergeVendors(existing, incoming, recipes)).toEqual([
      { npcId: 3, name: "Ann", faction: "Neutral", mapId: 1, x: 1, y: 1, recipes: [8, 9] },
      { npcId: 4, name: "Bob", faction: "Horde", mapId: 2, x: 3, y: 4, recipes: [7, 9] },
    ]);
  });
});

describe("vendorsToLua", () => {
  it("escribe Data/RecipeVendors.lua ordenado por PNJ", () => {
    expect(
      vendorsToLua([
        { npcId: 9, name: 'Zed "Z"', faction: "Horde", recipes: [7] },
        { npcId: 3, name: "Ann", faction: "Neutral", mapId: 1411, x: 50.6, y: 40, recipes: [9, 8] },
      ]),
    ).toBe(
      [
        "local _, ns = ...",
        "",
        "ns.RecipeVendors = {",
        '  [3] = { name = "Ann", faction = "Neutral", mapId = 1411, x = 50.6, y = 40, recipes = { [8] = true, [9] = true } },',
        '  [9] = { name = "Zed \\"Z\\"", faction = "Horde", recipes = { [7] = true } },',
        "}",
        "",
      ].join("\n"),
    );
  });
});
