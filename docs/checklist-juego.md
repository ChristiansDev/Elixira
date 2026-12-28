# Comprobaciones en el cliente de WoW Forever

Antes de publicar, y siempre que cambie un parche, ejecutar en el chat del juego y anotar el resultado.

## API que usan los adaptadores (suposición S1)

| Comando | Qué confirma |
|---|---|
| `/dump select(4, GetBuildInfo())` | Número de `## Interface` del `.toc` (S5) |
| `/dump GetBuildInfo()` | Compilación para el workflow de datos de wago.tools |
| `/dump UnitClass("player"), UnitFactionGroup("player"), UnitLevel("player")` | Clase, facción y nivel |
| `/dump GetActiveTalentGroup and GetActiveTalentGroup()` | Especialización dual |
| `/dump GetNumTalentTabs(), GetTalentTabInfo(1)` | Firma de los árboles de talentos (puntos en la 3.ª o la 5.ª posición) |
| `/dump GetNumSkillLines(), GetSkillLineInfo(1)` | Lectura de profesiones |
| `/dump GetSpellInfo(2259), GetSpellInfo(7411)` | Nombres traducidos de Alquimia y Encantamiento |
| `/dump C_Container and C_Container.GetContainerItemInfo(0, 1)` | Lectura de bolsas |
| `/dump Item and Item.CreateFromItemID` | Carga diferida de objetos (RF8) |
| `/dump TooltipDataProcessor ~= nil` | Gancho del tooltip moderno |

Con la ventana de Alquimia abierta: `/dump GetTradeSkillLine(), GetNumTradeSkills(), GetTradeSkillItemLink(2)`.
Con la ventana de Encantamiento abierta: `/dump GetCraftDisplaySkillLine(), GetNumCrafts(), GetCraftItemLink(2)`.

## Partidas de prueba

- Niveles 1, 10, 40 y 60.
- Cambio de especialización (dual desde nivel 40).
- Cliente en inglés y en español.
- Sin errores con BugSack y BugGrabber activos.
- Con ElvUI y Auctionator instalados.

## Qué probar desde E6 (tooltip, aviso y comando)

- `/elx` lista una recomendación por slot con nombres traducidos.
- Al pasar el ratón sobre una poción de las bolsas, la última línea del tooltip es la de Elixira y el resto no cambia.
- Un objeto superado dice "superado por" con el nombre del mejor; al principio puede salir "objeto #id" hasta que el cliente lo carga.
- Con Alquimia: abrir la ventana de Alquimia y volver a mirar un elixir recomendado; debe decir "Lo puedes fabricar" y los materiales que faltan.
- Al subir de nivel aparece el aviso solo si hay mejoras.

## Qué probar desde E6 parte 2 (panel, minimapa y ajustes)

- `/elx` abre y cierra el panel; Esc también lo cierra. En combate dice que no se puede abrir.
- El panel muestra una fila por slot con icono, nombre, nivel, cantidad en bolsas y estado de fabricación, y se actualiza al cambiar las bolsas.
- El icono del minimapa abre el panel y se puede arrastrar; su posición se mantiene al recargar (`/reload`).
- `/elx config` abre los ajustes; las tres casillas (tooltip, aviso, icono) se guardan al recargar.
- `/elx spec frost` (con un mago) cambia las recomendaciones; `/elx spec arms` se rechaza; `/elx spec auto` vuelve a la detección.
- Para probar sin empaquetar, las librerías van en `Libs/` (no están en el repo); sin ellas el addon funciona igual pero sin icono del minimapa.

## Qué probar desde la fase 2 (modos, clic, avisos y pergaminos)

