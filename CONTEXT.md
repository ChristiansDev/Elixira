# Contexto de Elixira

Lenguaje del dominio y convenciones. El plan del MVP está en [docs/plan-mvp.md](docs/plan-mvp.md).

## Lenguaje del dominio

| Término | Significado |
|---|---|
| Profile | Clase, especialización, rol, nivel, facción y profesiones del personaje. |
| Consumable | Registro de `Data/Consumables.lua`: id, categoría, nivel mínimo, restricciones, efectos, recuperación, grupo y receta. |
| Slot | Unidad de recomendación: categoría + grupo (por ejemplo `potion/health`). Se recomienda uno por slot. |
| Recommendation | La mejor opción de un slot para un perfil. |
| Verdict | Lo que dice el tooltip de un objeto: `recommended`, `outclassed`, `notUseful` o `unusable`. |
| Auction map | Mapa con casa de subastas: capital de la facción o mapa donde el jugador abrió la subasta. Ver [docs/auction-reminder.md](docs/auction-reminder.md). |
| Snooze | Aplazamiento de 24 horas del aviso de subasta para un consumible que el jugador no encontró. |
| CraftStatus | `canCraft` (conoce la receta, con los materiales que faltan en las bolsas) o `availableForSkill` (su habilidad la alcanza pero no la conoce). |

## Convenciones

- `Domain/` es Lua 5.1 puro y no llama a la API de WoW. Solo `Adapters/` y `UI/` la usan.
- Cada archivo empieza con `local _, ns = ...`. Las únicas globales son las de `.luacheckrc`.
- Funciones documentadas en su firma con anotaciones LuaLS. Sin comentarios en línea.
- Pruebas primero: cada criterio de la especificación es un caso de `busted` en `spec/`.
- Todo texto visible pasa por `ns.L`.

## Comandos

```sh
busted        # pruebas
luacheck .    # estilo y globales
```
