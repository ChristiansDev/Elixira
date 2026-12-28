import { describe, expect, it } from "vitest";
import { buildCatalog, type Tables } from "../src/transform.ts";
import type { Overrides } from "../src/overrides.ts";

const APPLY_AURA = 6;
const HEAL = 10;
const ENERGIZE = 30;
const MOD_STAT = 29;
const OBS_MOD_HEALTH = 20;
const OBS_MOD_POWER = 21;
const CREATE_ITEM = 24;
const MOD_POWER_REGEN = 85;
const MOD_REGEN = 84;
const PERIODIC_TRIGGER_SPELL = 23;
const TRIGGER_SPELL = 64;
const PERIODIC_TRIGGER_SPELL_WITH_VALUE = 227;
const MOD_ATTACK_POWER = 99;
const MOD_RANGED_ATTACK_POWER = 124;
const MOD_BONUS_ARMOR = 465;
const MOD_CRIT = 290;
const MOD_MAX_MANA = 418;
const MOD_HEALTH_REGEN = 161;
const MOD_DAMAGE_DONE = 13;
const ALCHEMY = 171;
const FIRST_AID = 129;

const NO_OVERRIDES: Overrides = { exclude: [], groupClasses: {}, items: [] };

/** Crea un conjunto de tablas vacío con las filas indicadas. */
function tables(partial: Partial<Tables>): Tables {
  return {
    item: [],
    itemSparse: [],
    itemXItemEffect: [],
    itemEffect: [],
    spellEffect: [],
    spellMisc: [],
    spellDuration: [],
    skillLineAbility: [],
    spellReagents: [],
    ...partial,
  };
}

/** Crea las filas de un objeto consumible que lanza un hechizo al usarse. */
function consumable(id: number, subclass: number, level: number, spell: number, extra: Partial<Record<string, string>> = {}) {
  return {
    item: [{ ID: String(id), ClassID: "0", SubclassID: String(subclass) }],
    itemSparse: [
      {
        ID: String(id),
        RequiredLevel: String(level),
        AllowableClass: extra.AllowableClass ?? "-1",
        AllowableRace_0: extra.AllowableRace ?? "-1",
        RequiredSkill: extra.RequiredSkill ?? "0",
        RequiredSkillRank: extra.RequiredSkillRank ?? "0",
      },
    ],
    itemXItemEffect: [{ ItemID: String(id), ItemEffectID: String(id * 10) }],
    itemEffect: [{ ID: String(id * 10), SpellID: String(spell), TriggerType: "0" }],
  };
}

/** Crea una fila de efecto de hechizo. */
function effect(spell: number, kind: number, aura: number, amount: number, misc = 0, period = 0) {
  return {
    SpellID: String(spell),
    Effect: String(kind),
    EffectAura: String(aura),
    EffectBasePointsF: String(amount),
    EffectMiscValue_0: String(misc),
    EffectAuraPeriod: String(period),
  };
}

/** Une varias definiciones parciales de tablas. */
function merge(...parts: Partial<Tables>[]): Tables {
  const result = tables({});
  for (const part of parts) {
    for (const key of Object.keys(part) as (keyof Tables)[]) {
      result[key] = [...result[key], ...(part[key] ?? [])];
    }
  }
  return result;
}

/** Crea las filas de una receta de profesión que fabrica un objeto con sus materiales. */
function recipe(spell: number, item: number, skillLine: number, rank: number, reagents: [number, number][], trivialLow = 0) {
  const reagentRow: Record<string, string> = { SpellID: String(spell) };
  for (let index = 0; index < 8; index++) {
    reagentRow[`Reagent_${index}`] = String(reagents[index]?.[0] ?? 0);
    reagentRow[`ReagentCount_${index}`] = String(reagents[index]?.[1] ?? 0);
  }
  return {
    spellEffect: [{ ...effect(spell, CREATE_ITEM, 0, 1), EffectItemType: String(item) }],
    skillLineAbility: [
      {
        SkillLine: String(skillLine),
        Spell: String(spell),
        MinSkillLineRank: String(rank),
        TrivialSkillLineRankLow: String(trivialLow),
      },
    ],
    spellReagents: [reagentRow],
  };
}

