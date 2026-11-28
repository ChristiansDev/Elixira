local loader = require("spec.support.loader")

local LOCALES = { "esES", "esMX" }

---Lee las traducciones que define un archivo de idioma, sin el respaldo a inglés.
---@param code string Código del cliente, por ejemplo "esES".
---@return table<string, string>
local function strings(code)
  local api = { GetLocale = function() return code end }
  if code == "enUS" then
    return loader.loadFiles({ "Locales/enUS.lua" }, api).L
  end
  local ns = { L = {} }
  loader.load({ "Locales/" .. code .. ".lua" }, (loader.sandbox(api)), ns)
  return ns.L
end

---Devuelve los marcadores de formato de un texto en orden, por ejemplo "%d%s".
---@param text string
---@return string
local function placeholders(text)
  local found = {}
  for marker in text:gmatch("%%[ds]") do
    found[#found + 1] = marker
  end
  return table.concat(found)
end

describe("Locales", function()
  local english = strings("enUS")

  for _, code in ipairs(LOCALES) do
    it(code .. " traduce exactamente las claves de enUS con los mismos marcadores", function()
      local translated = strings(code)
      for key, text in pairs(english) do
        assert.is_string(rawget(translated, key), code .. ": falta " .. key)
        assert.are.equal(placeholders(text), placeholders(translated[key]), code .. ": marcadores de " .. key)
      end
      for key in pairs(translated) do
        assert.is_string(rawget(english, key), code .. ": clave sobrante " .. key)
      end
    end)
  end
end)
