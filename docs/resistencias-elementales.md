# Resistencias elementales

Chris pidió listar los consumibles que protegen de los elementos: fuego, naturaleza, escarcha, sombras, arcano y sagrado. Son situacionales (un jefe de fuego, una zona de sombras), así que no compiten con los elixires de estadísticas en Recomendaciones: tienen su propia sección en el panel. Cada criterio de aceptación (CA) es un caso de `busted` o de `vitest`.

## Qué cuenta como protección elemental

En el DB2 de Forever (compilación 1.60.1.70959, comprobado en wago.tools el 2026-12-07) hay dos tipos:

| Tipo | Aura | Valor | Ejemplos |
|---|---|---|---|
| Resistencia | 22 (`MOD_RESISTANCE`) o 674, con la máscara de escuela en `EffectMiscValue_0` | Puntos de resistencia | Poción de resistencia a la magia (9036, +50 a todas, máscara 126), Don de Arthas (9088, +10 sombras) |
| Absorción | 69 (`SCHOOL_ABSORB`), con la máscara de escuela | Daño que absorbe (valor medio; `Variance` 0,5) | Pociones de protección contra fuego (6049, 1300), escarcha (6050), naturaleza (6052), sombras (6048), sagrado (6051) y sus versiones superiores (13456 a 13461, 2600) |

Escuelas: 2 sagrado, 4 fuego, 8 naturaleza, 16 escarcha, 32 sombras, 64 arcano. La resistencia sagrada no existe en el juego, así que la máscara 126 da resistencia a las cinco escuelas restantes. La máscara 1 (física) sigue siendo armadura.

Los jujus (12455, 12457) son objetos de misión (`ClassID` 12), no consumibles, y quedan fuera.

## RF20. Sección Resistencias

### Generador de datos (`tools/generate-data`)

- CA20.1 Un efecto de resistencia (aura 22 o 674) con escuela de magia suma `<elemento>Resistance` por cada escuela de la máscara, sin sagrado: `fireResistance`, `natureResistance`, `frostResistance`, `shadowResistance`, `arcaneResistance`.
- CA20.2 Un efecto de absorción (aura 69) suma `<elemento>Absorb` por cada escuela de la máscara, sagrado incluido: `fireAbsorb`, ..., `holyAbsorb`.
- CA20.3 El grupo de un consumible que da varias resistencias es `magicResistance`; con una sola, su estadística (por ejemplo `fireAbsorb`). Como cualquier consumible con efectos, guarda su `buff` para el aviso de expiración.

### Dominio (`Domain/Resistances.lua`)

- CA20.4 `Resistances.ELEMENTS` es `fire`, `nature`, `frost`, `shadow`, `arcane`, `holy`, en ese orden.
- CA20.5 `Resistances.of(consumable)` devuelve la protección de cada elemento: `{ element, kind = "resistance"|"absorb", amount }`, en el orden de los elementos y con la resistencia antes que la absorción.
- CA20.6 `Resistances.list(profile, catalog)` lista todos los consumibles de protección de la clase y la facción del personaje, también los que aún pide más nivel o profesión. Cada entrada dice si ya lo puede usar (`usable`, con `Catalog.isUsable`). Chris lo decidió el 2026-12-07 ("la idea es mostrar todos"). Un consumible que protege de varios elementos sale una vez en cada uno.
- CA20.7 Dentro de cada elemento el orden es: resistencia antes que absorción, luego mayor cantidad, luego menor nivel, luego menor id. El primero que el personaje puede usar de cada elemento y tipo lleva `best = true`.
- CA20.8 `Resistances.isOnly(consumable)` es true si todos sus efectos son de resistencia o absorción.

### Tooltip

- CA20.9 `Recommender.verdict` devuelve `{ kind = "resistance" }` para un consumible usable que solo protege de los elementos, en vez de `notUseful`. El tooltip dice "Elixira: protección elemental, mira la sección Resistencias".
- CA20.10 Estos consumibles no entran en Recomendaciones ni en el aviso al subir de nivel: ningún peso de `Data/StatWeights.lua` los valora.

### Panel

- CA20.11 La barra lateral tiene la sección Resistencias entre Recomendaciones y Sets.
- CA20.12 La sección agrupa las filas por elemento, en el orden de CA20.4, con un encabezado plegable que dice cuántas hay; el estado plegado se guarda en `ElixiraDB.collapsed` con la clave del elemento.
- CA20.13 Cada fila es como las de Recomendaciones (icono con la cantidad en bolsas, clic para usar, + para ver la fabricación) y su detalle dice el nivel y la protección: "+50 de resistencia" o "Absorbe 1300 de daño". El mejor usable de cada tipo lleva la marca y el nombre de lo que aún no puede usar se ve atenuado.
- CA20.14 Sin consumibles de protección en los datos, la sección dice que no hay protecciones elementales disponibles.
- CA20.15 Se recalcula con el personaje: al refrescar, al subir de nivel o al cambiar las bolsas, igual que Recomendaciones.

### Lo que no cambia

- Los sets de bebibles (RF17) ya aceptan pociones y elixires de protección, porque no recuperan vida ni maná.
- El aviso de expiración (RF13) también avisa de estos buffs, porque tienen `buff`.
- Hay que relanzar el workflow "Generate consumable data" para que `Data/Consumables.lua` traiga los objetos nuevos.