- El título del panel dice `Elixira · <nombre> (nivel <n>)` y cambia al subir de nivel.
- Los botones de modo filtran el panel; Mazmorras y bandas oculta las vendas y Subir de nivel oculta los frascos. El modo se mantiene tras `/reload` y `/elx list` lo respeta.
- Clic en un objeto que tienes en las bolsas lo usa (comida, elixir, venda). Sin unidades en las bolsas no hace nada.
- El botón `+` despliega materiales y receta; con `-` se pliega. Mayús+clic sigue enlazando el objeto.
- Al entrar en combate el panel se cierra sin errores de "acción bloqueada" (con BugSack activo).
- Aplicar una piedra de afilar y esperar: a los 15 s del final sale el aviso en el chat y en pantalla, una sola vez. `/elx warn 30` adelanta el aviso; `/elx warn off` lo quita.
- Tras regenerar los datos: los elixires, frascos, pergaminos y Bien alimentado también avisan, y la pestaña Pergaminos muestra pergaminos.

## Qué probar de la interfaz moderna

- El panel se ve plano y oscuro, con cabecera (icono, Elixira, `<nombre> · Nivel <n>`, Refrescar y X) y barra lateral con Recomendaciones y Ajustes. Se arrastra desde la cabecera y se cierra con Esc.
- Recomendaciones: el selector de modos y las chips (categorías y filtros) se marcan al pulsarlas; las chips caben en dos líneas en inglés y en español.
- La lista se desplaza con la rueda y la barra; cada categoría tiene su encabezado con el número de objetos. El icono se ve en gris si no tienes unidades y con la cantidad si las tienes.
- Clic usa el objeto, Mayús+clic lo enlaza y `+` despliega el detalle debajo de la fila, sin solaparse con la siguiente.
- Ajustes muestra las casillas y el deslizador con sus valores actuales; un cambio ahí se ve igual en Esc › Opciones › AddOns › Elixira.
- Al entrar en combate el panel se cierra sin errores de "acción bloqueada".

## Qué probar del aviso de nueva versión

- Con una versión publicada (no una de prueba), `/elx version` muestra `Elixira X.Y.Z.`. Con una versión de prueba dice que el aviso está apagado.
- Dos personajes en el mismo grupo o hermandad, uno con una versión más antigua: a los 10 s de entrar, el de la versión antigua ve una sola línea en el chat con la versión nueva y la dirección de CurseForge. Al hacer `/reload` vuelve a verla una vez.
- Con la casilla "Avisar en el chat de nuevas versiones" desmarcada en Ajustes no sale el aviso.
- Ningún error de Lua (con BugSack activo) al entrar en un campo de batalla, una banda o un grupo.

## Qué probar de Resistencias

- Tras regenerar los datos, la barra lateral tiene Resistencias entre Recomendaciones y Sets.
- Fuego muestra la poción de protección contra el fuego con "Absorbe 1300 de daño" y la superior con 2600, aunque el personaje no tenga nivel: las que aún no puede usar salen con el nombre atenuado y sin marca. A nivel 48 la superior lleva la marca.
- La poción de resistencia a la magia sale en Fuego, Naturaleza, Escarcha, Sombras y Arcano con "+50 de resistencia", y el panel de personaje sube 50 en cada escuela al tomarla.
- Clic en una fila usa la poción; `+` despliega la receta; los encabezados se pliegan y siguen plegados tras `/reload`.
- El tooltip de una poción de protección dice "Elixira: protección elemental, mira la sección Resistencias" y no "no sirve para tu clase".

## Qué probar de los consumibles que faltaban

- Un sanador de nivel 50 o más ve Flask of Distilled Wisdom con la marca en Frascos.
- Un guerrero de nivel 55 o más ve Elixir of the Grizzly por encima de Elixir of Greater Strength, y Prowler Steak con la marca en Comida.
- R.O.I.D.S. y los Jujus salen en Elixires y un clic los usa desde las bolsas. No salen a niveles bajos.
- Los buffs de Tierras Devastadas y los Jujus avisan cuando están por expirar.
- Tomar un Juju Power con Elixir of the Grizzly activo y comprobar si se acumulan.
