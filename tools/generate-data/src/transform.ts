import type { Row } from "./csv.ts";
import type { Category, Consumable, Faction } from "./consumable.ts";
import type { OverrideItem, Overrides } from "./overrides.ts";
import type { Tables } from "./db2.ts";

export type { Tables } from "./db2.ts";

const CONSUMABLE_CLASS_ID = 0;
const CATEGORY_BY_SUBCLASS: Record<number, Category> = { 1: "potion", 2: "elixir", 3: "flask", 5: "food", 7: "bandage" };
const ON_USE_TRIGGER = 0;

const EFFECT = { applyAura: 6, heal: 10, energize: 30 } as const;
const AURA = {
  periodicHeal: 8,
  modDamageDone: 13,
  obsModHealth: 20,
  obsModPower: 21,
  modResistance: 22,
  periodicEnergize: 24,
  modStat: 29,
  modIncreaseHealth: 34,
  modPowerRegen: 85,
  modAttackPower: 99,
  modHealingDone: 135,
} as const;
const MANA_POWER_TYPE = 0;
const ALL_MAGIC_SCHOOLS = 126;
const ARMOR_SCHOOL = 1;
const STAT_BY_INDEX = ["strength", "agility", "stamina", "intellect", "spirit"] as const;

const CLASS_BITS: [string, number][] = [
  ["WARRIOR", 1],
  ["PALADIN", 2],
  ["HUNTER", 4],
  ["ROGUE", 8],
  ["PRIEST", 16],
  ["SHAMAN", 64],
  ["MAGE", 128],
  ["WARLOCK", 256],
  ["DRUID", 1024],
];
const ALLIANCE_RACE_BITS = BigInt(1 | 4 | 8 | 64);
const HORDE_RACE_BITS = BigInt(2 | 16 | 32 | 128);
const NO_BITS = BigInt(0);

interface Gains {
  effects: Record<string, number>;
  restore: Record<string, number>;
}

/**
 * Lee el número inicial de un campo del CSV, que puede venir como "29" o como "29 (MOD_STAT)".
 * @param value Texto del campo.
 * @returns El número, o 0 si el campo está vacío o no empieza por un número.
 */
function num(value: string | undefined): number {
  const parsed = Number.parseFloat(value ?? "");
  return Number.isNaN(parsed) ? 0 : parsed;
}

/**
 * Agrupa filas por el valor numérico de una columna.
 * @param rows Filas de una tabla.
 * @param column Columna que hace de clave.
 * @returns Mapa de clave a filas.
 */
function groupBy(rows: Row[], column: string): Map<number, Row[]> {
  const map = new Map<number, Row[]>();
  for (const row of rows) {
    const key = num(row[column]);
    map.set(key, [...(map.get(key) ?? []), row]);
  }
  return map;
}

/**
 * Suma una cantidad a una clave de un registro.
 * @param target Registro que se modifica.
 * @param key Clave.
 * @param amount Cantidad a sumar.
 */
function add(target: Record<string, number>, key: string, amount: number): void {
  target[key] = (target[key] ?? 0) + amount;
}

/**
 * Calcula cuántas veces se aplica un efecto periódico durante la duración del hechizo.
 * @param period Periodo del efecto en milisegundos.
 * @param duration Duración del hechizo en milisegundos.
 * @returns Número de aplicaciones; 1 si el efecto no es periódico.
 */
function ticks(period: number, duration: number): number {
  return period > 0 && duration > 0 ? Math.floor(duration / period) : 1;
}

/**
 * Traduce un efecto de hechizo DB2 a estadísticas o recuperación.
 * @param row Fila de SpellEffect.
 * @param duration Duración del hechizo en milisegundos.
 * @param gains Acumulador de estadísticas y recuperación.
 */
