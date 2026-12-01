import { describe, expect, it } from "vitest";
import { toLuaModule } from "../src/lua.ts";

describe("toLuaModule", () => {
  it("escribe el hechizo del buff después de los efectos", () => {
    const lua = toLuaModule([{ id: 3012, category: "scroll", group: "agility", minLevel: 10, effects: { agility: 5 }, buff: 8115 }]);
    expect(lua).toContain('{ id = 3012, category = "scroll", group = "agility", minLevel = 10, effects = { agility = 5 }, buff = 8115 }');
  });

  it("escribe los consumibles ordenados y con claves en orden estable", () => {
    const lua = toLuaModule([
      { id: 20, category: "potion", group: "health", minLevel: 5, restore: { health: 90 } },
      {
        id: 10,
        category: "elixir",
        group: "agility",
        minLevel: 2,
        classes: ["ROGUE", "HUNTER"],
        faction: "Horde",
        effects: { stamina: 1, agility: 4 },
      },
    ]);
    expect(lua).toBe(
      [
        "local _, ns = ...",
        "",
        "ns.Consumables = {",
        '  { id = 10, category = "elixir", group = "agility", minLevel = 2, ' +
          'classes = { HUNTER = true, ROGUE = true }, faction = "Horde", effects = { agility = 4, stamina = 1 } },',
        '  { id = 20, category = "potion", group = "health", minLevel = 5, restore = { health = 90 } },',
        "}",
        "",
      ].join("\n"),
    );
  });

  it("escribe las recetas con sus materiales en el orden recibido", () => {
    const lua = toLuaModule([
      {
        id: 118,
        category: "potion",
        group: "health",
        minLevel: 1,
        restore: { health: 80 },
        crafts: [
          { profession: "alchemy", skill: 1, reagents: [{ id: 765, count: 1 }, { id: 2447, count: 2 }] },
          { profession: "firstAid", skill: 1, reagents: [] },
        ],
      },
    ]);
    expect(lua).toContain(
      'restore = { health = 80 }, crafts = { { profession = "alchemy", skill = 1, ' +
        'reagents = { { id = 765, count = 1 }, { id = 2447, count = 2 } } }, { profession = "firstAid", skill = 1, ' +
        "reagents = {} } } },",
    );
  });

  it("escribe el objeto de receta cuando la receta se aprende con uno", () => {
    const lua = toLuaModule([
      {
        id: 13452,
        category: "elixir",
        group: "agility",
        minLevel: 46,
        effects: { agility: 25 },
        crafts: [{ profession: "alchemy", skill: 280, recipe: 13491, reagents: [{ id: 13465, count: 2 }] }],
      },
    ]);
    expect(lua).toContain(
      'crafts = { { profession = "alchemy", skill = 280, recipe = 13491, reagents = { { id = 13465, count = 2 } } } }',
    );
  });

  it("escribe la habilidad requerida para usar el objeto", () => {
    const lua = toLuaModule([
      { id: 23684, category: "bandage", minLevel: 1, requires: { profession: "firstAid", skill: 225 }, restore: { health: 2500 } },
    ]);
    expect(lua).toContain(
      '{ id = 23684, category = "bandage", minLevel = 1, requires = { profession = "firstAid", skill = 225 }, restore = { health = 2500 } }',
    );
  });
});
