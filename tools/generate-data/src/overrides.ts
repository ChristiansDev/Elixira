import { readFileSync } from "node:fs";
import type { Consumable } from "./consumable.ts";

export type OverrideItem = Partial<Consumable> & { id: number };

export interface Overrides {
  exclude: number[];
  groupClasses: Record<string, string[]>;
  items: OverrideItem[];
}

/**
 * Lee y valida el archivo de correcciones manuales.
 * @param path Ruta de overrides.json.
 * @returns Las correcciones con la forma esperada.
 * @throws Si falta alguna sección o un objeto no tiene id numérico.
 */
export function readOverrides(path: string): Overrides {
  const raw: unknown = JSON.parse(readFileSync(path, "utf8"));
  if (typeof raw !== "object" || raw === null) {
    throw new Error("overrides.json debe ser un objeto");
  }
  const { exclude, groupClasses, items } = raw as Record<string, unknown>;
  if (!Array.isArray(exclude) || !Array.isArray(items) || typeof groupClasses !== "object" || groupClasses === null) {
    throw new Error("overrides.json necesita exclude, groupClasses e items");
  }
  for (const item of items) {
    if (typeof item?.id !== "number") {
      throw new Error(`overrides.json: objeto sin id numérico: ${JSON.stringify(item)}`);
    }
  }
  return { exclude, groupClasses: groupClasses as Record<string, string[]>, items };
}
