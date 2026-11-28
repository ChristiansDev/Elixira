import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { TABLES } from "./db2.ts";

const WAGO_ORIGIN = "https://wago.tools";
const BUILD_PATTERN = /^\d+\.\d+\.\d+\.\d+$/;
const MAX_BYTES = 200 * 1024 * 1024;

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
