# Elixira

Addon de World of Warcraft (WoW Forever) que recomienda los consumibles adecuados según tu nivel, clase y profesión, para maximizar tus estadísticas durante toda la progresión del personaje.

- Recomendaciones por nivel, clase y profesión del jugador.
- Prioridades de estadísticas basadas en Icy Veins.
- Localizado para todas las regiones donde se juega WoW.
- Se distribuirá en CurseForge.

## Especificación

La especificación funcional del addon está en: https://claude.ai/artifact/TzcM7S6dQxKYLvTZJ88a57

## Desarrollo

Requiere Lua 5.1, [busted](https://lunarmodules.github.io/busted/) y [luacheck](https://github.com/lunarmodules/luacheck). En Ubuntu: `sudo apt-get install lua5.1 lua-busted lua-check`.

```sh
busted
luacheck .
```

Plan del MVP: [docs/plan-mvp.md](docs/plan-mvp.md). Lenguaje del dominio y convenciones: [CONTEXT.md](CONTEXT.md).

## Estado

En desarrollo, previo al MVP.

## Licencia

[MIT](LICENSE)
