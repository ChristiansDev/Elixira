# Modos de juego, uso con un clic, avisos de expiración y pergaminos

Especificación de la primera entrega de la fase 2. Cada criterio de aceptación (CA) es un caso de `busted` o de `vitest`.

## RF10. Modo de juego

El jugador elige en el panel para qué juega ahora: **Todo**, **Subir de nivel**, **JcJ** o **Mazmorras y bandas**. El modo filtra qué slots muestran el panel y `/elx list`. El tooltip y el aviso de subida de nivel no cambian.

Cada modo es una lista de categorías o slots (`Domain/Modes.lua`):

| Modo | Clave | Incluye |
|---|---|---|
| Todo | `all` | todo |
| Subir de nivel | `leveling` | `food`, `bandage`, `potion`, `elixir`, `scroll`, `weaponBuff` |
| JcJ | `pvp` | `potion`, `bandage`, `elixir`, `flask`, `scroll`, `weaponBuff`, `food/wellFed` |
| Mazmorras y bandas | `instances` | `potion`, `elixir`, `flask`, `scroll`, `weaponBuff`, `food` |

Los frascos quedan fuera de Subir de nivel por precio y nivel; en JcJ solo cuenta la comida con Bien alimentado, porque comer para recuperar vida no es práctico entre combates.

- CA10.1 `Modes.includes(mode, consumable)` acepta un consumible si su categoría o su slot está en la lista del modo; `all` acepta todo.
- CA10.2 Un modo desconocido se trata como `all`.
- CA10.3 El modo se guarda por personaje en `ElixiraDB.mode` (por defecto `all`); un valor no válido vuelve a `all`.
- CA10.4 El panel tiene un botón por modo; al pulsarlo filtra las filas y guarda el modo.
- CA10.5 `/elx list` solo lista las recomendaciones del modo guardado.

## RF11. Nombre y nivel del personaje

- CA11.1 La cabecera del panel dice `<nombre> <apellido> · Nivel <n>` (ver [interfaz-moderna.md](interfaz-moderna.md)), leído en `Adapters/Character.lua`. El nombre con apellido sale de `UnitPVPName` si `C_PlayerInfo.ShouldDisplaySurname()` es verdadero; si no, de `UnitName`.
- CA11.2 Se repinta con los eventos que ya refrescan el panel. Al subir de nivel el cliente todavía informa el nivel anterior en `PLAYER_LEVEL_UP`, así que se repinta otra vez un segundo después.

## RF12. Usar con un clic y desplegar con `+`

- CA12.1 Cada celda es un botón seguro (`SecureActionButtonTemplate`). Un clic izquierdo sin modificadores usa el objeto si está en las bolsas (`type1 = "item"`, `item = "item:<id>"`); si no hay ninguno, el clic no hace nada.
- CA12.2 Un botón `+` a la izquierda del icono despliega el detalle de fabricación; con el detalle abierto muestra `-` y lo pliega.
- CA12.3 Shift+clic sigue enlazando el objeto en el chat o la subasta.
- CA12.4 Los atributos seguros no se pueden cambiar en combate. El panel no se abre en combate (ya era así), se cierra al entrar en combate (`PLAYER_REGEN_DISABLED`, que llega antes del bloqueo) y no se repinta mientras dure.

Consecuencia: en combate no se usan consumibles desde el panel. Las pociones de combate se siguen usando desde las barras de acción.

## RF13. Aviso de expiración

- CA13.1 El generador guarda en cada consumible con estadísticas el hechizo del buff que las da (`buff`): el del elixir, el del frasco, el del pergamino o el de Bien alimentado de una comida de cocina.
- CA13.2 Cada segundo se leen los buffs del jugador (`C_UnitAuras.GetBuffDataByIndex`) y los encantamientos temporales de arma (`GetWeaponEnchantInfo`). Solo cuentan los buffs cuyo hechizo es el `buff` de un consumible del catálogo.
- CA13.3 `Expiry.due` avisa una sola vez cuando a un efecto le quedan entre 0 y `umbral` segundos. Vuelve a poder avisar si el efecto desaparece o se renueva por encima del umbral.
- CA13.4 El aviso sale en el chat y en el centro de la pantalla como un aviso de banda (`RaidWarningFrame`), con el icono del buff o del arma delante y el sonido de aviso de banda: `<icono> Elixira: <buff> expira en <n> s`. Si el cliente no tiene ese marco, usa `UIErrorsFrame`.
- CA13.5 Ajustes: `ElixiraDB.expiry = { enabled = true, seconds = 20 }`; los segundos van de 5 a 60 y un valor no válido vuelve a 20. Se activa o desactiva con la casilla de las opciones (`/elx config`) y el umbral se cambia con `/elx warn <segundos>`; `/elx warn off` lo desactiva.
- CA13.7 Las opciones (`/elx config`) tienen un deslizador de 5 a 60 s, de a 1 s, bajo la casilla del aviso. Su etiqueta muestra el umbral actual y cada cambio se guarda en `ElixiraDB.expiry.seconds` sin escribir comandos.
- CA13.6 Un valor secreto del cliente (`issecretvalue`) se ignora sin error. Antes de pedir un buff se pregunta a `C_Secrets.ShouldAurasBeSecret` y `C_Secrets.ShouldUnitAuraIndexBeSecret`: pedir un aura secreta lanza un error en Forever, así que esas no se leen.

Hasta que el flujo de datos vuelva a generar `Data/Consumables.lua`, solo avisa de los encantamientos de arma.

## RF14. Pergaminos

- CA14.1 El generador acepta la subclase 4 de consumibles (Pergamino) como categoría `scroll`. Su grupo es la estadística principal (`scroll/agility`, `scroll/armor` para Protección…), así que se recomienda uno por estadística.
- CA14.2 `Catalog.CATEGORIES`, la validación de datos y las pestañas del panel aceptan `scroll`.
- CA14.3 Los pergaminos entran en los modos Subir de nivel, JcJ y Mazmorras y bandas.

## RF15. Piedras de arma para tanques

El daño de un tanque también genera amenaza, así que los tanques que pegan con arma valoran las piedras de afilar y de peso de Herrería.

- CA15.1 Guerrero Protección y Paladín Protección tienen peso `weaponDamage` mayor que 0, así que reciben su piedra recomendada. El druida feral no, porque en forma de oso no usa el arma.

Fuera de alcance: detectar si el jugador ya tiene el buff de clase equivalente (Intelecto Arcano, Palabra de poder: entereza) para bajar el peso del pergamino.
