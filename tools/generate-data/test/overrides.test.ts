import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";
import { readOverrides } from "../src/overrides.ts";

describe("overrides.json", () => {
  it("el archivo real tiene la forma esperada y no repite ids", () => {
    const overrides = readOverrides(fileURLToPath(new URL("../overrides.json", import.meta.url)));
    const ids = overrides.items.map((item) => item.id);
    expect(new Set(ids).size).toBe(ids.length);
    expect(overrides.items.every((item) => item.category && item.group)).toBe(true);
  });
});
