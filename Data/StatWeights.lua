local _, ns = ...

ns.StatWeightsMeta = {
  status = "provisional",
  source = "Prioridades de Classic Era; pendiente de revisar con las guías de Icy Veins para WoW Forever.",
  reviewed = "2026-11-28",
  scale = "Peso por punto de estadística, de 0 a 1. Solo compara consumibles del mismo slot.",
}

local PHYSICAL_TANK = { stamina = 1.0, armor = 0.05, health = 0.1, agility = 0.6, strength = 0.6, weaponDamage = 0.6 }
local HEALER = { intellect = 0.8, spirit = 0.6, mp5 = 1.0, healingPower = 1.0, stamina = 0.3, health = 0.03 }
local CASTER = { intellect = 0.6, spirit = 0.3, spellPower = 1.0, stamina = 0.3, health = 0.03, mp5 = 0.5 }

ns.StatWeights = {
  WARRIOR = {
    arms = { strength = 1.0, agility = 0.6, attackPower = 0.5, stamina = 0.3, health = 0.03, weaponDamage = 1.0 },
    fury = { strength = 1.0, agility = 0.7, attackPower = 0.5, stamina = 0.3, health = 0.03, weaponDamage = 1.0 },
    protection = PHYSICAL_TANK,
    leveling = { strength = 1.0, agility = 0.5, attackPower = 0.5, stamina = 0.4, health = 0.04, weaponDamage = 1.0 },
  },
  PALADIN = {
    holy = HEALER,
    protection = { stamina = 1.0, armor = 0.05, health = 0.1, strength = 0.5, spellPower = 0.6, intellect = 0.3 },
    retribution = {
      strength = 1.0,
      agility = 0.4,
      attackPower = 0.5,
      intellect = 0.3,
      stamina = 0.3,
      weaponDamage = 1.0,
    },
    leveling = { strength = 1.0, agility = 0.3, attackPower = 0.5, intellect = 0.3, stamina = 0.4, weaponDamage = 1.0 },
  },
  HUNTER = {
    beastMastery = { agility = 1.0, attackPower = 0.5, intellect = 0.3, stamina = 0.3, weaponDamage = 0.8 },
    marksmanship = { agility = 1.0, attackPower = 0.5, intellect = 0.3, stamina = 0.3, weaponDamage = 0.8 },
    survival = { agility = 1.0, attackPower = 0.5, intellect = 0.3, stamina = 0.3, weaponDamage = 0.8 },
    leveling = { agility = 1.0, attackPower = 0.5, intellect = 0.3, stamina = 0.4, weaponDamage = 0.8 },
  },
  ROGUE = {
    assassination = { agility = 1.0, strength = 0.5, attackPower = 0.5, stamina = 0.3, weaponDamage = 1.0 },
    combat = { agility = 1.0, strength = 0.5, attackPower = 0.5, stamina = 0.3, weaponDamage = 1.0 },
    subtlety = { agility = 1.0, strength = 0.5, attackPower = 0.5, stamina = 0.3, weaponDamage = 1.0 },
    leveling = { agility = 1.0, strength = 0.5, attackPower = 0.5, stamina = 0.4, weaponDamage = 1.0 },
  },
  PRIEST = {
    discipline = HEALER,
    holy = HEALER,
    shadow = { spellPower = 1.0, intellect = 0.5, spirit = 0.5, stamina = 0.4, health = 0.04, mp5 = 0.5 },
    leveling = { spellPower = 1.0, spirit = 0.7, intellect = 0.5, stamina = 0.4, health = 0.04, mp5 = 0.5 },
  },
  SHAMAN = {
    elemental = CASTER,
    enhancement = {
      strength = 1.0,
      agility = 0.6,
      attackPower = 0.5,
      intellect = 0.3,
      stamina = 0.3,
      weaponDamage = 1.0,
    },
    restoration = HEALER,
    leveling = { strength = 1.0, agility = 0.4, attackPower = 0.5, intellect = 0.4, stamina = 0.4, weaponDamage = 1.0 },
  },
  MAGE = {
    arcane = CASTER,
    fire = CASTER,
    frost = { intellect = 0.8, spirit = 0.4, spellPower = 1.0, stamina = 0.3, health = 0.03, mp5 = 0.5 },
    leveling = { intellect = 0.8, spirit = 0.5, spellPower = 1.0, stamina = 0.3, health = 0.03, mp5 = 0.5 },
  },
  WARLOCK = {
    affliction = { spellPower = 1.0, stamina = 0.6, intellect = 0.5, spirit = 0.3, health = 0.06 },
    demonology = { spellPower = 1.0, stamina = 0.6, intellect = 0.5, spirit = 0.3, health = 0.06 },
    destruction = CASTER,
    leveling = { spellPower = 1.0, stamina = 0.6, intellect = 0.4, spirit = 0.4, health = 0.06 },
  },
  DRUID = {
    balance = CASTER,
    feral = { strength = 1.0, agility = 0.8, attackPower = 0.5, stamina = 0.6, armor = 0.03, health = 0.06 },
    restoration = HEALER,
    leveling = { strength = 1.0, agility = 0.7, attackPower = 0.5, stamina = 0.5, intellect = 0.3, spirit = 0.3 },
  },
}
