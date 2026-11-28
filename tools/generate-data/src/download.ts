import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { TABLES } from "./db2.ts";

const WAGO_ORIGIN = "https://wago.tools";
const BUILD_PATTERN = /^\d+\.\d+\.\d+\.\d+$/;
const MAX_BYTES = 200 * 1024 * 1024;
const FOREVER_PRODUCT = "wowf";

/**
 * Valida un número de compilación del cliente, por ejemplo 1.15.8.65000.
 * @param build Texto recibido por línea de comandos.
 * @returns El mismo texto si es válido.
 * @throws Si no tiene el formato de cuatro números separados por puntos.
 */
export function assertBuild(build: string): string {
  if (!BUILD_PATTERN.test(build)) {
    throw new Error(`Compilación no válida: ${JSON.stringify(build)}`);
  }
  return build;
}

/**
 * Elige la compilación más reciente de un producto en la lista de compilaciones de wago.tools.
 * La lista viene ordenada de la más nueva a la más vieja.
 * @param builds Respuesta JSON de https://wago.tools/api/builds.
 * @param product Producto del cliente; wowf es WoW Forever.
 * @returns La versión ya validada, por ejemplo 1.60.1.71139.
 * @throws Si el producto no aparece o la versión no tiene el formato esperado.
 */
export function latestBuild(builds: unknown, product = FOREVER_PRODUCT): string {
  const list = builds && typeof builds === "object" ? (builds as Record<string, unknown>)[product] : undefined;
  const first = Array.isArray(list) ? (list[0] as { version?: unknown } | undefined) : undefined;
  if (typeof first?.version !== "string") {
    throw new Error(`wago.tools no lista compilaciones de ${product}`);
  }
  return assertBuild(first.version);
}

/**
 * Consulta en wago.tools la compilación más reciente de WoW Forever.
 * @returns La versión ya validada.
 * @throws Si la respuesta falla, redirige a otro dominio o no trae el producto.
 */
export async function fetchLatestBuild(): Promise<string> {
  const response = await fetch(new URL("/api/builds", WAGO_ORIGIN), { redirect: "follow" });
  if (!response.ok || new URL(response.url).origin !== WAGO_ORIGIN) {
    throw new Error(`api/builds: respuesta ${response.status} desde ${response.url}`);
  }
  return latestBuild(await response.json());
}

/**
 * Construye la URL de exportación CSV de una tabla DB2 en wago.tools.
 * @param table Nombre de la tabla DB2.
 * @param build Compilación del cliente ya validada.
 * @returns URL HTTPS de wago.tools.
 */
export function wagoCsvUrl(table: string, build: string): string {
  const url = new URL(`/db2/${encodeURIComponent(table)}/csv`, WAGO_ORIGIN);
  url.searchParams.set("build", assertBuild(build));
  return url.toString();
}

/**
 * Descarga las tablas DB2 que usa el generador desde wago.tools a una carpeta local.
 * @param build Compilación del cliente.
 * @param directory Carpeta de destino; se crea si no existe.
 * @throws Si una descarga falla, redirige a otro dominio o supera el tamaño máximo.
 */
export async function downloadTables(build: string, directory: string): Promise<void> {
  mkdirSync(directory, { recursive: true });
  for (const { file } of Object.values(TABLES)) {
    const response = await fetch(wagoCsvUrl(file, build), { redirect: "follow" });
    if (!response.ok || new URL(response.url).origin !== WAGO_ORIGIN) {
      throw new Error(`${file}: respuesta ${response.status} desde ${response.url}`);
    }
    const body = await response.text();
    if (body.length > MAX_BYTES) {
      throw new Error(`${file}: supera ${MAX_BYTES} bytes`);
    }
    writeFileSync(join(directory, `${file}.csv`), body);
  }
}
