# Contexto de Elixira

Lenguaje del dominio y convenciones. El plan del MVP está en [docs/plan-mvp.md](docs/plan-mvp.md).

## Lenguaje del dominio

| Término | Significado |
|---|---|
| Profile | Clase, especialización, rol, nivel, facción y profesiones del personaje. |
| Consumable | Registro de `Data/Consumables.lua`: id, categoría, nivel mínimo, restricciones, efectos, recuperación, grupo y receta. |
| Slot | Unidad de recomendación: categoría + grupo (por ejemplo `potion/health`). Se recomienda uno por slot. |
| Recommendation | La mejor opción de un slot para un perfil. Entra todo lo útil para la clase; la especialización activa solo decide el orden (RF18). |
| Verdict | Lo que dice el tooltip de un objeto: `recommended`, `outclassed`, `notUseful` o `unusable`. |
| Buff | Hechizo del aura que da las estadísticas de un consumible; con él se avisa antes de que expire. |
| Set | Lista con nombre de bebibles para antes de empezar (elixir, frasco, poción de buff; sin pociones de vida ni maná) que se usan en cola, uno por pulsación, desde una macro de personaje `ELX <nombre>`. |
| Version notice | Aviso de nueva versión (RF19): las copias de Elixira comparten `VER:X.Y.Z` por mensajes de addon y se avisa una vez por sesión si otro jugador tiene una mayor. |
| Protección elemental | Resistencia (`fireResistance`...) o absorción de daño (`fireAbsorb`...) de un elemento: fuego, naturaleza, escarcha, sombras, arcano o sagrado. No compite en Recomendaciones; se lista en la sección Resistencias (RF20). |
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
