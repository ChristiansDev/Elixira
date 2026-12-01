local _, ns = ...

local Macros = {}

local QUESTION_MARK_ICON = 134400
local DEFAULT_CHARACTER_MACROS = 18

---Índice de la macro del set, o nil si no existe.
---@param set ElixiraSet
---@return number|nil
local function indexOf(set)
  local index = GetMacroIndexByName(ns.Sets.macroName(set))
  if index and index > 0 then
    return index
  end
  return nil
end

---Indica si queda hueco para otra macro de personaje.
---@return boolean
local function hasCharacterSlot()
  local _, characterCount = GetNumMacros()
  return (characterCount or 0) < (MAX_CHARACTER_MACROS or DEFAULT_CHARACTER_MACROS)
end

---Crea la macro de personaje del set o reescribe su cuerpo si ya existe (CA17.8).
---@param set ElixiraSet
---@return string status ok, combat o full.
---@return number|nil index Índice de la macro si salió bien.
function Macros.sync(set)
  if InCombatLockdown() then
    return "combat"
  end
  local name, body = ns.Sets.macroName(set), ns.Sets.macroBody(set)
  local index = indexOf(set)
  if index then
    return "ok", EditMacro(index, name, nil, body)
  end
  if not hasCharacterSlot() then
    return "full"
  end
  return "ok", CreateMacro(name, QUESTION_MARK_ICON, body, true)
end

---Sincroniza la macro del set y la pone en el cursor para soltarla en la barra (CA17.9).
---@param set ElixiraSet
---@return string status ok, combat o full.
function Macros.pickup(set)
  local status, index = Macros.sync(set)
  if status == "ok" and index then
    PickupMacro(index)
  end
  return status
end

---Reescribe la macro del set solo si ya existe, para que la barra quede al día (CA17.17).
---@param set ElixiraSet
function Macros.refresh(set)
  if not InCombatLockdown() and indexOf(set) then
    Macros.sync(set)
  end
end

---Borra la macro del set si existe (CA17.10).
---@param set ElixiraSet
---@return string status ok o combat.
function Macros.remove(set)
  if InCombatLockdown() then
    return "combat"
  end
  local index = indexOf(set)
  if index then
    DeleteMacro(index)
  end
  return "ok"
end

ns.Macros = Macros
