local _, ns = ...

local Auras = {}

local MAX_BUFFS = 40
local MS_PER_SECOND = 1000
local BUFF_FILTER = "HELPFUL"
local MAIN_HAND_SLOT, OFF_HAND_SLOT = 16, 17

local readable = ns.Secrets.readable
local knownBuffs, knownWeapons = {}, {}

---Indica si el cliente oculta un aura del jugador; pedirla en ese caso lanza un error (CA13.6).
---@param index number|nil Posición del buff, o nil para preguntar por todas las auras.
---@return boolean
local function isSecretAura(index)
  if not C_Secrets then
    return false
  end
  if not index then
    return C_Secrets.ShouldAurasBeSecret() == true
  end
  return C_Secrets.ShouldUnitAuraIndexBeSecret("player", index, BUFF_FILTER) == true
end

---Lee los buffs del jugador que da un consumible del catálogo, sin pedir los que el cliente oculta.
---@param spells table<number, number> Hechizos de buff del catálogo.
---@return ElixiraReadEffect[] buffs
---@return boolean complete Si el cliente dejó leer todos los buffs.
local function readBuffs(spells)
  local buffs = {}
  if isSecretAura() then
    return buffs, false
  end
  local complete = true
  for index = 1, MAX_BUFFS do
    if isSecretAura(index) then
      complete = false
    else
      local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
      if not aura then
        return buffs, complete
      end
      local spellId, expires = aura.spellId, aura.expirationTime
      if not readable(spellId, expires, aura.name) then
        complete = false
      elseif spells[spellId] then
        buffs[#buffs + 1] = { key = "spell:" .. spellId, name = aura.name, icon = aura.icon, expires = expires or 0 }
      end
    end
  end
  return buffs, complete
end

---Lee los encantamientos temporales de las armas, como piedras de afilar y aceites.
---@param now number
---@return ElixiraReadEffect[] weapons
---@return boolean complete Si el cliente dejó leerlos.
local function readWeapons(now)
  local hasMain, mainMs, _, _, hasOff, offMs = GetWeaponEnchantInfo()
  local weapons = {}
  if not readable(hasMain, mainMs, hasOff, offMs) then
    return weapons, false
  end
  if hasMain then
    weapons[#weapons + 1] = {
      key = "weapon:main",
      name = ns.L.EXPIRY_WEAPON_MAIN,
      icon = GetInventoryItemTexture("player", MAIN_HAND_SLOT),
      expires = now + mainMs / MS_PER_SECOND,
    }
  end
  if hasOff then
    weapons[#weapons + 1] = {
      key = "weapon:off",
      name = ns.L.EXPIRY_WEAPON_OFF,
      icon = GetInventoryItemTexture("player", OFF_HAND_SLOT),
      expires = now + offMs / MS_PER_SECOND,
    }
  end
  return weapons, true
end

---Devuelve los efectos de consumibles activos en el jugador con los segundos que les quedan (RF13).
---Lo que el cliente oculta, como las auras en combate, se cuenta con lo último que se pudo leer (CA13.8).
---@param spells table<number, number> Hechizos de buff del catálogo (Catalog.buffSpells).
---@return ElixiraActiveEffect[]
function Auras.active(spells)
  local now = GetTime()
  local buffs, buffsComplete = readBuffs(spells)
  local weapons, weaponsComplete = readWeapons(now)
  local active = ns.Expiry.track(knownBuffs, buffs, buffsComplete, now)
  for _, effect in ipairs(ns.Expiry.track(knownWeapons, weapons, weaponsComplete, now)) do
    active[#active + 1] = effect
  end
  return active
end

---Olvida los buffs recordados, porque al morir desaparecen; los encantamientos de arma se conservan (CA13.9).
function Auras.forgetBuffs()
  for key in pairs(knownBuffs) do
    knownBuffs[key] = nil
  end
end

ns.Auras = Auras
