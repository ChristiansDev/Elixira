import type { Row } from "./csv.ts";
import type { Category, Consumable, Craft, Faction, Profession, Reagent, SkillRequirement } from "./consumable.ts";
import type { OverrideItem, Overrides } from "./overrides.ts";
import type { Tables } from "./db2.ts";

export type { Tables } from "./db2.ts";

const CONSUMABLE_CLASS_ID = 0;
const CATEGORY_BY_SUBCLASS: Record<number, Category> = { 1: "potion", 2: "elixir", 3: "flask", 4: "scroll", 5: "food", 7: "bandage" };
const ON_USE_TRIGGER = 0;
const LEARN_SPELL_TRIGGER = 6;
const RECIPE_CLASS_ID = 9;

const EFFECT = { applyAura: 6, heal: 10, createItem: 24, energize: 30, triggerSpell: 64 } as const;
const AURA = {
  periodicHeal: 8,
  modDamageDone: 13,
  obsModHealth: 20,
  obsModPower: 21,
  modResistance: 22,
  schoolAbsorb: 69,
  periodicTriggerSpell: 23,
  modResistanceForever: 674,
  periodicEnergize: 24,
  modStat: 29,
  modRegen: 84,
  modIncreaseHealth: 34,
  modPowerRegen: 85,
  modAttackPower: 99,
  modHealingDone: 135,
  periodicTriggerSpellWithValue: 227,
  modBonusArmor: 465,
  modHealthRegen: 161,
  modCrit: 290,
  modMaxMana: 418,
} as const;
const MANA_POWER_TYPE = 0;
const REGEN_INTERVAL_MS = 5000;
const MAX_EATING_MS = 60000;
const ALL_MAGIC_SCHOOLS = 126;
const POWER_BY_SCHOOL: Record<number, string> = {
  2: "holyPower",
  4: "firePower",
  8: "naturePower",
  16: "frostPower",
  32: "shadowPower",
  64: "arcanePower",
};
const ARMOR_SCHOOL = 1;
const PHYSICAL_SCHOOL = 1;
const ELEMENT_BY_SCHOOL: [number, string][] = [
  [2, "holy"],
  [4, "fire"],
  [8, "nature"],
  [16, "frost"],
  [32, "shadow"],
  [64, "arcane"],
];
const HOLY_SCHOOL = 2;
const RESISTANCE_SUFFIX = "Resistance";
const MAGIC_RESISTANCE_GROUP = "magicResistance";
const STAT_BY_INDEX = ["strength", "agility", "stamina", "intellect", "spirit"] as const;

const PROFESSION_BY_SKILL_LINE: Record<number, Profession> = {
  129: "firstAid",
  164: "blacksmithing",
  171: "alchemy",
  185: "cooking",
  333: "enchanting",
  2937: "alchemy",
  2938: "blacksmithing",
  2939: "cooking",
  2940: "enchanting",
  2942: "firstAid",
};
const MAX_REAGENTS = 8;
const MAX_SKILL = 300;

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
  buff?: number;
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
 * Suma una cantidad a una clave de un registro; una cantidad 0 no crea la clave.
 * @param target Registro que se modifica.
 * @param key Clave.
 * @param amount Cantidad a sumar.
 */
