import { readFileSync } from "node:fs";
import { join } from "node:path";
import { parseCsv, type Row } from "./csv.ts";

export const TABLES = {
  item: { file: "Item", columns: ["ID", "ClassID", "SubclassID"] },
  itemSparse: {
    file: "ItemSparse",
    columns: ["ID", "RequiredLevel", "AllowableClass", "AllowableRace_0", "RequiredSkill", "RequiredSkillRank"],
  },
  itemXItemEffect: { file: "ItemXItemEffect", columns: ["ItemID", "ItemEffectID"] },
  itemEffect: { file: "ItemEffect", columns: ["ID", "SpellID", "TriggerType"] },
  spellEffect: {
    file: "SpellEffect",
    columns: [
      "SpellID",
      "Effect",
      "EffectAura",
      "EffectBasePointsF",
      "EffectMiscValue_0",
      "EffectAuraPeriod",
      "EffectItemType",
      "EffectTriggerSpell",
    ],
  },
  spellMisc: { file: "SpellMisc", columns: ["SpellID", "DurationIndex"] },
  spellDuration: { file: "SpellDuration", columns: ["ID", "Duration"] },
  skillLineAbility: { file: "SkillLineAbility", columns: ["SkillLine", "Spell", "MinSkillLineRank", "TrivialSkillLineRankLow"] },
  spellReagents: { file: "SpellReagents", columns: ["SpellID", "Reagent_0", "ReagentCount_0"] },
} as const;

export type TableName = keyof typeof TABLES;
export type Tables = Record<TableName, Row[]>;

/**
 * Comprueba que el CSV tenga las columnas que usa el generador.
 * @param table Nombre de la tabla DB2, para el mensaje de error.
 * @param rows Filas leídas.
 * @param columns Columnas obligatorias.
 * @throws Si falta alguna columna.
 */
export function assertColumns(table: string, rows: Row[], columns: readonly string[]): void {
  const present = new Set(Object.keys(rows[0] ?? {}));
  const missing = columns.filter((column) => !present.has(column));
  if (missing.length > 0) {
    throw new Error(`${table}: faltan columnas ${missing.join(", ")}`);
  }
}

/**
 * Lee las tablas DB2 exportadas en CSV desde una carpeta.
 * @param directory Carpeta con un archivo <Tabla>.csv por tabla.
 * @returns Las filas de cada tabla, ya validadas.
 */
export function readTables(directory: string): Tables {
  const entries = Object.entries(TABLES).map(([name, { file, columns }]) => {
    const rows = parseCsv(readFileSync(join(directory, `${file}.csv`), "utf8"));
    assertColumns(file, rows, columns);
    return [name, rows];
  });
  return Object.fromEntries(entries) as Tables;
}
