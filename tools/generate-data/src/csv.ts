export type Row = Record<string, string>;

/**
 * Convierte un CSV con cabecera (RFC 4180: comillas, comas y saltos de línea dentro de campos) en filas por nombre de columna.
 * @param text Contenido completo del CSV.
 * @returns Una fila por registro, con las claves de la cabecera.
 * @throws Si una fila no tiene el mismo número de columnas que la cabecera.
 */
export function parseCsv(text: string): Row[] {
  const records = splitRecords(text);
  const header = records.shift() ?? [];
  return records.map((fields, index) => {
    if (fields.length !== header.length) {
      throw new Error(`Fila ${index + 2}: ${fields.length} columnas, se esperaban ${header.length}`);
    }
    return Object.fromEntries(header.map((name, column) => [name, fields[column] ?? ""]));
  });
}

/**
 * Separa el texto en registros y campos, ignorando líneas vacías.
 * @param text Contenido del CSV.
 * @returns Lista de registros, cada uno con sus campos sin comillas.
 */
function splitRecords(text: string): string[][] {
  const records: string[][] = [];
  let fields: string[] = [];
  let field = "";
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const char = text[i];
    if (quoted) {
      if (char === '"' && text[i + 1] === '"') {
        field += '"';
        i++;
      } else if (char === '"') {
        quoted = false;
      } else {
        field += char;
      }
    } else if (char === '"') {
      quoted = true;
    } else if (char === ",") {
      fields.push(field);
      field = "";
    } else if (char === "\n" || char === "\r") {
      if (char === "\r" && text[i + 1] === "\n") {
        i++;
      }
      fields.push(field);
      if (fields.length > 1 || fields[0] !== "") {
        records.push(fields);
      }
      fields = [];
      field = "";
    } else {
      field += char;
    }
  }
  if (field !== "" || fields.length > 0) {
    fields.push(field);
    records.push(fields);
  }
  return records;
}
