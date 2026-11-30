# Pantallas sin desplazar

Pedido el 2026-11-29: "que se vea minimalista y cómodo, que no tengas que bajar la pestaña para ver
más cosas, que todo sea visible en la misma interfaz, si es posible, en cada pantalla". Antes, cada
pantalla era una **bandeja de cartón con tarjetas adentro** (un marco dentro de otro marco), con el
título repetido, y casi todas se pasaban del alto de un celular de 360×800.

Las decisiones:

- **Una sola hoja** por pantalla: un cartón que llena el alto, **sin tarjetas adentro**. Las
  secciones se separan con espacio y una línea fina de tinta. El título va solo en la barra de
  arriba. Se quedan la tinta, las sombras duras, las fuentes y la paleta de [[Interfaz del tablero]].
- **Las listas largas van en páginas que caben**: tantas filas como entren, con "◀ 2 de 5 ▶", y tu
  propia fila fija abajo. Nada de la pantalla se desplaza.
- Los botones de acción van **fijos al pie** de la hoja, siempre a la vista.
- Si de verdad no cabe (un celular muy chico, o el teclado abierto), el cuerpo se desliza **dentro
  de la hoja** y el pie sigue fijo. Nunca se desborda.

## Las piezas (`lib/ui/widgets/`)

- **`HojaDePantalla`** (`hoja_de_pantalla.dart`): reemplaza la cadena `SafeArea → SingleChildScrollView
  → Center → Bandeja` que se repetía en cada pantalla. Recibe `cuerpo` (las secciones, de arriba
  abajo), `pie` (los botones) y, si hay una barra de abajo que se extiende bajo el cuerpo
  (`Scaffold.extendBody`), `sobresaleLaBarra`: la hoja termina arriba de la tira de la barra y deja
  libre lo que sobresale la ficha de Jugar.
- **`ParteFlexible(minimo)`**: marca la sección que se queda con el alto que sobra (una lista por
  páginas, el tablero). Va dentro de **`PilaQueCabe`**, una columna propia que se arma **de una sola
  pasada y sin tamaños intrínsecos** (por eso la parte flexible puede llevar un `LayoutBuilder`):
  - si el cuerpo cabe, la pila mide justo el alto de la hoja, así **no hay nada que desplazar** (el
    `SingleChildScrollView` que la envuelve no tiene recorrido);
  - si no cabe, crece lo necesario y la hoja la desliza por dentro, con el pie fijo.
- **`Seccion(etiqueta, accion, child)`** y **`LineaDeTinta`** (1,5 dp de tinta, 21,5 dp en total con su aire).
- **`ListaPorPaginas<T>`** (`lista_por_paginas.dart`): las filas por página salen del alto que le toca
  (filas de 52 dp, que crecen con el texto grande hasta 1,5 veces). Si todo entra, no hay flechas.
  Pasa de página con las flechas o con un deslizamiento del dedo; el cambio se anima (un desliz corto
  con fundido, solo transformaciones, y nada con "Quitar animaciones"). Si cambia el alto (el
  teclado), conserva la fila de arriba. Las filas pueden no estar cargadas: `elemento(i)` devuelve
  `null` y `necesita(desde, hasta)` pide el rango de la página que se ve. `fijaAbajo` es la fila fija
  (la tuya). `ControladorDePaginas.irAlIndice` lleva a la página de una fila ("ir a mi página").

## Cuánto ocupa (360×800, con 24 dp de zona segura arriba y abajo)

- **Las pestañas del inicio** (barra de arriba de 56 y la de abajo de 84): unos 584 dp de alto.
- **Las pantallas de sala** (lobby, partida, resultado): unos 642 dp, o 572 con un pie.
- A 360×640, 118 dp menos; a 320×568, 176 dp menos (ahí se desliza por dentro de la hoja).

## Cómo se prueba

- `nadaSeDesplaza(tester)` (en `test/ui/pantallas/ayudantes_pantallas.dart`): ninguna lista vertical
  de la pantalla tiene recorrido. Se exige en `tamanosSinDesplazar`: 360×800 y 360×640. A 320×568 solo
  que no haya excepciones.
- `irALaPaginaCon(tester, buscado, clave)`: pasa de página hasta ver una fila.
- Tests: `test/ui/widgets/hoja_de_pantalla_test.dart` y `lista_por_paginas_test.dart`.
