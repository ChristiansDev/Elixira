# Aviso de nueva versión

Elixira avisa en el chat cuando hay una versión más nueva para descargar. Los addons de WoW no pueden hacer peticiones HTTP, así que Elixira no puede preguntar a CurseForge. Usa el patrón habitual de los addons grandes: cada copia comparte su número de versión con otros jugadores por mensajes de addon (invisibles en el chat) y, si alguien tiene una versión mayor, avisa una vez por sesión. Cada criterio de aceptación (CA) es un caso de `busted`.

## RF19. Aviso de nueva versión

### Dominio (`Domain/Version.lua`)

- CA19.1 `Version.parse(texto)` acepta solo `X.Y.Z` o `vX.Y.Z`, con cada parte de 1 a 3 cifras, y devuelve `{ major, minor, patch }`. Cualquier otra cosa devuelve nil: textos largos, negativos, letras, `@project-version@` o una versión de prueba como `v0.2.3-4-gabc1234`.
- CA19.2 `Version.compare(a, b)` devuelve -1, 0 o 1 comparando mayor, menor y parche en ese orden. `Version.format(v)` devuelve `X.Y.Z`.
- CA19.3 `Version.encode(v)` da el mensaje `VER:X.Y.Z`. `Version.decode(mensaje)` solo acepta ese formato, con 32 caracteres como máximo; lo demás devuelve nil.
- CA19.4 `Version.newChecker(actual, guardada)` decide qué hacer con cada versión recibida:
  - Mayor que la actual y verosímil (mayor como mucho una unidad por encima de la actual): pasa a ser la más nueva conocida y se avisa la primera vez en la sesión. Las siguientes, aunque sean aún mayores, no repiten el aviso.
  - Menor que la actual: se marca para responder, así el otro jugador se entera.
  - Igual, inválida o inverosímil: no hace nada.
- CA19.5 `checker.pending()` devuelve la versión más nueva conocida si es mayor que la actual y aún no se avisó en la sesión, para avisar al entrar con lo que se guardó en una sesión anterior. `checker.latest()` devuelve el texto a guardar, o nil si la actual ya está al día.

### Mensajes (`Adapters/Comms.lua`)

- CA19.6 Usa el prefijo `Elixira` con `C_ChatInfo.RegisterAddonMessagePrefix`. Si el cliente no tiene `C_ChatInfo`, la función no hace nada.
- CA19.7 `Comms.channels()` devuelve los canales disponibles: `GUILD` si está en hermandad; `INSTANCE_CHAT` en un grupo de instancia (campo de batalla), si no `RAID` en banda o `PARTY` en grupo.
- CA19.8 El envío se limita a un mensaje por canal cada 60 s, y no envía si `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()` lo prohíbe. Un error del cliente al enviar no rompe el addon.
- CA19.9 Solo se aceptan mensajes recibidos con el prefijo propio, por `GUILD`, `PARTY`, `RAID` o `INSTANCE_CHAT` (nunca susurros), y con valores legibles: si alguno es secreto (`issecretvalue`), se ignora.

### Flujo (`UI/Updates.lua`)

- CA19.10 Diez segundos después de entrar al mundo comparte la versión por todos los canales disponibles. Al cambiar el grupo (`GROUP_ROSTER_UPDATE`) la comparte por el canal del grupo.
- CA19.11 Al recibir una versión más antigua, responde por el mismo canal tras una espera aleatoria de 1 a 5 s, salvo que en ese tiempo alguien haya compartido ya una versión igual o mayor que la propia por ese canal. Así una hermandad entera no responde a la vez.
- CA19.12 El aviso en el chat dice la versión nueva, la instalada y dónde descargarla: la app de CurseForge o `https://www.curseforge.com/projects/1837946`. Se avisa una sola vez por sesión, también al entrar si se guardó una versión nueva en la sesión anterior.
- CA19.13 La versión más nueva conocida se guarda en `ElixiraDB.updates.latest` y se olvida cuando la instalada ya la alcanza.
- CA19.14 Una versión instalada que no es `X.Y.Z` (por ejemplo una compilación de prueba) deja la función apagada: no envía, no escucha y no avisa.

### Ajustes y comandos

- CA19.15 `ElixiraDB.updates = { enabled = true, latest = nil }`. `Settings.sanitize` deja `enabled` en booleano y `latest` solo si es una versión válida.
- CA19.16 En Ajustes, grupo Avisos, la casilla "Avisar en el chat de nuevas versiones" activa o desactiva el aviso. Compartir la propia versión sigue activo, porque no expone nada más que el número.
- CA19.17 `/elx version` imprime la versión instalada y, si se conoce una más nueva, el aviso.

## Seguridad y privacidad

- El mensaje enviado solo lleva `VER:X.Y.Z`. No incluye nombre, reino, clase, nivel ni ningún otro dato del personaje.
- Los mensajes recibidos vienen de cualquier jugador. Se validan con un patrón estricto y una longitud máxima, y nunca se imprime texto recibido: el aviso solo muestra números ya validados y textos propios.
- Un jugador malicioso podría anunciar una versión falsa. Como mucho provoca una línea en el chat por sesión, sin enlaces nuevos (la dirección es fija), y el salto de versión mayor está limitado a una unidad.
- El límite de envíos por canal y la respuesta con espera aleatoria evitan saturar el chat y la cuota de mensajes de addon del cliente.

## Fuera de alcance

- Comprobar la versión contra CurseForge o GitHub: un addon no puede hacer peticiones HTTP.
- Enlaces clicables en el chat: el cliente no los admite para direcciones web.
