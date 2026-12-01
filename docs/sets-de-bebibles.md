# Sets de bebibles

El jugador agrupa elixires, frascos y pociones de buff en sets con nombre (Banda, Mazmorra, JcJ…) para tomarlos antes de empezar. Elixira crea una macro de WoW por set; el jugador la pone en la barra de acción y le asigna una tecla. La macro es una cola: cada pulsación de la misma tecla se toma el siguiente bebible del set. Cada criterio de aceptación (CA) es un caso de `busted`.

## Restricciones del juego

| Restricción | Consecuencia en el diseño |
|---|---|
| Un addon no puede usar objetos solo con el tiempo: cada uso necesita una pulsación del jugador. | La macro es `/castsequence reset=combat item:<id>, …`: cada pulsación usa el siguiente objeto. Si está en reutilización, el juego no avanza la cola y la siguiente pulsación lo vuelve a intentar. Al salir de combate la cola vuelve al principio. |
| Las pociones comparten tiempo de reutilización. | Se pueden encolar varias, pero van siempre al final del set, para que una poción en reutilización no frene a los elixires y frascos. |
| Las pociones de vida y de maná fallan con la barra llena y no tienen sentido antes de empezar. | No entran en los sets. |
| No se pueden crear ni editar macros en combate. | Elixira solo crea o actualiza macros fuera de combate; la macro funciona en combate. |
| Una macro tiene hasta 255 caracteres y un nombre de hasta 16. | Máximo 10 objetos por set y nombre de set de hasta 12 bytes (`ELX ` + nombre). |
| WoW guarda un número limitado de macros de personaje (`MAX_CHARACTER_MACROS`, 18 si el cliente no lo define). | Las macros son de personaje; si no hay hueco, se avisa y no se crea. |

API usada (verificada en el volcado de la API de Forever): `CreateMacro`, `EditMacro`, `GetMacroIndexByName`, `GetNumMacros`, `PickupMacro`, `DeleteMacro`, `InCombatLockdown`.

## RF17. Sets de bebibles

### Dominio (`Domain/Sets.lua`)

- CA17.1 `Sets.isDrinkable(consumable)` acepta elixires (`elixir`), frascos (`flask`) y pociones (`potion`) de buff; el resto no. Las pociones que recuperan vida o maná (con `restore`) no entran: los sets son para tomar antes de empezar a subir de nivel, una banda, una mazmorra o un campo de batalla.
- CA17.2 `Sets.add(set, consumable, byId)` añade el id y devuelve `true`. Las pociones van al final y el resto antes de la primera poción (`byId` es el catálogo por id). Devuelve `false` y un motivo sin cambiar el set si el objeto no es bebible (`notDrinkable`), ya está en el set (`duplicate`) o el set tiene 10 objetos (`full`).
- CA17.3 `Sets.remove(set, itemId)` quita el id del set y conserva el orden del resto.
- CA17.4 `Sets.macroName(set)` devuelve `ELX <nombre>`.
- CA17.5 `Sets.macroBody(set)` devuelve `#showtooltip` y `/castsequence reset=combat item:<id>, …` en el orden del set, con 255 caracteres o menos. Un set vacío solo lleva `#showtooltip`.
- CA17.6 `Sets.validName(name)` acepta textos de 1 a 12 caracteres sin saltos de línea, recortando los espacios de los extremos; devuelve `nil` si no es válido.

### Ajustes (`UI/Settings.lua`)

- CA17.7 Los sets se guardan por personaje en `ElixiraDB.sets`, una lista de `{ name = <texto>, items = { <id>, … } }` (por defecto vacía). Al cargar se descartan los sets con nombre no válido, los nombres repetidos, los ids no enteros o repetidos y lo que pase de 10 objetos; como máximo se guardan 10 sets.

### Macros (`Adapters/Macros.lua`)

- CA17.8 `Macros.sync(set)` crea la macro de personaje del set si no existe (icono de interrogación, que con `#showtooltip` muestra el primer objeto) o reescribe su cuerpo si ya existe. Devuelve `"ok"`, `"combat"` si `InCombatLockdown()` es verdadero (no toca nada) o `"full"` si no queda hueco para una macro de personaje.
- CA17.9 `Macros.pickup(set)` sincroniza la macro y, si sale bien, la pone en el cursor con `PickupMacro` para soltarla en la barra.
- CA17.10 `Macros.remove(set)` borra la macro del set si existe y no hay combate.

### Panel

- CA17.11 La barra lateral tiene una sección **Sets** entre Recomendaciones y Ajustes.
- CA17.12 Arriba hay un botón por set y uno **Nuevo set**, que pide el nombre en una ventana con campo de texto. Un nombre no válido o repetido no crea el set.
- CA17.13 El set elegido muestra sus objetos con icono, nombre y cantidad en las bolsas, y un botón para quitar cada uno.
- CA17.14 Debajo se listan los bebibles del catálogo que hay en las bolsas y no están en el set, cada uno con un botón para añadirlo. Si `Sets.add` lo rechaza, se muestra el motivo.
- CA17.15 **Poner en la barra** llama a `Macros.pickup`; **Borrar set** quita el set y su macro. Los mensajes de `combat` y `full` salen en el chat.
- CA17.16 La ayuda de la sección explica la cola y avisa que pulsar de más tras acabar la cola vuelve a empezar y gasta otro frasco.
- CA17.17 Cada cambio de un set que ya tiene macro la reescribe al momento, así la barra de acción queda al día.

## Fuera de alcance

- Usar el set desde el propio panel (el panel se cierra en combate, ver CA12.4).
- Usar todo el set en una sola pulsación (varias líneas `/use`).
- Detectar elixires que se pisan entre sí.