describe("buildCatalog", () => {
  it("convierte un pergamino (subclase 4) en la categoría scroll agrupado por su estadística", () => {
    const data = merge(
      consumable(3012, 4, 10, 8115),
      consumable(3013, 4, 10, 8091),
      { spellEffect: [effect(8115, APPLY_AURA, MOD_STAT, 5, 1), effect(8091, APPLY_AURA, 674, 60, 1)] },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 3012, category: "scroll", group: "agility", minLevel: 10, effects: { agility: 5 }, buff: 8115 },
      { id: 3013, category: "scroll", group: "armor", minLevel: 10, effects: { armor: 60 }, buff: 8091 },
    ]);
  });

  it("guarda como buff el hechizo que da las estadísticas, aunque lo lance otro, y nada si solo recupera", () => {
    const data = merge(consumable(3220, 5, 15, 5006), consumable(118, 1, 1, 440), {
      spellEffect: [
        effect(5006, APPLY_AURA, MOD_REGEN, 17, 0),
        { ...effect(5006, APPLY_AURA, PERIODIC_TRIGGER_SPELL, 0, 0, 10000), EffectTriggerSpell: "5007" },
        effect(5007, APPLY_AURA, MOD_STAT, 6, 2),
        effect(440, HEAL, 0, 80),
      ],
      spellMisc: [{ SpellID: "5006", DurationIndex: "4" }, { SpellID: "5007", DurationIndex: "5" }],
      spellDuration: [{ ID: "4", Duration: "18000" }, { ID: "5", Duration: "900000" }],
    });
    const [potion, food] = buildCatalog(data, NO_OVERRIDES);
    expect(potion?.buff).toBeUndefined();
    expect(food?.buff).toBe(5007);
  });

  it("convierte un elixir de agilidad en un consumible con su grupo y nivel", () => {
    const data = merge(consumable(100, 2, 18, 500), { spellEffect: [effect(500, APPLY_AURA, MOD_STAT, 8, 1)] });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 100, category: "elixir", group: "agility", minLevel: 18, effects: { agility: 8 }, buff: 500 },
    ]);
  });

  it("convierte pociones de vida y de maná en restauración", () => {
    const data = merge(
      consumable(200, 1, 12, 600),
      consumable(201, 1, 14, 601),
      { spellEffect: [effect(600, HEAL, 0, 280), effect(601, ENERGIZE, 0, 455, 0)] },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 200, category: "potion", group: "health", minLevel: 12, restore: { health: 280 } },
      { id: 201, category: "potion", group: "mana", minLevel: 14, restore: { mana: 455 } },
    ]);
  });

  it("suma la curación periódica de comida y bebida según duración y periodo", () => {
    const data = merge(
      consumable(300, 5, 5, 700),
      consumable(301, 5, 5, 701),
      {
        spellEffect: [effect(700, APPLY_AURA, OBS_MOD_HEALTH, 10, 0, 3000), effect(701, APPLY_AURA, OBS_MOD_POWER, 20, 0, 3000)],
        spellMisc: [{ SpellID: "700", DurationIndex: "9" }, { SpellID: "701", DurationIndex: "9" }],
        spellDuration: [{ ID: "9", Duration: "30000" }],
      },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 300, category: "food", group: "health", minLevel: 5, restore: { health: 100 } },
      { id: 301, category: "food", group: "mana", minLevel: 5, restore: { mana: 200 } },
    ]);
  });

  it("una bebida con regeneración de maná recupera maná durante su duración; un elixir la mantiene como mp5", () => {
    const data = merge(
      consumable(159, 5, 1, 430),
      consumable(3825, 2, 40, 431),
      {
        spellEffect: [effect(430, APPLY_AURA, MOD_POWER_REGEN, 42, 0), effect(431, APPLY_AURA, MOD_POWER_REGEN, 12, 0)],
        spellMisc: [{ SpellID: "430", DurationIndex: "4" }, { SpellID: "431", DurationIndex: "5" }],
        spellDuration: [{ ID: "4", Duration: "18000" }, { ID: "5", Duration: "3600000" }],
      },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 159, category: "food", group: "mana", minLevel: 1, restore: { mana: 151 } },
      { id: 3825, category: "elixir", group: "mp5", minLevel: 40, effects: { mp5: 12 }, buff: 431 },
    ]);
  });

  it("una comida con regeneración de salud recupera salud durante su duración", () => {
    const data = merge(consumable(4540, 5, 1, 433), {
      spellEffect: [effect(433, APPLY_AURA, MOD_REGEN, 17, 0)],
      spellMisc: [{ SpellID: "433", DurationIndex: "4" }],
      spellDuration: [{ ID: "4", Duration: "18000" }],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 4540, category: "food", group: "health", minLevel: 1, restore: { health: 61 } },
    ]);
  });

  it("una comida de cocina suma las estadísticas del buff Bien alimentado que lanza", () => {
    const data = merge(consumable(3220, 5, 15, 5006), consumable(13931, 5, 45, 18233), {
      spellEffect: [
        effect(5006, APPLY_AURA, MOD_REGEN, 17, 0),
        { ...effect(5006, APPLY_AURA, PERIODIC_TRIGGER_SPELL, 0, 0, 10000), EffectTriggerSpell: "5007" },
        effect(5007, APPLY_AURA, MOD_STAT, 6, 2),
        effect(5007, APPLY_AURA, MOD_STAT, 6, 4),
        effect(18233, APPLY_AURA, MOD_REGEN, 17, 0),
        { ...effect(18233, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "18234" },
        effect(18234, APPLY_AURA, MOD_POWER_REGEN, 8, 0),
      ],
      spellMisc: [
        { SpellID: "5006", DurationIndex: "4" },
        { SpellID: "5007", DurationIndex: "5" },
        { SpellID: "18233", DurationIndex: "4" },
        { SpellID: "18234", DurationIndex: "5" },
      ],
      spellDuration: [{ ID: "4", Duration: "18000" }, { ID: "5", Duration: "900000" }],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 3220, category: "food", group: "wellFed", minLevel: 15, effects: { spirit: 6, stamina: 6 }, restore: { health: 61 }, buff: 5007 },
      { id: 13931, category: "food", group: "wellFed", minLevel: 45, effects: { mp5: 8 }, restore: { health: 61 }, buff: 18234 },
    ]);
  });

  it("una comida de Forever lanza el hechizo de comer y pasa el valor de Bien alimentado al buff", () => {
    const data = merge(
      consumable(16766, 5, 35, 1248394),
      consumable(13934, 5, 45, 1249515),
      consumable(286152, 5, 35, 1319311),
      {
        spellEffect: [
          { ...effect(1248394, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "1129" },
          { ...effect(1248394, APPLY_AURA, PERIODIC_TRIGGER_SPELL_WITH_VALUE, 15, 0, 10000), EffectTriggerSpell: "1248406" },
          effect(1129, APPLY_AURA, MOD_REGEN, 232, 0),
          effect(1248406, APPLY_AURA, MOD_STAT, 1, 2),
          { ...effect(1249515, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "1129" },
          { ...effect(1249515, APPLY_AURA, PERIODIC_TRIGGER_SPELL_WITH_VALUE, 40, 0, 10000), EffectTriggerSpell: "1249519" },
          effect(1249519, APPLY_AURA, MOD_ATTACK_POWER, 1, 0),
          effect(1249519, APPLY_AURA, MOD_RANGED_ATTACK_POWER, 1, 0),
          { ...effect(1319311, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "1129" },
          { ...effect(1319311, APPLY_AURA, PERIODIC_TRIGGER_SPELL_WITH_VALUE, 150, 0, 10000), EffectTriggerSpell: "1319310" },
          effect(1319310, APPLY_AURA, MOD_BONUS_ARMOR, 0, 0),
        ],
        spellMisc: [
          { SpellID: "1248394", DurationIndex: "1" },
          { SpellID: "1249515", DurationIndex: "1" },
          { SpellID: "1319311", DurationIndex: "1" },
          { SpellID: "1129", DurationIndex: "2" },
          { SpellID: "1248406", DurationIndex: "3" },
          { SpellID: "1249519", DurationIndex: "3" },
          { SpellID: "1319310", DurationIndex: "3" },
        ],
        spellDuration: [
          { ID: "1", Duration: "10000" },
          { ID: "2", Duration: "30000" },
          { ID: "3", Duration: "900000" },
        ],
      },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 13934, category: "food", group: "wellFed", minLevel: 45, effects: { attackPower: 40 }, restore: { health: 1392 }, buff: 1249519 },
      { id: 16766, category: "food", group: "wellFed", minLevel: 35, effects: { stamina: 15 }, restore: { health: 1392 }, buff: 1248406 },
      { id: 286152, category: "food", group: "wellFed", minLevel: 35, effects: { armor: 150 }, restore: { health: 1392 }, buff: 1319310 },
    ]);
  });

  it("una bebida que lanza el hechizo de beber recupera maná en vez de dar mp5", () => {
    const data = merge(consumable(13724, 5, 45, 18125), {
      spellEffect: [
        { ...effect(18125, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "18124" },
        effect(18124, APPLY_AURA, MOD_POWER_REGEN, 735, 0),
      ],
      spellMisc: [{ SpellID: "18125", DurationIndex: "1" }, { SpellID: "18124", DurationIndex: "2" }],
      spellDuration: [{ ID: "1", Duration: "10000" }, { ID: "2", Duration: "30000" }],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 13724, category: "food", group: "mana", minLevel: 45, restore: { mana: 4410 } },
    ]);
  });

  it("un hechizo que se lanza a sí mismo no se recorre dos veces", () => {
    const data = merge(consumable(500, 5, 1, 900), {
      spellEffect: [
        effect(900, APPLY_AURA, MOD_STAT, 2, 2),
        { ...effect(900, TRIGGER_SPELL, 0, 0), EffectTriggerSpell: "900" },
      ],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 500, category: "food", group: "wellFed", minLevel: 1, effects: { stamina: 2 }, buff: 900 },
    ]);
  });

  it("un efecto a todas las estadísticas reparte el valor en las cinco", () => {
    const data = merge(consumable(400, 3, 50, 800), { spellEffect: [effect(800, APPLY_AURA, MOD_STAT, 25, -1)] });
    const [flask] = buildCatalog(data, NO_OVERRIDES);
    expect(flask).toEqual({
      id: 400,
      category: "flask",
      group: "flask",
      minLevel: 50,
      effects: { agility: 25, intellect: 25, spirit: 25, stamina: 25, strength: 25 },
      buff: 800,
    });
  });

  it("un elixir de defensa sube la armadura con el aura de resistencia física del cliente de Forever", () => {
    const data = merge(consumable(3389, 2, 16, 673), { spellEffect: [effect(673, APPLY_AURA, 674, 150, 1)] });
    const [elixir] = buildCatalog(data, NO_OVERRIDES);
    expect(elixir).toEqual({ id: 3389, category: "elixir", group: "armor", minLevel: 16, effects: { armor: 150 }, buff: 673 });
  });

  it("CA20.1: la resistencia a la magia no cuenta como armadura y sube cada escuela menos sagrado", () => {
    const data = merge(consumable(9036, 1, 32, 11364), { spellEffect: [effect(11364, APPLY_AURA, 22, 50, 126)] });
    const [potion] = buildCatalog(data, NO_OVERRIDES);
    expect(potion).toEqual({
      id: 9036,
      category: "potion",
      group: "magicResistance",
      minLevel: 32,
      effects: { arcaneResistance: 50, fireResistance: 50, frostResistance: 50, natureResistance: 50, shadowResistance: 50 },
      buff: 11364,
    });
  });

  it("CA20.1: una resistencia de una sola escuela, también con el aura 674 de Forever, agrupa por su estadística", () => {
    const data = merge(consumable(9088, 2, 1, 11371), { spellEffect: [effect(11371, APPLY_AURA, 674, 10, 32)] });
    const [elixir] = buildCatalog(data, NO_OVERRIDES);
    expect(elixir).toEqual({
      id: 9088,
      category: "elixir",
      group: "shadowResistance",
      minLevel: 1,
      effects: { shadowResistance: 10 },
      buff: 11371,
    });
  });

  it("CA20.2: una poción de protección absorbe daño de su escuela, sagrado incluido", () => {
    const schools: [number, string][] = [
      [2, "holyAbsorb"],
      [4, "fireAbsorb"],
      [8, "natureAbsorb"],
      [16, "frostAbsorb"],
      [32, "shadowAbsorb"],
      [64, "arcaneAbsorb"],
    ];
    const data = merge(
      ...schools.map((_, index) => consumable(6040 + index, 1, 38, 7230 + index)),
      { spellEffect: schools.map(([mask], index) => effect(7230 + index, APPLY_AURA, 69, 1300, mask)) },
    );
    const catalog = buildCatalog(data, NO_OVERRIDES);
    expect(catalog.map((item) => [item.group, item.effects, item.buff])).toEqual(
      schools.map(([, stat], index) => [stat, { [stat]: 1300 }, 7230 + index]),
    );
  });

  it("un elixir de una sola escuela de magia sube el poder de esa escuela, como el de poder sagrado", () => {
    const schools: [number, string][] = [
      [2, "holyPower"],
      [4, "firePower"],
      [8, "naturePower"],
      [16, "frostPower"],
      [32, "shadowPower"],
      [64, "arcanePower"],
    ];
    const data = merge(
      ...schools.map(([mask], index) => consumable(21540 + index, 2, 40, 7840 + index)),
      { spellEffect: schools.map(([mask], index) => effect(7840 + index, APPLY_AURA, 13, 40, mask)) },
    );
    const catalog = buildCatalog(data, NO_OVERRIDES);
    expect(catalog.map((item) => [item.group, item.effects])).toEqual(
      schools.map(([, stat]) => [stat, { [stat]: 40 }]),
    );
  });

  it("lee clase y facción de las máscaras del objeto", () => {
    const data = merge(
      consumable(500, 2, 10, 900, { AllowableClass: String(128 + 256), AllowableRace: String(2 + 16 + 32 + 128) }),
      consumable(501, 2, 10, 900, { AllowableClass: "0", AllowableRace: String(1 + 4 + 8 + 64) }),
      { spellEffect: [effect(900, APPLY_AURA, MOD_STAT, 6, 3)] },
    );
    const [horde, alliance] = buildCatalog(data, NO_OVERRIDES);
    expect(horde).toMatchObject({ classes: ["MAGE", "WARLOCK"], faction: "Horde" });
    expect(alliance).toMatchObject({ faction: "Alliance" });
    expect(alliance?.classes).toBeUndefined();
  });

  it("ignora objetos que no son consumibles, sin efectos útiles o con nivel 0 lo trata como 1", () => {
    const data = merge(
      { item: [{ ID: "600", ClassID: "2", SubclassID: "1" }] },
      consumable(601, 1, 0, 1000),
      consumable(602, 2, 0, 1001),
      { spellEffect: [effect(1000, HEAL, 0, 70), effect(1001, APPLY_AURA, 999, 5)] },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 601, category: "potion", group: "health", minLevel: 1, restore: { health: 70 } },
    ]);
  });

  it("acepta campos con etiqueta y máscaras de raza de 64 bits", () => {
    const data = merge(consumable(900, 2, 30, 1300, { AllowableRace: "18446744073709551607" }), {
      item: [],
      spellEffect: [
        {
          SpellID: "1300",
          Effect: "6 (APPLY_AURA)",
          EffectAura: "29 (MOD_STAT)",
          EffectBasePointsF: "15",
          EffectMiscValue_0: "1 (Agility)",
          EffectAuraPeriod: "0",
        },
      ],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 900, category: "elixir", group: "agility", minLevel: 30, effects: { agility: 15 }, buff: 1300 },
    ]);
  });

  it("solo cuenta los efectos al usar el objeto", () => {
    const data = merge(consumable(950, 2, 10, 1400), { spellEffect: [effect(1400, APPLY_AURA, MOD_STAT, 5, 0)] });
    data.itemEffect = [{ ID: "9500", SpellID: "1400", TriggerType: "1" }];
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([]);
  });

  it("aplica overrides: excluye, añade objetos curados con nivel del DB2 y clases por grupo", () => {
    const data = merge(
      consumable(700, 1, 10, 1100),
      { spellEffect: [effect(1100, HEAL, 0, 100)] },
      { itemSparse: [{ ID: "2862", RequiredLevel: "0", AllowableClass: "-1", AllowableRace_0: "-1" }] },
    );
    const overrides: Overrides = {
      exclude: [700],
      groupClasses: { "weaponBuff/sharpening": ["WARRIOR", "ROGUE"] },
      items: [
        { id: 2862, category: "weaponBuff", group: "sharpening", effects: { weaponDamage: 2 } },
        { id: 99999, category: "weaponBuff", group: "sharpening", effects: { weaponDamage: 9 } },
      ],
    };
    expect(buildCatalog(data, overrides)).toEqual([
      {
        id: 2862,
        category: "weaponBuff",
        group: "sharpening",
        minLevel: 1,
        classes: ["ROGUE", "WARRIOR"],
        effects: { weaponDamage: 2 },
      },
    ]);
  });

  it("lee crítico, maná máximo, vida cada 5 s y daño físico, sin quitar la estadística principal al grupo", () => {
    const data = merge(consumable(1, 2, 46, 11), consumable(2, 3, 50, 12), consumable(3, 2, 26, 13), consumable(4, 2, 1, 14), {
      spellEffect: [
        effect(11, APPLY_AURA, MOD_STAT, 25, 1),
        effect(11, APPLY_AURA, MOD_CRIT, 2),
        effect(12, APPLY_AURA, MOD_MAX_MANA, 2000),
        effect(13, APPLY_AURA, MOD_HEALTH_REGEN, 12),
        effect(14, APPLY_AURA, MOD_DAMAGE_DONE, 1, 1),
      ],
    });
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 1, category: "elixir", group: "agility", minLevel: 46, effects: { agility: 25, crit: 2 }, buff: 11 },
      { id: 2, category: "flask", group: "flask", minLevel: 50, effects: { maxMana: 2000 }, buff: 12 },
      { id: 3, category: "elixir", group: "hp5", minLevel: 26, effects: { hp5: 12 }, buff: 13 },
      { id: 4, category: "elixir", group: "weaponDamage", minLevel: 1, effects: { weaponDamage: 1 }, buff: 14 },
    ]);
  });

  it("ignora un efecto con cantidad 0, como el crítico de Flask of Natural Aggression fuera de Hyjal", () => {
    const data = merge(consumable(5, 3, 55, 15), {
      spellEffect: [effect(15, APPLY_AURA, MOD_STAT, 30, 2), effect(15, APPLY_AURA, MOD_CRIT, 0)],
    });
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.effects).toEqual({ stamina: 30 });
  });

  it("un objeto de otra clase o subclase entra solo si overrides le da categoría, con efectos del DB2", () => {
    const juju = consumable(12451, 0, 0, 16323);
    juju.item = [{ ID: "12451", ClassID: "12", SubclassID: "0" }];
    const data = merge(juju, consumable(8410, 8, 0, 10667), consumable(8411, 8, 0, 10668), {
      spellEffect: [
        effect(16323, APPLY_AURA, MOD_STAT, 30, 0),
        effect(10667, APPLY_AURA, MOD_STAT, 25, 0),
        effect(10668, APPLY_AURA, MOD_STAT, 25, 2),
      ],
    });
    const overrides: Overrides = {
      exclude: [],
      groupClasses: {},
      items: [
        { id: 12451, category: "elixir", minLevel: 55 },
        { id: 8410, category: "elixir", group: "blastedLands", minLevel: 45 },
      ],
    };
    expect(buildCatalog(data, overrides)).toEqual([
      { id: 8410, category: "elixir", group: "blastedLands", minLevel: 45, effects: { strength: 25 }, buff: 10667 },
      { id: 12451, category: "elixir", group: "strength", minLevel: 55, effects: { strength: 30 }, buff: 16323 },
    ]);
  });

  it("un override puede corregir campos de un objeto generado", () => {
    const data = merge(consumable(800, 2, 20, 1200), { spellEffect: [effect(1200, APPLY_AURA, MOD_STAT, 8, 0)] });
    const overrides: Overrides = { exclude: [], groupClasses: {}, items: [{ id: 800, minLevel: 25 }] };
    expect(buildCatalog(data, overrides)[0]).toMatchObject({ id: 800, minLevel: 25, effects: { strength: 8 } });
  });

  it("añade la receta con profesión, habilidad y materiales ordenados por id", () => {
    const data = merge(
      consumable(118, 1, 1, 439),
      { spellEffect: [effect(439, HEAL, 0, 80)] },
      recipe(2330, 118, ALCHEMY, 1, [[3371, 1], [2447, 1], [765, 1]]),
    );
    expect(buildCatalog(data, NO_OVERRIDES)[0]).toEqual({
      id: 118,
      category: "potion",
      group: "health",
      minLevel: 1,
      restore: { health: 80 },
      crafts: [
        {
          profession: "alchemy",
          skill: 1,
          reagents: [
            { id: 765, count: 1 },
            { id: 2447, count: 1 },
            { id: 3371, count: 1 },
          ],
        },
      ],
    });
  });

  it("guarda una receta por profesión: la de menor habilidad y, en empate, la de menor id de hechizo", () => {
    const data = merge(
      consumable(118, 1, 1, 439),
      { spellEffect: [effect(439, HEAL, 0, 80)] },
      recipe(9000, 118, ALCHEMY, 60, [[2449, 2]]),
      recipe(9100, 118, FIRST_AID, 1, [[2678, 1]]),
      recipe(2330, 118, ALCHEMY, 1, [[2447, 1]]),
      recipe(9200, 118, ALCHEMY, 1, [[2450, 1]]),
      recipe(9001, 118, 999, 1, [[1, 1]]),
    );
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.crafts).toEqual([
      { profession: "alchemy", skill: 1, reagents: [{ id: 2447, count: 1 }] },
      { profession: "firstAid", skill: 1, reagents: [{ id: 2678, count: 1 }] },
    ]);
  });

  it("la habilidad de una receta aprendida con un objeto sale del nivel que pide ese objeto", () => {
    const data = merge(
      consumable(13452, 2, 46, 17538),
      { spellEffect: [effect(17538, APPLY_AURA, MOD_STAT, 25, 1)] },
      recipe(17571, 13452, ALCHEMY, 1, [[13465, 2]]),
      {
        item: [{ ID: "13491", ClassID: "9", SubclassID: "6" }],
        itemSparse: [
          { ID: "13491", RequiredLevel: "0", AllowableClass: "-1", AllowableRace_0: "-1", RequiredSkillRank: "280" },
        ],
        itemXItemEffect: [
          { ItemID: "13491", ItemEffectID: "1" },
          { ItemID: "13491", ItemEffectID: "2" },
        ],
        itemEffect: [
          { ID: "1", SpellID: "483", TriggerType: "0" },
          { ID: "2", SpellID: "17571", TriggerType: "6" },
        ],
      },
    );
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.crafts).toEqual([
      { profession: "alchemy", skill: 280, recipe: 13491, reagents: [{ id: 13465, count: 2 }] },
    ]);
  });

  it("guarda la habilidad de profesión que pide el objeto para usarlo, como las vendas de Primeros auxilios", () => {
    const data = merge(
      consumable(23684, 7, 0, 30021, { RequiredSkill: "129", RequiredSkillRank: "225" }),
      consumable(2581, 7, 0, 30022),
      { spellEffect: [effect(30021, HEAL, 0, 2500), effect(30022, HEAL, 0, 114)] },
    );
    expect(buildCatalog(data, NO_OVERRIDES)).toEqual([
      { id: 2581, category: "bandage", minLevel: 1, restore: { health: 114 } },
      {
        id: 23684,
        category: "bandage",
        minLevel: 1,
        requires: { profession: "firstAid", skill: 225 },
        restore: { health: 2500 },
      },
    ]);
  });

  it("reconoce las líneas de habilidad propias de Forever, como Primeros auxilios 2942", () => {
    const data = merge(consumable(23684, 7, 0, 30021, { RequiredSkill: "2942", RequiredSkillRank: "225" }), {
      spellEffect: [effect(30021, HEAL, 0, 2500)],
    });
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.requires).toEqual({ profession: "firstAid", skill: 225 });
  });

  it("en Forever la habilidad de la receta sale del rango en que deja de ser naranja", () => {
    const data = merge(
      consumable(6452, 7, 0, 7933),
      { spellEffect: [effect(7933, HEAL, 0, 100)] },
      recipe(7934, 6452, FIRST_AID, 1, [[1475, 1]], 80),
    );
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.crafts).toEqual([
      { profession: "firstAid", skill: 80, reagents: [{ id: 1475, count: 1 }] },
    ]);
  });

  it("con objeto de receta manda su habilidad, y nunca pasa de 300", () => {
    const data = merge(
      consumable(13444, 1, 41, 17531),
      consumable(13445, 2, 43, 17549),
      { spellEffect: [effect(17531, ENERGIZE, 0, 1800), effect(17549, HEAL, 0, 10)] },
      recipe(17580, 13444, ALCHEMY, 1, [[13463, 3]], 310),
      recipe(17581, 13445, ALCHEMY, 1, [[13423, 2]], 315),
      {
        item: [{ ID: "13501", ClassID: "9", SubclassID: "6" }],
        itemSparse: [
          { ID: "13501", RequiredLevel: "0", AllowableClass: "-1", AllowableRace_0: "-1", RequiredSkillRank: "295" },
        ],
        itemXItemEffect: [{ ItemID: "13501", ItemEffectID: "3" }],
        itemEffect: [{ ID: "3", SpellID: "17580", TriggerType: "6" }],
      },
    );
    const [mana, other] = buildCatalog(data, NO_OVERRIDES);
    expect(mana?.crafts?.[0]?.skill).toBe(295);
    expect(other?.crafts?.[0]?.skill).toBe(300);
  });

  it("ignora la habilidad requerida de profesiones que Elixira no conoce", () => {
    const data = merge(consumable(9000, 1, 10, 30023, { RequiredSkill: "999", RequiredSkillRank: "50" }), {
      spellEffect: [effect(30023, HEAL, 0, 100)],
    });
    expect(buildCatalog(data, NO_OVERRIDES)[0]?.requires).toBeUndefined();
  });
});
