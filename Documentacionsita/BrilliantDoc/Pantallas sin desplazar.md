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
  `null` y `necesita(desde, hasta)` pide el rango de la página que se ve (se pide en cada armado:
  `TablaPorTrozos` no vuelve a pedir lo que ya tiene, lo que está en camino ni lo que falló). Si no se
  pudo traer, con `alReintentar` la primera fila que falta dice **"No se pudo cargar"** con "Intentar de
  nuevo" (clave `'$clave-reintentar'`); antes la página quedaba en "…" para siempre. `fijaAbajo` es la
  fila fija (la tuya). `ControladorDePaginas.irAlIndice` lleva a la página de una fila ("ir a mi
  página"). Deslizar más allá de la primera o la última página no hace nada (antes parpadeaba).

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

## Pantalla por pantalla

### Jugar y Sala (2026-11-30)

- **`Scaffold.extendBody`** en el inicio en línea: la barra de abajo está *sobre* el cuerpo, y la hoja
  (`HojaDePantalla(sobresaleLaBarra: BarraDelInicio.sobresale)`) termina 2 dp arriba de la tira. Se
  recuperan los 22 dp que sobresale la ficha de Jugar (ahí no hay nada que tocar). Las pestañas que
  todavía no arman su hoja (`PestanaDelInicio.conHojaPropia`) siguen en una bandeja que se desplaza.
- **Jugar**, de arriba abajo: **tu rango** en una fila (el emblema de 56, la liga, la barra de LP o las
  marcas de clasificación, y la temporada con "termina en 12 días" si tiene fecha) · línea · **Buscar
  partida** · **tu última partida** en una fila, con la racha (solo si ya jugaste) · línea · **el podio**,
  que es la parte flexible: muestra tres filas si caben, y si no, las que quepan (como mínimo una).
  "Ver todos" cambia a la pestaña Clasificación. Si el servidor no contesta, el enlace "Jugar sin
  conexión" queda fijo al pie.
- **El buscador mide lo mismo buscando que sin buscar**: una fila de 58 dp (el botón, o una píldora
  amarilla con el reloj de arena, "Buscando partida · 0:42 · 3 buscando" y "Cancelar") y una línea
  debajo (la pista, el motivo de por qué saliste de la cola, "Alguien no aceptó…" o el error). Al
  empezar a buscar **nada de la hoja se mueve** (se prueba). La pista va en una sola línea; los
  avisos y errores se parten en las que hagan falta.
- **Sala**: una línea ("Crea una sala o entra con un código. No cuenta para tu rango."), crear sala y
  las seis casillas del código con "Unirme". Sin título adentro: el de arriba ya dice "Sala".
- Las secciones que cargan o fallan ya no llevan marco (la hoja es el marco): un reloj de arena y el
  aviso, o el aviso y "Intentar de nuevo" en un renglón compacto que cabe en lo poco que le toca al podio.

Cuánto ocupa Jugar en 360×800: unos 390 dp de 414 disponibles (con racha y el podio de una fila);
en 360×640 también cabe, con el podio en una fila.

### Clasificación (2026-11-30)

Cabecera de 48 dp (temporada, buscar, actualizar) · línea · la **lista por páginas**, que se queda
con el alto que sobra y lleva tu fila **fija abajo**. A 360×800 caben unas 6 filas por página; a
360×640, 4. Mientras se escribe en el buscador, el campo reemplaza la cabecera. Detalle en
[[Clasificación y ELO#En la app (solo en línea)]].

### Ligas (2026-11-30)

Cabecera de 48 dp (la temporada y los clasificados, y el ícono de ayuda) · línea · **la escalera de 8
filas**, que reparte el alto que sobra (40–56 dp por fila; a 360×640, unos 43). Una liga se abre en una
**hoja de abajo** (de hasta el 80 % del alto) en vez de crecer dentro de la pantalla: así la pantalla
nunca se desplaza, y una liga con miles de jugadores va por páginas. Se eligió una hoja y no una vista
dentro de la pestaña porque la flecha de atrás de la pestaña (vuelve a Jugar) y la de una vista interna
se pisarían.

### Amigos (2026-11-30)

Una fila (el campo y el botón de mandar) · un renglón de 24 dp para el mensaje · línea · **una lista por
páginas** (solicitudes, amigos, enviadas; 52 dp por fila). Con el teclado abierto la lista se achica y el
campo sigue a la vista. Con esta pestaña, **todas las del inicio arman su propia hoja**: se quitó la
bandeja con desplazamiento que usaban antes.

### Lo que salió de verlo en el emulador (360×800)

- Las filas de una lista **reparten el alto que sobra** (hasta un 30 % más altas) para no dejar un hueco
  entre las flechas y tu fila fija.
- El podio de Jugar muestra hasta **cinco** (si caben) y se llama "Los mejores".
- Los nombres de las ligas se achican en vez de cortarse con "…".

### Perfil (2026-11-30)

Cabecera horizontal (el emblema de 72 y al lado el nombre, el rango, la barra de LP y el puesto) ·
cifras · una línea con la temporada y la mejor liga · línea · las fichas Partidas/Temporadas · **la lista
por páginas**. Con 20 partidas, antes sumaba unos 800 dp de más y se desplazaba; ahora son unas 6 filas por
página en 360×800. El **detalle de una partida** es una hoja de abajo con los jugadores por páginas.

### Lobby, preparación y partida (2026-11-30)

Las pantallas de la sala (lobby, preparación, espera y partida) arman cada una su hoja, con los avisos de
la sala (`AvisosDeSala`: sin conexión, el error) como primera sección: si aparecen, la parte flexible se
achica en vez de desbordar. El **resultado** también (ver abajo).

- **Lobby**: el código en fichas con copiar (o el nombre de la sala en la WiFi) · "Jugadores (2/6)" con
  **"Invitar amigos"** a la derecha · la meta · los jugadores **en dos columnas** · línea · "Mapa" y **los
  cuatro mapas en una sola fila** (compactos; el invitado ve el elegido y "Lo elige el anfitrión") · el
  aviso "Hacen falta al menos 2 jugadores". **Abajo, fijos**: Empezar y Cerrar la sala (o la espera y
  Salir de la sala). Antes el anfitrión sumaba unos 970 dp.
- **Partida**: la ronda y el reloj · los tableros chicos de los demás · una indicación de **dos líneas fijas**
  (así el tablero no se mueve con cada mensaje; el texto largo "Toca un dado: es el ancla, el número que
  se busca…" quedó en "Toca un dado: es el ancla.") · **mi tablero, que se queda con el alto que sobra** ·
  los dados, y "Pasar turno" al lado (debajo si no entra). **"Rendirme" pasó a la barra de arriba.**
- **`TableroWidget(cabeEnElAlto: true)`** achica las fichas para caber también en el alto (solo la partida y
  la preparación lo piden: el juego sin conexión y las tarjetas siguen igual).
- A **360×800 todo cabe sin desplazar**; a 360×640 (con las dos barras del sistema) el lobby y la partida
  llevan un poco más de lo que entra y se deslizan por dentro de la hoja, con los botones, los dados y mi
  tablero siempre a la vista.
- **Las pruebas de "cabe" usan las letras de la app** (`cargarLasFuentes`), no las de prueba (Ahem), que son
  cuadradas y mucho más anchas: con ellas un texto de dos líneas sale en cuatro.

### Resultado (2026-11-30)

El cartel en una fila (la `Insignia` de 48, que sigue siendo la primera: el iris se cierra sobre ella, y el
título y el motivo al lado) · la **escena de LP** (o una línea si la sala es amistosa) · línea · el **ranking
por páginas** (filas de 56 dp con el puesto, el tablero chico de 44, el nombre, la raya de la meta y los
puntos). **Fijos abajo**: Jugar otra vez (contra bots) y Salir. Con 6 jugadores y la escena, antes sumaba unos
1160 dp; ahora cabe en 360×800 sin desplazar nada.
