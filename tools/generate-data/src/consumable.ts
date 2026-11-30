export type Category = "potion" | "elixir" | "flask" | "scroll" | "food" | "bandage" | "weaponBuff";
export type Faction = "Alliance" | "Horde";

export type Profession = "alchemy" | "blacksmithing" | "cooking" | "enchanting" | "firstAid";

export interface Reagent {
  id: number;
  count: number;
}

export interface Craft {
  profession: Profession;
  skill: number;
  /** Objeto de receta que enseña a fabricarlo; si falta, se aprende de otra forma (por ejemplo, con el instructor). */
  recipe?: number;
  reagents: Reagent[];
}

export interface SkillRequirement {
  profession: Profession;
  skill: number;
}

export interface Consumable {
  id: number;
  category: Category;
  group?: string;
  minLevel: number;
  classes?: string[];
  faction?: Faction;
  /** Habilidad de profesión que pide el objeto para usarlo, como las vendas de Primeros auxilios. */
  requires?: SkillRequirement;
  effects?: Record<string, number>;
  restore?: Record<string, number>;
  /** Hechizo del buff que da las estadísticas, para avisar cuando está por expirar. */
  buff?: number;
  crafts?: Craft[];
}
