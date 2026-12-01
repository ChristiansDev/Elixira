# Plan de implementación del MVP de Elixira

Fuente: [especificación aprobada](https://claude.ai/artifact/TzcM7S6dQxKYLvTZJ88a57) (RF1–RF9, RNF1–RNF3).
Método: Spec Driven Development + TDD. Cada criterio Dado/Cuando/Entonces se escribe primero como prueba `busted` que falla, después el código mínimo que la pasa, y luego se refactoriza.

## 1. Principios

- **Dominio en Lua 5.1 puro.** `Domain/` no toca la API de WoW; recibe todo por parámetro y se prueba fuera del cliente.
- **Adaptadores finos.** Solo `Adapters/` y `UI/` llaman a la API del juego. Las pruebas de adaptadores usan una API simulada (`spec/support/wow_api.lua`).
- **Un espacio de nombres.** Cada archivo empieza con `local _, ns = ...`. Globales permitidas: `SLASH_ELIXIRA1/2`, `SlashCmdList.ELIXIRA` y `ElixiraDB` (SavedVariables). `luacheck` lo hace cumplir.
- **Solo eventos.** Nada por fotograma. Se recalcula con `PLAYER_LEVEL_UP`, cambios de talentos o especialización, `BAG_UPDATE_DELAYED` y `SKILL_LINES_CHANGED`.
- **Documentación en la firma** con anotaciones LuaLS (`---@param`, `---@return`, `---@class`). Sin comentarios en línea.
- **Sin sobreingeniería.** Sin contenedor de dependencias, sin clases ni herencia. Módulos con funciones y tablas de datos. Librerías externas: LibStub, CallbackHandler-1.0, LibDataBroker-1.1 y LibDBIcon-1.0, descargadas por el empaquetador (`.pkgmeta`), nunca copiadas al repo.

## 2. Lenguaje del dominio

| Término | Significado |
|---|---|
| `Profile` | `{ class, spec, role, level, faction, professions = { alchemy = 150, ... } }` |
| `Consumable` | Registro de datos: `id, category, minLevel, classes?, faction?, effects?, restore?, group?, craft?` |
| `Slot` | Unidad de recomendación: `category` + `group` (por ejemplo `potion/health`, `potion/mana`, `elixir/agility`). |
| `Recommendation` | `{ slot, item, score, craft? }`, la mejor opción de un slot. |
| `Verdict` | Resultado del tooltip para un objeto: `recommended`, `outclassed(by)`, `notUseful`, `unusable`. |
| `CraftStatus` | `canCraft(missing)`, `availableForSkill`, o nada (RF9). |

**RF2 se aplica como "uno por slot"** (confirmado por Chris el 2026-11-28), porque la spec dice "gana la mayor por categoría y grupo" y un jugador necesita a la vez poción de vida y de maná.

## 3. Reglas de recomendación (del capítulo de la spec)

1. **Elegibilidad (RF3):** `minLevel <= level`, clase incluida si `classes` existe, facción coincidente si `faction` existe, y los slots de maná solo para clases con maná.
2. **Puntuación de estadística:** `Σ peso[stat] × cantidad`. Un consumible con puntuación 0 para todas las especializaciones de la clase es `notUseful` (RF18, [consumibles-de-clase.md](consumibles-de-clase.md)).
3. **Puntuación de recuperación:** el mayor valor de `restore` del slot.
4. **Empate:** gana el de menor `minLevel`, y si sigue empatado, el `id` menor (orden estable y determinista).
5. **Pesos:** `StatWeights[class][spec]`, y si falta, `StatWeights[class].leveling`, para ordenar. Para decidir qué se muestra se usa la unión de todos los perfiles de la clase (RF18).
6. **Aviso al subir de nivel (RF6):** `Recommender.upgrades(profile, oldLevel, newLevel, ...)` compara recomendaciones de los dos niveles y devuelve solo los slots que mejoraron.
7. **Profesión (RF9):** si el consumible recomendado tiene `craft = { profession, skill, recipe, reagents }`, se calcula `CraftStatus` con las recetas conocidas y el inventario.

## 4. Estructura

```
Elixira.toc
Locales/   enUS.lua  esES.lua  esMX.lua  (el resto, vía localización de CurseForge)
Data/      Consumables.lua (generado)  StatWeights.lua (curado, cita Icy Veins + fecha)
Domain/    Profile.lua  Catalog.lua  Recommender.lua  Crafting.lua
Adapters/  Character.lua  Inventory.lua  Professions.lua  Items.lua
UI/        Tooltip.lua  Panel.lua  Notifier.lua  Settings.lua  Minimap.lua
Core.lua
spec/      pruebas busted y support/ (API simulada, cargador de archivos con ns)
tools/generate-data/   generador TypeScript + Vitest + overrides.json
.github/workflows/     ci.yml  release.yml
.pkgmeta  .luacheckrc  .busted
```

`Domain/Crafting.lua` es el único módulo nuevo frente a la spec: aísla RF9 para que `Recommender` no crezca.

## 5. Entregas (un pull request cada una)

Cada entrega deja `main` en verde (luacheck + busted + Vitest cuando aplique).

### E1. Andamiaje y CI
- `Elixira.toc` con `## Interface` provisional (S5: se fija con `select(4, GetBuildInfo())` en el cliente), `## SavedVariablesPerCharacter: ElixiraDB`, metadatos de CurseForge vacíos hasta reservar el proyecto.
- `.luacheckrc` (Lua 5.1, globales de WoW de solo lectura), `.busted`, `spec/support/loader.lua` que ejecuta cada archivo con `(addonName, ns)` como hace el cliente.
- `ci.yml`: luacheck y busted sobre Lua 5.1, acciones fijadas por SHA, `permissions: contents: read`.
- `CONTEXT.md` corto con el lenguaje del dominio de la sección 2.
- **Prueba:** un spec de humo que carga el `.toc` en orden y comprueba que no se crean globales.

### E2. Dominio: perfil, catálogo y recomendador (RF1 lógico, RF2, RF3, RF6)
- `Profile.fromTalents(class, level, faction, tabs)` elige la especialización por puntos y acepta una forzada a mano.
- `Catalog.eligible(catalog, profile)` filtra (RF3).
- `Recommender.recommend(profile, catalog, weights)`, `Recommender.verdict(itemId, ...)` y `Recommender.upgrades(...)`.
- **Pruebas (escritas antes):** los criterios RF1–RF3 y RF6 literales de la spec; empates; niveles 1 y 60; Guerrero y Pícaro sin slots de maná; Mago sin piedras de afilar; facción contraria excluida; consumible con puntuación 0 da `notUseful`.
- Datos de prueba propios en `spec/fixtures/`, independientes de los reales.

### E3. Datos: pesos y catálogo inicial
- `Data/StatWeights.lua` con pesos por clase/especialización y perfil `leveling`, citando cada guía de Icy Veins para Forever con fecha de consulta. Si una guía de Forever no existe todavía, se usa la de Classic Era y queda marcada como provisional en el archivo.
- `tools/generate-data/`: TypeScript (Node 22) que lee CSV de DB2 de wago.tools (`ItemSparse`, `ItemEffect`, `SpellEffect`, `SkillLineAbility`, `ItemReagents` o equivalentes), aplica `overrides.json` y escribe `Data/Consumables.lua` ordenado y estable. El CSV de entrada se descarga a `tools/generate-data/cache/` (ignorado por git) y se valida su cabecera antes de procesarlo.
- **Pruebas:** Vitest con una muestra pequeña de DB2 que produce el Lua esperado; busted de integridad del catálogo (categoría válida, nivel 1–60, estadísticas conocidas, sin ids repetidos, recetas con reactivos).
- El generador se ejecuta en GitHub Actions (decisión de Chris del 2026-11-28): un workflow `generate-data.yml` lanzado a mano con el número de build abre un pull request con el `Consumables.lua` regenerado. Usa solo el `GITHUB_TOKEN` con permisos `contents: write` y `pull-requests: write` en ese workflow.

### E4. Adaptadores (RF1 real, RF8)
- `Character`: clase, nivel, facción, puntos por árbol y grupo de talentos activo (especialización dual en nivel 40).
- `Inventory`: recuento por id de objeto, recalculado con `BAG_UPDATE_DELAYED`.
- `Professions`: nivel de habilidad (`GetSkillLineInfo`) y recetas conocidas. En Classic las recetas solo se pueden leer con la ventana de profesión abierta, así que se guardan en `ElixiraDB` al abrirla (`TRADE_SKILL_SHOW`/`CRAFT_SHOW`). Sin ese dato, RF9 muestra "Disponible para tu nivel de Alquimia" en lugar de afirmar que la conoces.
- `Items`: nombre e icono por id con `Item:CreateFromItemID` + `ContinueOnItemLoad` (RF8).
- **Pruebas:** API simulada con talentos repartidos, especialización dual, objeto todavía no cargado y profesión sin ventana abierta.

### E5. Profesiones en la recomendación (RF9)
- `Crafting.status(consumable, profile, knownRecipes, inventory)` devuelve `canCraft` con materiales faltantes, `availableForSkill` o nada.
- **Pruebas:** los dos casos literales de RF9, materiales completos, materiales parciales, habilidad insuficiente y profesión distinta.

### E6. Interfaz (RF4, RF5, RF6, RF7, RNF1, RNF3)
- `Tooltip`: añade una línea con color (`AddLine`, nunca reemplaza) usando `TooltipDataProcessor` si existe, o `OnTooltipSetItem` si no. Lee de una caché `id → verdict` que se invalida en los eventos de la sección 1 (RNF1 < 1 ms).
- `Notifier`: mensaje en el chat solo si `upgrades` no está vacío.
- `Panel`: una fila por slot (icono, nombre, nivel, estado de bolsas, estado de fabricación). Plantillas estándar del juego, sin texturas propias. No se abre en combate.
- `Minimap`: LibDataBroker + LibDBIcon. `/elixira` y `/elx` abren el panel.
- `Settings`: `ElixiraDB` con valores por defecto, `version` y migración; tooltip, aviso e icono activables; especialización forzada a mano. Panel en `Settings.RegisterCanvasLayoutCategory` si existe, o en `InterfaceOptions_AddCategory` si no.
- **Pruebas:** la lógica de formato de líneas y la caché con busted. El resto, en la lista manual.

### E7. Localización y publicación
- `Locales/enUS.lua` como fuente, más `esES.lua` y `esMX.lua`. Respaldo a inglés con metatabla `__index`. Todo texto visible pasa por `L[...]` (RNF3).
- **Prueba:** cada locale tiene exactamente las claves de enUS y los mismos marcadores `%s`/`%d`.
- `.pkgmeta` (excluye `spec/`, `tools/`, `docs/`) y `release.yml` con el empaquetador de BigWigsMods al etiquetar `vX.Y.Z`. `CF_API_KEY` solo como secreto del repositorio, usado únicamente en ese workflow, que solo se dispara con etiquetas.
- `docs/checklist-juego.md`: niveles 1, 10, 40 y 60; cambio de especialización; cliente en inglés y español; BugSack sin errores; ElvUI y Auctionator instalados.

## 6. Seguridad

- El addon no tiene red ni guarda datos personales; `ElixiraDB` solo guarda ajustes y recetas conocidas del propio personaje.
- Los datos guardados se validan al cargar (tipos y rangos). Un `ElixiraDB` corrupto vuelve a los valores por defecto en lugar de romper el addon.
- CI con permisos mínimos, acciones fijadas por SHA, sin secretos en pull requests de forks.
- El generador solo descarga por HTTPS desde wago.tools, no ejecuta nada de lo descargado y escribe solo en `Data/`.
- Wowhead solo como referencia manual.

## 7. Riesgos que afectan al orden

| Riesgo | Qué hago |
|---|---|
| wago.tools no publica builds de Forever | El generador acepta un número de build; se arranca con Classic Era y `overrides.json` cubre las diferencias. E2 no depende de esto. |
| La API de Forever difiere de Classic (S1) | Todo acceso a la API está en `Adapters/`; antes de E6 hay que ejecutar en el cliente una lista de `/dump` que dejo en `docs/checklist-juego.md`. |
| Icy Veins sin guías de Forever | Pesos provisionales de Classic Era marcados como tales en `StatWeights.lua`. |

## 8. Qué necesito de ti durante el desarrollo

- Antes de E3: activar en el repositorio "Allow GitHub Actions to create pull requests" (Settings → Actions → General).
- Antes de E6: los resultados de `/dump select(4, GetBuildInfo())` y de las funciones de talentos y profesiones en el cliente de Forever.
- Antes de E7: crear el proyecto en CurseForge y guardar `CF_API_KEY` como secreto del repositorio.
