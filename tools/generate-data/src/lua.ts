import type { Consumable, Craft } from "./consumable.ts";

/**
 * Escribe un valor simple de Lua.
 * @param value Texto o número.
 * @returns El literal Lua.
 */
function literal(value: string | number): string {
  return typeof value === "number" ? String(value) : JSON.stringify(value);
}

/**
 * Escribe una tabla Lua de claves ordenadas alfabéticamente.
 * @param record Registro de clave a número.
 * @returns La tabla Lua en una línea.
 */
function sortedTable(record: Record<string, number>): string {
  const fields = Object.keys(record)
    .sort()
    .map((key) => `${key} = ${literal(record[key] ?? 0)}`);
  return `{ ${fields.join(", ")} }`;
}

/**
 * Escribe un conjunto Lua con los nombres ordenados como claves a true.
 * @param names Nombres del conjunto.
 * @returns La tabla Lua en una línea.
 */
function setTable(names: string[]): string {
  return `{ ${[...names].sort().map((name) => `${name} = true`).join(", ")} }`;
}

/**
 * Escribe la receta de un consumible con sus materiales en el orden recibido.
 * @param craft Receta del consumible.
 * @returns La tabla Lua en una línea.
 */
function craftTable(craft: Craft): string {
  const reagents = craft.reagents.map(({ id, count }) => `{ id = ${id}, count = ${count} }`).join(", ");
  return `{ profession = ${literal(craft.profession)}, skill = ${craft.skill}, reagents = { ${reagents} } }`;
}

/**
 * Escribe un consumible como tabla Lua con sus campos en orden fijo.
 * @param consumable Consumible a escribir.
 * @returns La tabla Lua en una línea.
 */
function consumableToLua(consumable: Consumable): string {
  const fields = [`id = ${consumable.id}`, `category = ${literal(consumable.category)}`];
  if (consumable.group) fields.push(`group = ${literal(consumable.group)}`);
  fields.push(`minLevel = ${consumable.minLevel}`);
  if (consumable.classes) {
    fields.push(`classes = ${setTable(consumable.classes)}`);
  }
  if (consumable.faction) fields.push(`faction = ${literal(consumable.faction)}`);
  if (consumable.effects) fields.push(`effects = ${sortedTable(consumable.effects)}`);
  if (consumable.restore) fields.push(`restore = ${sortedTable(consumable.restore)}`);
  if (consumable.craft) fields.push(`craft = ${craftTable(consumable.craft)}`);
  return `{ ${fields.join(", ")} }`;
}

/**
 * Genera el contenido de Data/Consumables.lua, ordenado por id para que los cambios sean fáciles de revisar.
 * @param consumables Catálogo de consumibles.
 * @returns El archivo Lua completo.
 */
export function toLuaModule(consumables: Consumable[]): string {
  const lines = [...consumables].sort((a, b) => a.id - b.id).map((item) => `  ${consumableToLua(item)},`);
  return ["local _, ns = ...", "", "ns.Consumables = {", ...lines, "}", ""].join("\n");
}
