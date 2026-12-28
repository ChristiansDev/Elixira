# Consumibles que faltaban

El 2026-12-28 se comparó el catálogo con todos los objetos de WoW Forever (compilación 1.60.1.71619). Faltaban consumibles por dos motivos: el generador no conocía algunos efectos y solo leía la clase Consumible con las subclases de poción, elixir, frasco, pergamino, comida y venda. Cada criterio de aceptación (CA) es un caso de `vitest` o de `busted`.

## RF21. Efectos y objetos nuevos

### Generador (`tools/generate-data`)

- CA21.1 Lee cuatro efectos nuevos: crítico en puntos porcentuales (`crit`, aura 290), maná máximo (`maxMana`, aura 418), vida cada 5 segundos (`hp5`, aura 161) y daño físico (`weaponDamage`, aura 13 con la escuela física).
- CA21.2 Una cantidad 0 no crea la estadística.
- CA21.3 Un objeto de otra clase o subclase entra solo si `overrides.json` le da categoría. Sus efectos y su buff se leen del DB2; a mano solo van la categoría, el grupo y, si hace falta, el nivel.

### Objetos curados en `overrides.json`

- CA21.4 Los cinco buffs de Tierras Devastadas comparten el grupo `elixir/blastedLands`, porque solo puede haber uno activo. Van con nivel 45.
- CA21.5 Los Jujus compiten con el elixir de su misma estadística. Van con nivel 55.
- CA21.6 Las bebidas alcohólicas tienen su propio grupo, `food/alcohol`, porque se acumulan con Bien alimentado.

El DB2 no trae nivel para los Jujus, los buffs de Tierras Devastadas, Kreeg's Stout Beatdown ni Gordok Green Grog. Los niveles 45 y 55 son una aproximación a la zona donde se consiguen, para no recomendarlos a un personaje de nivel 1.

### Pesos (`Data/StatWeights.lua`)

- CA21.7 `crit` pesa por punto porcentual y puede pasar de 1, hasta 15. En cuerpo a cuerpo y cazador se deriva de la agilidad que da 1 %; en tanques y lanzadores es una estimación.
- CA21.8 `maxMana` es `intellect / 15`. Solo lo tienen los perfiles que valoran el intelecto.
- CA21.9 `hp5` solo pesa al subir de nivel y en los tanques.

### Fuera

- El 2 % extra de los cuatro Flask of Natural: solo funciona en Hyjal y Elixira no tiene en cuenta la zona.
- Dragonbreath Chili: su daño es un efecto con probabilidad, no una estadística.
- Flask of Petrification y Potion of Demon Slaying: no dan estadísticas permanentes.
- Spirit of Zanza, Darkclaw Bisque y Smoked Redgill: están en los datos, pero no hay confirmación de que se consigan en Forever.
