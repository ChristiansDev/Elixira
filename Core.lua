local _, ns = ...

---Atiende los comandos /elixira y /elx.
---@param _ string Texto escrito tras el comando; aún no se usa.
function ns.onSlashCommand(_)
  print(ns.L.SLASH_HELP)
end

SLASH_ELIXIRA1 = "/elixira"
SLASH_ELIXIRA2 = "/elx"
SlashCmdList.ELIXIRA = ns.onSlashCommand
