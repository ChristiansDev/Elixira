import { readFileSync } from "node:fs";
import { join } from "node:path";
import { parseCsv, type Row } from "./csv.ts";

const dir = process.argv[2];
const read = (file: string): Row[] => parseCsv(readFileSync(join(dir, `${file}.csv`), "utf8"));
const by = (rows: Row[], col: string) => {
  const m = new Map<string, Row[]>();
  for (const r of rows) m.set(r[col], [...(m.get(r[col]) ?? []), r]);
  return m;
};
const items = read("Item");
const sparse = by(read("ItemSparse"), "ID");
const links = by(read("ItemXItemEffect"), "ItemID");
const effects = by(read("ItemEffect"), "ID");
const spellEffects = by(read("SpellEffect"), "SpellID");
const misc = by(read("SpellMisc"), "SpellID");
const durations = by(read("SpellDuration"), "ID");
const catalog = new Set([...readFileSync(process.argv[3], "utf8").matchAll(/\{ id = (\d+),/g)].map((m) => m[1]));
const describe = (spell: string, depth: number): string => {
  if (depth > 2 || spell === "0") return "";
  const duration = durations.get(misc.get(spell)?.[0]?.DurationIndex ?? "")?.[0]?.Duration ?? "?";
  const parts = (spellEffects.get(spell) ?? []).map((e) => {
    const t = e.EffectTriggerSpell && e.EffectTriggerSpell !== "0" ? ` -> {${describe(e.EffectTriggerSpell, depth + 1)}}` : "";
    return `E${e.Effect}/A${e.EffectAura} b=${e.EffectBasePointsF} m=${e.EffectMiscValue_0} p=${e.EffectAuraPeriod}${t}`;
  });
  return `s${spell} d=${duration} [${parts.join("; ")}]`;
};
for (const item of items) {
  if (item.ClassID !== "0" || catalog.has(item.ID)) continue;
  const s = sparse.get(item.ID)?.[0];
  if (!s) continue;
  const uses = (links.get(item.ID) ?? []).flatMap((l) => effects.get(l.ItemEffectID) ?? []);
  const spells = uses.map((u) => `t${u.TriggerType} ${describe(u.SpellID, 0)}`).join(" | ");
  console.log(`DIAG ${item.ID} sub=${item.SubclassID} lvl=${s.RequiredLevel} skill=${s.RequiredSkill} "${s.Display_lang}" ${spells}`);
}