function applyEffect(row: Row, duration: number, gains: Gains): void {
  const effect = num(row.Effect);
  const aura = num(row.EffectAura);
  const amount = num(row.EffectBasePointsF);
  const misc = num(row.EffectMiscValue_0);
  const repeat = ticks(num(row.EffectAuraPeriod), duration);
  if (effect === EFFECT.heal) {
    add(gains.restore, "health", amount);
  } else if (effect === EFFECT.energize && misc === MANA_POWER_TYPE) {
    add(gains.restore, "mana", amount);
  } else if (effect !== EFFECT.applyAura) {
    return;
  } else if (aura === AURA.modStat) {
    const stats = misc === -1 ? STAT_BY_INDEX : [STAT_BY_INDEX[misc]];
    for (const stat of stats) {
      if (stat) {
        add(gains.effects, stat, amount);
      }
    }
  } else if (aura === AURA.periodicHeal || aura === AURA.obsModHealth) {
    add(gains.restore, "health", amount * repeat);
  } else if ((aura === AURA.periodicEnergize || aura === AURA.obsModPower) && misc === MANA_POWER_TYPE) {
    add(gains.restore, "mana", amount * repeat);
  } else if (aura === AURA.modAttackPower) {
    add(gains.effects, "attackPower", amount);
  } else if (aura === AURA.modDamageDone && misc === ALL_MAGIC_SCHOOLS) {
    add(gains.effects, "spellPower", amount);
  } else if (aura === AURA.modHealingDone) {
    add(gains.effects, "healingPower", amount);
  } else if (aura === AURA.modPowerRegen && misc === MANA_POWER_TYPE) {
    add(gains.effects, "mp5", amount);
  } else if (aura === AURA.modIncreaseHealth) {
    add(gains.effects, "health", amount);
  } else if (aura === AURA.modResistance && misc === ARMOR_SCHOOL) {
    add(gains.effects, "armor", amount);
  }
}

/**
 * Lee la máscara de clases de un objeto.
 * @param mask Valor de AllowableClass.
 * @returns Clases permitidas ordenadas, o undefined si son todas.
 */
function classesFromMask(mask: number): string[] | undefined {
  if (mask <= 0) {
    return undefined;
  }
  const classes = CLASS_BITS.filter(([, bit]) => (mask & bit) !== 0).map(([name]) => name);
  return classes.length === 0 || classes.length === CLASS_BITS.length ? undefined : classes.sort();
}

/**
 * Lee la facción de la máscara de razas (64 bits), considerando solo las razas conocidas de cada bando.
 * @param value Texto de AllowableRace_0; puede superar la precisión de un número de JavaScript.
 * @returns La facción, o undefined si sirve para ambas.
 */
function factionFromMask(value: string | undefined): Faction | undefined {
  if (!value || !/^-?\d+$/.test(value.trim())) {
    return undefined;
  }
  const mask = BigInt(value.trim());
  if (mask <= NO_BITS) {
    return undefined;
  }
  const alliance = (mask & ALLIANCE_RACE_BITS) !== NO_BITS;
  const horde = (mask & HORDE_RACE_BITS) !== NO_BITS;
  if (alliance && !horde) {
    return "Alliance";
  }
  if (horde && !alliance) {
    return "Horde";
  }
  return undefined;
}

/**
 * Elige la estadística principal: la de mayor cantidad y, en empate, la primera alfabéticamente.
 * @param effects Estadísticas del consumible.
 * @returns Nombre de la estadística, o undefined si no hay.
 */
function mainStat(effects: Record<string, number>): string | undefined {
  return Object.entries(effects).sort(([a, x], [b, y]) => y - x || a.localeCompare(b))[0]?.[0];
}

/**
 * Decide el grupo de efectos que no se acumulan entre sí.
 * @param category Categoría del consumible.
 * @param gains Estadísticas y recuperación.
 * @returns El grupo, o undefined para las vendas.
 */
function groupFor(category: Category, gains: Gains): string | undefined {
  const hasEffects = Object.keys(gains.effects).length > 0;
  const restoresHealth = (gains.restore.health ?? 0) > 0;
  const restoresMana = (gains.restore.mana ?? 0) > 0;
  if (category === "bandage") {
    return undefined;
  }
  if (category === "flask") {
    return "flask";
  }
  if (category === "food" && hasEffects) {
    return "wellFed";
  }
  if (!hasEffects) {
    return restoresHealth || !restoresMana ? "health" : "mana";
  }
  return mainStat(gains.effects);
}

/**
 * Convierte un objeto consumible del DB2 en un registro de Elixira.
 * @param id Id del objeto.
 * @param category Categoría ya deducida.
 * @param sparse Fila de ItemSparse.
 * @param gains Estadísticas y recuperación del objeto.
 * @returns El consumible sin campos vacíos.
 */
