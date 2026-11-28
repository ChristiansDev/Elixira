export type Category = "potion" | "elixir" | "flask" | "food" | "bandage" | "weaponBuff";
export type Faction = "Alliance" | "Horde";

export interface Consumable {
  id: number;
  category: Category;
  group?: string;
  minLevel: number;
  classes?: string[];
  faction?: Faction;
  effects?: Record<string, number>;
  restore?: Record<string, number>;
}
