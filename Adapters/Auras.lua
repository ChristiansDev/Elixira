local _, ns = ...

local Auras = {}

local MAX_BUFFS = 40
local MS_PER_SECOND = 1000
local BUFF_FILTER = "HELPFUL"
local MAIN_HAND_SLOT, OFF_HAND_SLOT = 16, 17

---Indica si el cliente deja leer todos los valores; los secretos se ignoran (CA13.6).
---@param ... any
---@return boolean
local function readable(...)
  if not issecretvalue then
    return true
  end
  for index = 1, select("#", ...) do
    if issecretvalue((select(index, ...))) then
      return false
    end
  end
  return true
end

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
---@param now number
---@param active ElixiraActiveEffect[] Se modifica.
local function addBuffs(spells, now, active)
  if isSecretAura() then
    return
  end
  for index = 1, MAX_BUFFS do
    if not isSecretAura(index) then
      local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
      if not aura then
        return
      end
      local spellId, expires = aura.spellId, aura.expirationTime
      if readable(spellId, expires, aura.name) and spells[spellId] then
        local remaining = (expires or 0) > 0 and expires - now or 0
        active[#active + 1] = { key = "spell:" .. spellId, name = aura.name, icon = aura.icon, remaining = remaining }
      end
    end
  end
end

---Lee los encantamientos temporales de las armas, como piedras de afilar y aceites.
---@param active ElixiraActiveEffect[] Se modifica.
local function addWeapons(active)
  local hasMain, mainMs, _, _, hasOff, offMs = GetWeaponEnchantInfo()
  if not readable(hasMain, mainMs, hasOff, offMs) then
    return
  end
  if hasMain then
    active[#active + 1] = {
      key = "weapon:main",
      name = ns.L.EXPIRY_WEAPON_MAIN,
      icon = GetInventoryItemTexture("player", MAIN_HAND_SLOT),
      remaining = mainMs / MS_PER_SECOND,
    }
  end
  if hasOff then
    active[#active + 1] = {
      key = "weapon:off",
      name = ns.L.EXPIRY_WEAPON_OFF,
      icon = GetInventoryItemTexture("player", OFF_HAND_SLOT),
      remaining = offMs / MS_PER_SECOND,
    }
  end
end

---Devuelve los efectos de consumibles activos en el jugador con los segundos que les quedan (RF13).
---@param spells table<number, number> Hechizos de buff del catálogo (Catalog.buffSpells).
---@return ElixiraActiveEffect[]
function Auras.active(spells)
  local active = {}
  addBuffs(spells, GetTime(), active)
  addWeapons(active)
  return active
end

ns.Auras = Auras
