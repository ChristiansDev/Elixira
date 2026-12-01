# Consumibles de toda la clase

Antes, Elixira filtraba por la especialización activa: un consumible con puntuación 0 para ella no salía en el panel y el tooltip lo marcaba como "no sirve para tu especialización". Un paladín de Reprensión no veía el elixir de defensa, aunque le sirve al mismo personaje como Protección o en otra situación. Desde RF18 se muestran todos los consumibles útiles para la clase y la especialización solo decide el orden. Cada criterio de aceptación (CA) es un caso de `busted`.

## RF18. Consumibles de toda la clase

### Dominio (`Domain/Recommender.lua`)

- CA18.1 `Recommender.recommend` y `Recommender.ranked` incluyen todo consumible usable y a su alcance que puntúe más de 0 para alguna especialización de la clase (o su perfil `leveling`), aunque puntúe 0 para la activa.
- CA18.2 Dentro de cada slot el orden es: más puntuación para la especialización activa (`score`), luego más puntuación para la clase (`classScore`), luego menor `minLevel`, luego menor `id`. El mejor de cada slot sigue siendo el primero de esa lista.
- CA18.3 `Recommender.verdict` solo devuelve `notUseful` si el consumible no sirve a ninguna especialización de la clase. El texto del tooltip pasa a ser "no sirve para tu clase".
- CA18.4 `Recommender.classWeightsFor(statWeights, class)` une los pesos de todos los perfiles de la clase tomando el mayor peso de cada estadística. Una clase sin pesos devuelve una tabla vacía.

### Lo que no cambia

- La especialización se sigue detectando por talentos y se puede forzar con `/elx spec <nombre>`: decide el orden y el mejor de cada slot.
- El aviso al subir de nivel (RF6) usa las mismas recomendaciones, así que también avisa de mejoras en slots que solo sirven a otra especialización.
- Los pesos de `Data/StatWeights.lua` no cambian. Si ninguna especialización de una clase valora una estadística, sus consumibles siguen fuera (por ejemplo, las piedras de peso para el druida, pendiente de verificar en el juego con el oso feral).
