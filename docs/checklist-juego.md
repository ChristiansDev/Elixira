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


## Qué probar con los vendedores de recetas

- Con Alquimia, sin conocer Elixir de agilidad menor: hablar con un vendedor de recetas de Alquimia que la venda y abrir su ventana.
- Abrir `/elx`, hacer clic en la fila del elixir: bajo "Se aprende con …" aparece "Lo vende <PNJ> en <zona> (x, y)" y las coordenadas coinciden con el mapa.
- Hablar con un vendedor que no vende recetas (por ejemplo un posadero) no cambia nada.
- Tras aprender la receta y abrir la ventana de Alquimia, la línea del vendedor desaparece.
- Con otro personaje de la misma cuenta y facción, el vendedor ya aparece sin haberlo visitado; con uno de la facción contraria, solo aparecen los neutrales.
- `/reload` conserva los vendedores aprendidos.
- `/elx vendors` abre una ventana con el texto ya seleccionado; Ctrl+C lo copia y escribir encima no lo cambia. Esc la cierra.
- Sin vendedores aprendidos, `/elx vendors` lo dice en el chat.
