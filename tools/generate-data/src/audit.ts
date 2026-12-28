import { parseCsv, type Row } from "./csv.ts";
import { downloadTables, fetchLatestBuild, wagoCsvUrl } from "./download.ts";
import { readTables } from "./db2.ts";
import { readOverrides } from "./overrides.ts";
import { buildCatalog } from "./transform.ts";

const n = (v: string | undefined): number => Number.parseFloat(v ?? "") || 0;
const by = (rows: Row[], c: string): Map<number, Row[]> => {
  const m = new Map<number, Row[]>();
  for (const r of rows) { const k = n(r[c]); const l = m.get(k); if (l) l.push(r); else m.set(k, [r]); }
  return m;
};
const build = await fetchLatestBuild();
await downloadTables(build, `cache/${build}`);
const t = readTables(`cache/${build}`);
const get = async (table: string): Promise<Row[]> => {
  const r = await fetch(wagoCsvUrl(table, build));
  if (!r.ok) { console.log(`#ERR ${table} ${r.status}`); return []; }
  return parseCsv(await r.text());
};
const names = by(await get("SpellName"), "ID");
const texts = by(await get("Spell"), "ID");
const catalog = new Map(buildCatalog(t, { exclude: [], groupClasses: {}, items: [] }).map((c) => [c.id, c]));
const excluded = new Set(readOverrides("overrides.json").exclude);
const sparse = by(t.itemSparse, "ID"), links = by(t.itemXItemEffect, "ItemID"), fx = by(t.itemEffect, "ID");
const se = by(t.spellEffect, "SpellID"), misc = by(t.spellMisc, "SpellID"), dur = by(t.spellDuration, "ID");
const abil = by(t.skillLineAbility, "Spell");
const made = new Map<number, string[]>();
for (const r of t.spellEffect) if (n(r.Effect) === 24) for (const a of abil.get(n(r.SpellID)) ?? [])
  made.set(n(r.EffectItemType), [...(made.get(n(r.EffectItemType)) ?? []), `${n(a.SkillLine)}:${n(a.TrivialSkillLineRankLow)}`]);
const walk = (s: number, seen: Set<number>): object[] => {
  if (!s || seen.has(s)) return [];
  seen.add(s);
  const rows = se.get(s) ?? [];
  return [{ s, n: names.get(s)?.[0]?.Name_lang, d: texts.get(s)?.[0]?.Description_lang?.slice(0, 220), a: texts.get(s)?.[0]?.AuraDescription_lang?.slice(0, 120),
    ms: n(dur.get(n(misc.get(s)?.[0]?.DurationIndex))?.[0]?.Duration),
    e: rows.map((r) => [n(r.Effect), n(r.EffectAura), n(r.EffectBasePointsF), n(r.EffectMiscValue_0), n(r.EffectTriggerSpell)].join("/")) },
    ...rows.flatMap((r) => walk(n(r.EffectTriggerSpell), seen))];
};
console.log(`#BUILD ${build} sparse=${Object.keys(t.itemSparse[0] ?? {}).join(",")}`);
let count = 0;
for (const i of t.item) {
  const id = n(i.ID), c = n(i.ClassID), sub = n(i.SubclassID), sp = sparse.get(id)?.[0];
  if ([2, 4, 9].includes(c)) continue;
  const uses = (links.get(id) ?? []).flatMap((l) => fx.get(n(l.ItemEffectID)) ?? []);
  const spells = uses.flatMap((u) => walk(n(u.SpellID), new Set()));
  const cat = catalog.get(id);
  if (!(c === 0 && [1, 2, 3, 5].includes(sub)) && !JSON.stringify(spells).includes('"6/')) continue;
  count++;
  console.log("@@" + JSON.stringify({ id, name: sp?.Display_lang, k: `${c}.${sub}`, lvl: n(sp?.RequiredLevel), il: n(sp?.ItemLevel), q: n(sp?.OverallQualityID), b: n(sp?.Bonding), ex: excluded.has(id) || undefined,
    cls: n(sp?.AllowableClass), g: cat?.group, ef: cat?.effects, re: cat?.restore, tt: uses.map((u) => n(u.TriggerType)).join(), made: made.get(id), spells }));
}
console.log(`#END ${count}`);