function add(target: Record<string, number>, key: string, amount: number): void {
  if (amount !== 0) {
    target[key] = (target[key] ?? 0) + amount;
  }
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
 * Suma una protección a cada elemento de una máscara de escuelas (RF20).
 * @param effects Estadísticas que se modifican.
 * @param mask Máscara de escuelas de EffectMiscValue_0.
 * @param suffix "Resistance" o "Absorb".
 * @param amount Cantidad por elemento.
 * @param withHoly false para la resistencia, que no existe para sagrado.
 */
function addPerSchool(effects: Record<string, number>, mask: number, suffix: string, amount: number, withHoly: boolean): void {
  for (const [school, element] of ELEMENT_BY_SCHOOL) {
    if ((mask & school) !== 0 && (withHoly || school !== HOLY_SCHOOL)) {
      add(effects, `${element}${suffix}`, amount);
    }
  }
}

/**
 * Traduce un efecto de hechizo DB2 a estadísticas o recuperación.
 * En comida, un hechizo de hasta un minuto es el de comer o beber: su regeneración de salud y maná es
 * recuperación; la de un buff más largo, como Bien alimentado, es mp5.
 * @param row Fila de SpellEffect.
 * @param category Categoría del objeto.
 * @param duration Duración del hechizo en milisegundos.
 * @param gains Acumulador de estadísticas y recuperación.
 * @param value Valor que pasa el hechizo que lanzó a este (aura 227 de Forever); sustituye al del efecto.
 */
function applyEffect(row: Row, category: Category, duration: number, gains: Gains, value?: number): void {
  const effect = num(row.Effect);
  const aura = num(row.EffectAura);
  const amount = value ?? num(row.EffectBasePointsF);
  const eating = category === "food" && duration > 0 && duration <= MAX_EATING_MS;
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
  } else if (aura === AURA.modDamageDone && POWER_BY_SCHOOL[misc]) {
    add(gains.effects, POWER_BY_SCHOOL[misc], amount);
  } else if (aura === AURA.modDamageDone && misc === PHYSICAL_SCHOOL) {
    add(gains.effects, "weaponDamage", amount);
  } else if (aura === AURA.modCrit) {
    add(gains.effects, "crit", amount);
  } else if (aura === AURA.modMaxMana) {
    add(gains.effects, "maxMana", amount);
  } else if (aura === AURA.modHealthRegen) {
    add(gains.effects, "hp5", amount);
  } else if (aura === AURA.modHealingDone) {
    add(gains.effects, "healingPower", amount);
  } else if (aura === AURA.modRegen && eating) {
    add(gains.restore, "health", Math.floor((amount * duration) / REGEN_INTERVAL_MS));
  } else if (aura === AURA.modPowerRegen && misc === MANA_POWER_TYPE && eating) {
    add(gains.restore, "mana", Math.floor((amount * duration) / REGEN_INTERVAL_MS));
  } else if (aura === AURA.modPowerRegen && misc === MANA_POWER_TYPE) {
    add(gains.effects, "mp5", amount);
  } else if (aura === AURA.modIncreaseHealth) {
    add(gains.effects, "health", amount);
  } else if (aura === AURA.modBonusArmor) {
    add(gains.effects, "armor", amount);
  } else if ((aura === AURA.modResistance || aura === AURA.modResistanceForever) && misc === ARMOR_SCHOOL) {
    add(gains.effects, "armor", amount);
  } else if (aura === AURA.modResistance || aura === AURA.modResistanceForever) {
    addPerSchool(gains.effects, misc, RESISTANCE_SUFFIX, amount, false);
  } else if (aura === AURA.schoolAbsorb) {
    addPerSchool(gains.effects, misc, "Absorb", amount, true);
  }
}

interface Trigger {
  spell: number;
  value?: number;
}

/**
 * Indica qué hechizo lanza un efecto, como el de comer o el buff Bien alimentado de una comida de cocina.
 * @param row Fila de SpellEffect.
 * @returns El hechizo lanzado y, con el aura 227 de Forever, el valor que le pasa; undefined si no lanza ninguno.
 */
function triggeredSpell(row: Row): Trigger | undefined {
  const spell = num(row.EffectTriggerSpell);
  const aura = num(row.EffectAura);
  if (spell <= 0) {
    return undefined;
  }
  if (num(row.Effect) === EFFECT.triggerSpell) {
    return { spell };
  }
  if (num(row.Effect) !== EFFECT.applyAura) {
    return undefined;
  }
  if (aura === AURA.periodicTriggerSpellWithValue) {
    return { spell, value: num(row.EffectBasePointsF) };
  }
  return aura === AURA.periodicTriggerSpell ? { spell } : undefined;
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
  const resistances = Object.keys(gains.effects).filter((stat) => stat.endsWith(RESISTANCE_SUFFIX));
  return resistances.length > 1 ? MAGIC_RESISTANCE_GROUP : mainStat(gains.effects);
}

