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
