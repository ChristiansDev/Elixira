# Interfaz moderna del panel

Rediseño del panel para que se vea más actual y admita nuevas secciones sin rehacerlo. Mockup aprobado por Chris el 2026-12-01. Cada criterio de aceptación (CA) es un caso de `busted`.

## RF14. Estructura con secciones

El panel es un marco plano oscuro con tres zonas: cabecera, barra lateral de secciones y contenido.

- CA14.1 La cabecera muestra el icono, `Elixira`, una etiqueta con `<nombre> · Nivel <n>` (reemplaza el título de CA11.1), un botón de refrescar y uno de cerrar.
- CA14.2 La barra lateral tiene un botón por sección registrada en `Panel.SECTIONS`, en orden. Hoy hay dos: **Recomendaciones** y **Ajustes**. Al pulsar uno se muestra su contenido y se oculta el resto; el panel recuerda la última sección mientras dure la sesión.
- CA14.3 Una sección nueva se añade con una entrada en `Panel.SECTIONS` (`key`, texto y función que construye su contenido la primera vez que se muestra).
- CA14.4 Se usan marcos nativos y texturas de color plano; no se añaden librerías.

## RF15. Recomendaciones agrupadas

- CA15.1 Las categorías y los filtros (solo lo mejor, sé fabricarlo, en bolsas) son chips que se activan con un clic, arriba a la izquierda; el buscador queda arriba a la derecha. No hay selector de modo (RF10 retirado).
- CA15.2 La lista ya no se pagina: se desplaza con la rueda dentro del panel.
- CA15.3 Las filas se agrupan por categoría, en el orden de las chips, con un encabezado que dice la categoría y cuántos objetos tiene.
- CA15.4 Cada objeto ocupa una fila completa: icono con la cantidad en bolsas, nombre con la marca del mejor, nivel y estado de fabricación, y a la derecha el botón que despliega el detalle.
- CA15.5 El pie muestra cómo usar las filas y el total de recomendaciones visibles.
- CA15.6 Cada encabezado de categoría es un botón: un clic pliega o despliega sus filas. El encabezado muestra `-` si está desplegada y `+` si está plegada, y sigue contando sus objetos. Las categorías plegadas se guardan por personaje en `ElixiraDB.collapsed` (`categoría = true`); al cargar solo se aceptan claves cortas y alfabéticas con valor `true`.
- CA12.1 a CA12.4 siguen igual: clic usa el objeto, Mayús+clic lo enlaza, el detalle se despliega con el botón y no se repinta en combate.

## RF16. Ajustes dentro del panel

- CA16.1 La sección **Ajustes** muestra los mismos controles que Esc › Opciones › AddOns › Elixira, agrupados en Recomendaciones, Avisos e Interfaz. Ambos se construyen con `Options.build`.