function toConsumable(id: number, category: Category, sparse: Row, gains: Gains): Consumable {
  const consumable: Consumable = { id, category, minLevel: Math.max(1, num(sparse.RequiredLevel)) };
  const group = groupFor(category, gains);
  const classes = classesFromMask(num(sparse.AllowableClass));
  const faction = factionFromMask(sparse.AllowableRace_0);
  if (group) consumable.group = group;
  if (classes) consumable.classes = classes;
  if (faction) consumable.faction = faction;
  if (Object.keys(gains.effects).length > 0) consumable.effects = gains.effects;
  if (Object.keys(gains.restore).length > 0) consumable.restore = gains.restore;
  return consumable;
}

/**
 * Aplica las correcciones manuales: exclusiones, objetos curados, campos corregidos y clases por grupo.
 * @param generated Consumibles generados desde el DB2, por id.
 * @param sparseById Filas de ItemSparse, para tomar el nivel y las máscaras de los objetos curados.
 * @param overrides Correcciones manuales.
 * @returns Mapa final de consumibles por id.
 */
function applyOverrides(
  generated: Map<number, Consumable>,
  sparseById: Map<number, Row[]>,
  overrides: Overrides,
): Map<number, Consumable> {
  const result = new Map(generated);
  for (const item of overrides.items) {
    const base = result.get(item.id) ?? fromSparse(item, sparseById.get(item.id)?.[0]);
    if (base) {
      result.set(item.id, { ...base, ...item } as Consumable);
    }
  }
  for (const id of overrides.exclude) {
    result.delete(id);
  }
  for (const consumable of result.values()) {
    const slot = consumable.group ? `${consumable.category}/${consumable.group}` : consumable.category;
    const classes = overrides.groupClasses[slot];
    if (classes && !consumable.classes) {
      consumable.classes = [...classes].sort();
    }
  }
  return result;
}

/**
 * Crea la base de un objeto curado a mano con el nivel y las máscaras de su fila de ItemSparse.
 * @param item Objeto de overrides.json.
 * @param sparse Fila de ItemSparse, si el objeto existe en el cliente.
 * @returns La base, o undefined si el objeto no existe en esta versión del juego.
 */
function fromSparse(item: OverrideItem, sparse: Row | undefined): Consumable | undefined {
  if (!sparse || !item.category) {
    return undefined;
  }
  return toConsumable(item.id, item.category, sparse, { effects: {}, restore: {} });
}

/**
 * Construye el catálogo de consumibles a partir de las tablas DB2 y las correcciones manuales.
 * @param tables Filas de cada tabla DB2.
 * @param overrides Correcciones manuales.
 * @returns Consumibles ordenados por id.
 */
export function buildCatalog(tables: Tables, overrides: Overrides): Consumable[] {
  const sparseById = groupBy(tables.itemSparse, "ID");
  const effectById = groupBy(tables.itemEffect, "ID");
  const effectLinksByItem = groupBy(tables.itemXItemEffect, "ItemID");
  const spellEffects = groupBy(tables.spellEffect, "SpellID");
  const miscBySpell = groupBy(tables.spellMisc, "SpellID");
  const durationById = groupBy(tables.spellDuration, "ID");
  const generated = new Map<number, Consumable>();

  for (const item of tables.item) {
    const id = num(item.ID);
    const category = CATEGORY_BY_SUBCLASS[num(item.SubclassID)];
    const sparse = sparseById.get(id)?.[0];
    if (num(item.ClassID) !== CONSUMABLE_CLASS_ID || !category || !sparse) {
      continue;
    }
    const gains: Gains = { effects: {}, restore: {} };
    const uses = (effectLinksByItem.get(id) ?? []).flatMap((link) => effectById.get(num(link.ItemEffectID)) ?? []);
    for (const use of uses) {
      if (num(use.TriggerType) !== ON_USE_TRIGGER) {
        continue;
      }
      const spell = num(use.SpellID);
      const durationIndex = num(miscBySpell.get(spell)?.[0]?.DurationIndex);
      const duration = num(durationById.get(durationIndex)?.[0]?.Duration);
      for (const row of spellEffects.get(spell) ?? []) {
        applyEffect(row, duration, gains);
      }
    }
    if (Object.keys(gains.effects).length > 0 || Object.keys(gains.restore).length > 0) {
      generated.set(id, toConsumable(id, category, sparse, gains));
    }
  }

  return [...applyOverrides(generated, sparseById, overrides).values()].sort((a, b) => a.id - b.id);
}