/**
 * Lee la habilidad de profesión que pide un objeto para usarse, si es de una profesión que Elixira conoce.
 * @param sparse Fila de ItemSparse.
 * @returns La profesión y la habilidad, o undefined si no pide ninguna conocida.
 */
function skillRequirement(sparse: Row): SkillRequirement | undefined {
  const profession = PROFESSION_BY_SKILL_LINE[num(sparse.RequiredSkill)];
  const skill = num(sparse.RequiredSkillRank);
  return profession && skill > 0 ? { profession, skill } : undefined;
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
  const requires = skillRequirement(sparse);
  if (requires) consumable.requires = requires;
  if (Object.keys(gains.effects).length > 0) consumable.effects = gains.effects;
  if (Object.keys(gains.restore).length > 0) consumable.restore = gains.restore;
  if (consumable.effects && gains.buff) consumable.buff = gains.buff;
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
 * Lee los materiales de una receta, ordenados por id.
 * @param row Fila de SpellReagents, si la receta tiene materiales.
 * @returns Materiales con cantidad positiva.
 */
function reagentsFrom(row: Row | undefined): Reagent[] {
  const reagents: Reagent[] = [];
  for (let index = 0; row && index < MAX_REAGENTS; index++) {
    const id = num(row[`Reagent_${index}`]);
    const count = num(row[`ReagentCount_${index}`]);
    if (id > 0 && count > 0) {
      reagents.push({ id, count });
    }
  }
  return reagents.sort((a, b) => a.id - b.id);
}

interface RecipeItem {
  item: number;
  rank: number;
}

/**
 * Lee los objetos de receta que enseñan cada hechizo y la habilidad que piden.
 * Si varios objetos enseñan el mismo hechizo, se queda el de menor id.
 * @param tables Filas de cada tabla DB2.
 * @param sparseById Filas de ItemSparse por id.
 * @param effectsByItem Efectos de cada objeto por id.
 * @returns Objeto de receta y habilidad requerida por id de hechizo de receta.
 */
function recipeItemsBySpell(tables: Tables, sparseById: Map<number, Row[]>, effectsByItem: (id: number) => Row[]) {
  const recipes = new Map<number, RecipeItem>();
  for (const item of tables.item) {
    const id = num(item.ID);
    if (num(item.ClassID) !== RECIPE_CLASS_ID) {
      continue;
    }
    const rank = num(sparseById.get(id)?.[0]?.RequiredSkillRank);
    for (const use of effectsByItem(id)) {
      const spell = num(use.SpellID);
      const current = recipes.get(spell);
      if (num(use.TriggerType) === LEARN_SPELL_TRIGGER && (!current || id < current.item)) {
        recipes.set(spell, { item: id, rank });
      }
    }
  }
  return recipes;
}

interface Candidate {
  spell: number;
  craft: Craft;
}

/**
 * Indica si una receta candidata es mejor que la actual: menor habilidad y, en empate, menor id de hechizo.
 * @param candidate Receta nueva.
 * @param current Receta guardada para la misma profesión.
 * @returns true si la nueva la reemplaza.
 */
function isEasier(candidate: Candidate, current: Candidate | undefined): boolean {
  if (!current) {
    return true;
  }
  if (candidate.craft.skill !== current.craft.skill) {
    return candidate.craft.skill < current.craft.skill;
  }
  return candidate.spell < current.spell;
}

/**
 * Relaciona cada objeto fabricable con una receta por profesión, la más fácil de aprender.
 * La habilidad es la que pide el objeto de receta, si existe; si no, la mayor entre MinSkillLineRank y
 * TrivialSkillLineRankLow, sin pasar de 300. En Forever MinSkillLineRank vale 1 en todas las recetas y
 * TrivialSkillLineRankLow es el rango en que la receta deja de ser naranja, que a veces supera el máximo.
 * @param tables Filas de cada tabla DB2.
 * @param recipeItems Objeto de receta y habilidad requerida por id de hechizo de receta.
 * @returns Recetas por id de objeto, ordenadas por profesión.
 */
function craftsByItem(tables: Tables, recipeItems: Map<number, RecipeItem>): Map<number, Craft[]> {
  const abilitiesBySpell = groupBy(tables.skillLineAbility, "Spell");
  const reagentsBySpell = groupBy(tables.spellReagents, "SpellID");
  const best = new Map<number, Map<Profession, Candidate>>();
  for (const row of tables.spellEffect) {
    const item = num(row.EffectItemType);
    if (num(row.Effect) !== EFFECT.createItem || item <= 0) {
      continue;
    }
    const spell = num(row.SpellID);
    for (const ability of abilitiesBySpell.get(spell) ?? []) {
      const profession = PROFESSION_BY_SKILL_LINE[num(ability.SkillLine)];
      if (!profession) {
        continue;
      }
      const recipeItem = recipeItems.get(spell);
      const skill = recipeItem?.rank || Math.min(MAX_SKILL, Math.max(num(ability.MinSkillLineRank), num(ability.TrivialSkillLineRankLow)));
      const reagents = reagentsFrom(reagentsBySpell.get(spell)?.[0]);
      const craft: Craft = recipeItem
        ? { profession, skill, recipe: recipeItem.item, reagents }
        : { profession, skill, reagents };
      const candidate = { spell, craft };
      const byProfession = best.get(item) ?? new Map<Profession, Candidate>();
      if (isEasier(candidate, byProfession.get(profession))) {
        byProfession.set(profession, candidate);
      }
      best.set(item, byProfession);
    }
  }
  const crafts = new Map<number, Craft[]>();
  for (const [item, byProfession] of best) {
    const list = [...byProfession.values()].map(({ craft }) => craft);
    crafts.set(item, list.sort((a, b) => a.profession.localeCompare(b.profession)));
  }
  return crafts;
}

/**
 * Deduce la categoría de un objeto por su clase y subclase del DB2.
 * @param item Fila de Item.
 * @returns La categoría, o undefined si no es un consumible reconocible; esos solo entran por overrides.json.
 */
function categoryOf(item: Row): Category | undefined {
  return num(item.ClassID) === CONSUMABLE_CLASS_ID ? CATEGORY_BY_SUBCLASS[num(item.SubclassID)] : undefined;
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
  const curatedCategory = new Map(overrides.items.map((item) => [item.id, item.category]));
  const effectsOf = (id: number): Row[] =>
    (effectLinksByItem.get(id) ?? []).flatMap((link) => effectById.get(num(link.ItemEffectID)) ?? []);
  const durationOf = (spell: number): number =>
    num(durationById.get(num(miscBySpell.get(spell)?.[0]?.DurationIndex))?.[0]?.Duration);

  for (const item of tables.item) {
    const id = num(item.ID);
    const category = curatedCategory.get(id) ?? categoryOf(item);
    const sparse = sparseById.get(id)?.[0];
    if (!category || !sparse) {
      continue;
    }
    const gains: Gains = { effects: {}, restore: {} };
    const visited = new Set<number>();
    const collect = ({ spell, value }: Trigger): void => {
      if (visited.has(spell)) {
        return;
      }
      visited.add(spell);
      const duration = durationOf(spell);
      for (const row of spellEffects.get(spell) ?? []) {
        applyEffect(row, category, duration, gains, value);
        if (!gains.buff && Object.keys(gains.effects).length > 0) gains.buff = spell;
        const next = triggeredSpell(row);
        if (next) collect(next);
      }
    };
    for (const use of effectsOf(id)) {
      if (num(use.TriggerType) === ON_USE_TRIGGER) {
        collect({ spell: num(use.SpellID) });
      }
    }
    if (Object.keys(gains.effects).length > 0 || Object.keys(gains.restore).length > 0) {
      generated.set(id, toConsumable(id, category, sparse, gains));
    }
  }

  const crafts = craftsByItem(tables, recipeItemsBySpell(tables, sparseById, effectsOf));
  const catalog = [...applyOverrides(generated, sparseById, overrides).values()];
  for (const consumable of catalog) {
    const found = crafts.get(consumable.id);
    if (found && !consumable.crafts) consumable.crafts = found;
  }
  return catalog.sort((a, b) => a.id - b.id);
}
