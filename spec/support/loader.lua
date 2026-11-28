local M = {}

M.ADDON_NAME = "Elixira"

---Lee un archivo .toc y devuelve los archivos Lua en orden de carga, sin metadatos ni librerías externas.
---@param tocPath string Ruta del archivo .toc.
---@return string[] files Rutas relativas a la carpeta del addon.
function M.tocFiles(tocPath)
  local files = {}
  for line in io.lines(tocPath) do
    local entry = line:gsub("^%s+", ""):gsub("%s+$", "")
    local isMetadata = entry:sub(1, 1) == "#"
    local isExternalLib = entry:find("^Libs[/\\]") ~= nil
    if entry ~= "" and not isMetadata and not isExternalLib then
      files[#files + 1] = (entry:gsub("\\", "/"))
    end
  end
  return files
end

---Crea un entorno aislado que lee de la API simulada y luego de la biblioteca estándar, y registra las globales nuevas.
---@param api table API simulada creada con spec.support.wow_api.
---@return table env Entorno para setfenv.
---@return table created Nombres de las globales que los archivos intentaron crear.
function M.sandbox(api)
  local created = {}
  local env = setmetatable({}, {
    __index = function(_, key)
      local value = api[key]
      if value == nil then
        value = _G[key]
      end
      return value
    end,
    __newindex = function(t, key, value)
      created[#created + 1] = key
      rawset(t, key, value)
    end,
  })
  return env, created
end

---Ejecuta los archivos del addon como el cliente: cada uno recibe el nombre del addon y la tabla privada.
---@param files string[] Rutas en orden de carga.
---@param env table Entorno creado con sandbox.
---@param ns table|nil Tabla privada del addon; se crea si no se pasa.
---@return table ns La tabla privada tras cargar todos los archivos.
function M.load(files, env, ns)
  ns = ns or {}
  for _, path in ipairs(files) do
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk(M.ADDON_NAME, ns)
  end
  return ns
end

---Carga el addon completo desde Elixira.toc en un entorno aislado.
---@param overrides table|nil Valores para la API simulada.
---@return table ns Tabla privada del addon.
---@return table env Entorno usado.
---@return table created Globales creadas.
---@return table api API simulada usada.
function M.loadAddon(overrides)
  local api = require("spec.support.wow_api").new(overrides)
  local env, created = M.sandbox(api)
  local ns = M.load(M.tocFiles("Elixira.toc"), env)
  return ns, env, created, api
end

---Carga solo los archivos indicados, con una API de WoW opcional, para probar módulos aislados.
---@param files string[] Rutas en orden de carga.
---@param api table|nil Funciones globales simuladas; sin ella, el entorno solo tiene la biblioteca estándar.
---@return table ns Tabla privada del addon.
function M.loadFiles(files, api)
  local env = M.sandbox(api or {})
  return M.load(files, env)
end

return M
