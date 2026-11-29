local loader = require("spec.support.loader")

local ALLOWED_GLOBALS = {
  SLASH_ELIXIRA1 = true,
  SLASH_ELIXIRA2 = true,
  ElixiraDB = true,
  ElixiraVendors = true,
}

---Indica si existe un archivo en la ruta dada.
---@param path string
---@return boolean
local function fileExists(path)
  local handle = io.open(path, "r")
  if handle then
    handle:close()
  end
  return handle ~= nil
end

describe("Elixira.toc", function()
  it("declara las SavedVariables por personaje", function()
    local toc = assert(io.open("Elixira.toc")):read("*a")
    assert.truthy(toc:find("## SavedVariablesPerCharacter: ElixiraDB", 1, true))
  end)

  it("RV5: declara los vendedores aprendidos como SavedVariables de la cuenta", function()
    local toc = assert(io.open("Elixira.toc")):read("*a")
    assert.truthy(toc:find("## SavedVariables: ElixiraVendors", 1, true))
  end)

  it("solo lista archivos que existen", function()
    local files = loader.tocFiles("Elixira.toc")
    assert.is_true(#files > 0)
    for _, path in ipairs(files) do
      assert.is_true(fileExists(path), "falta " .. path)
    end
  end)

  it("carga todos los archivos sin crear globales no permitidas", function()
    local _, _, created = loader.loadAddon()
    for _, name in ipairs(created) do
      assert.is_true(ALLOWED_GLOBALS[name] == true, "global no permitida: " .. tostring(name))
    end
  end)

  it("registra los comandos /elixira y /elx", function()
    local _, env, _, api = loader.loadAddon()
    assert.are.equal("/elixira", env.SLASH_ELIXIRA1)
    assert.are.equal("/elx", env.SLASH_ELIXIRA2)
    assert.is_function(api.SlashCmdList.ELIXIRA)
  end)
end)

describe("Locales", function()
  it("devuelve la propia clave cuando falta una traducción", function()
    local ns = loader.loadAddon()
    assert.are.equal("UNKNOWN_KEY", ns.L.UNKNOWN_KEY)
  end)

  it("aplica el español cuando el cliente está en esES o esMX", function()
    local en = loader.loadAddon().L
    for _, code in ipairs({ "esES", "esMX" }) do
      local es = loader.loadAddon({ GetLocale = function() return code end }).L
      assert.are_not.equal(en.SLASH_HELP, es.SLASH_HELP)
    end
  end)
end)
