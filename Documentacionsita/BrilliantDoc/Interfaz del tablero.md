# Interfaz del tablero

Cómo se ve la app: los colores, el tablero, las casillas, los dados y la elección de
mapa. Lo dibujan `CeldaWidget`, `TableroWidget` y `DadoWidget` (`lib/ui/widgets/`), con
el tema de `lib/ui/tema.dart`, y lo usan las tres pantallas.

Ver también: [[Turnos y jugadas]] · [[Preparación de la partida]] · [[Tablero y regiones]]

> [!note] Diseño actual: piezas de mesa (2026-11-12)
> Como un juego de mesa físico: la **mesa de fieltro verde** de fondo, encima **bandejas de
> cartón con borde de tinta**, y fichas de **colores planos** con una **sombra dura** (sin
> difuminar), como piezas que se pueden tocar. Lo memorable es esa sensación de pieza: los
> botones principales y el dado ancla **se hunden** al tocarlos. Lo demás es sobrio: sin
> degradados, sin sombras borrosas, sin rótulos en mayúsculas. Se eligió entre tres
> direcciones (hoja cuadriculada, gemas y piezas de mesa) con la skill `frontend-design`.
> **Al jugador nunca se le muestran coordenadas.** Las letras y números del manual (C1,
> F2…) siguen existiendo en el código (`Posicion.notacion`, las keys de los tests), pero no
> se ven en pantalla.

## El tema

Todo sale de `lib/ui/tema.dart` (`temaBrilliant()`), y las piezas de
`lib/ui/widgets/piezas.dart`.

| Token | Color | Para qué |
|---|---|---|
| `Paleta.mesa` | fieltro `#2F5D50` | el fondo de todas las pantallas y la barra de arriba |
| `Paleta.carton` | cartón `#F6EEDC` | las bandejas, la hoja de reglas, los diálogos |
| `Paleta.cartonClaro` | `#FFFCF4` | las piezas sobre una bandeja: tarjetas de mapa, marcador, fichas de número |
| `Paleta.tinta` | tinta `#1F1A17` | el texto, los bordes y las sombras duras; también el acento |
| `Paleta.ficha` | amarillo `#F2B705` | los botones principales, el dado ancla, lo elegido y el que va primero |
| `Paleta.baseTablero` | cartón oscuro `#E2D2B2` | divisores, lo apagado |

- **Letra:** Archivo para todo y Archivo Black para títulos, números del tablero y la
  barra de arriba, incluidas en la app (`assets/fuentes/`, licencia OFL), con una escala
  de 13, 15, 17, 19, 22, 26 y 34 puntos.
- **Bandeja** (`Bandeja`): el contenido de cada pantalla va en una bandeja de cartón con
  borde de tinta de 2,5 px y una sombra dura de 6 px, centrada y de 480 px como máximo.
  Es un `Material`, para que los toques de las listas se vean.
- **Botones:** el principal es una ficha amarilla con borde de tinta; envuelto en
  `PiezaPresionable`, lleva sombra dura y **se hunde** al tocarlo (sin animación si el
  sistema pide reducirlas; sin sombra si está deshabilitado). Los secundarios son de
  cartón con borde, y los de texto, subrayados.
- **Campos de texto:** fondo claro con borde de tinta; los avisos, tarjeta amarilla con
  borde.

### Los colores de las zonas

Planos y saturados, como fichas impresas:

| Zona | Color |
|---|---|
| rojo | `#E9573F` |
| morado | `#9B78DB` |
| azul | `#4A93E0` |
| verde | `#55B67C` |
| amarillo | `#F7C531` |
| gris | `#B3ACA2` |
| naranja | `#F28A2E` |

El gris y el naranja solo aparecen en algunos mapas (ver [[Mapas]]).

El color del número **se elige por contraste** con `tintaSobre()`: la tinta o el cartón,
el que más contraste tenga con el fondo. Sobre todos los colores de zona gana la tinta.

## La elección de mapa

El mapa se elige en el lobby, con las 4 tarjetas en dos columnas (`TarjetaDeMapa`), y en
"Contra bots", en una sola fila de tarjetas compactas (`TarjetaDeMapa.fila`, con
`compacta`: la miniatura y "Nivel N"), para que todo quepa sin bajar. Hasta el 2026-11-21 era también el inicio sin conexión ("Elige
un mapa", para jugar solo). Cada tarjeta es una pieza de cartón claro con borde de tinta y
sombra dura (la elegida es amarilla), y lleva:

- **la miniatura del mapa** (`MiniaturaDeMapa`): las 49 casillas del color de su zona,
  con las iniciales marcadas con su aro y su estrellita. Desde el 2026-11-21 es un solo
  `CustomPainter`: antes era el `TableroWidget` de la partida, con 49 casillas animadas por
  tarjeta, y en el lobby las 4 tarjetas se volvían a dibujar con cada pregunta a la sala;
- **el nombre** ("Nivel 3") y cuántas zonas tiene.

Como `TableroWidget` se adapta al ancho, las miniaturas se achican solas. Ver
[[Mapas]].

## El tablero

- **Un tablero impreso y sin coordenadas.** Las 49 casillas son fichas de color plano,
  separadas 4 px entre sí sobre una **base de tinta**: lo que se ve entre ellas es la
  cuadrícula oscura de un tablero impreso. La base lleva una sombra dura debajo, como
  pieza.
- **Se adapta al ancho de la pantalla.** Cada ficha mide lo que cabe: el ancho disponible
  menos el borde de la base, entre 7, menos la separación, redondeado hacia abajo y con
  48 px como máximo.

  | Pantalla | Ancho para el tablero | Ficha |
  |---|---|---|
  | PC (las pantallas miden 480 como máximo) | 480 | 48 |
  | Celular de 360 px | 336 | 42 |
  | Celular de 320 px | 296 | 36 |

  Los 336 y 296 salen de descontar los 12 px de margen de cada lado de la pantalla.

## Las casillas

- Cada casilla es una **ficha con esquinas redondeadas** del color de su zona, sin borde.
- Las 6 casillas iniciales llevan un **aro tenue** de 2 px, en un tono más oscuro de su
  propio color, y desde el 2026-11-21 una **estrellita** en la esquina de arriba a la
  derecha (`EstrellaDeInicial`), como la estrellita de la tarjeta del mapa: así se sabe
  cuáles son en el reparto, en la partida, en las tarjetas y en el tablero de otro. Antes
  solo estaba el aro, y no se notaba cuáles eran.
  - Sin número, la estrella va en contorno; con número, llena. Va en tinta o en cartón,
    el que más contraste con la casilla (`tintaSobre`).
  - **La elegida en el reparto la enciende**: llena de amarillo con borde de tinta, un
    poco más grande y con un saltito (sin él, con "Quitar animaciones").
  - Ocupa un 32 % de la casilla y no tapa el número.
- El número va al centro, en Archivo Black, a un 44 % del tamaño de la ficha.

### Cómo se resalta una casilla

Para resaltar una casilla se **ilumina**: se aclara hacia el blanco sin perder el color de
su zona. Las que se pueden usar, además, quedan **encendidas**: llevan un aro de cartón de
3 px y, por fuera, un borde amarillo de ficha, sin difuminar, que se ve aunque la base
del tablero sea oscura. La casilla que se tocó y no se pudo usar lleva un **aro rojo**
mientras se explica por qué (`marcada`).

| Caso | Cuánto se aclara | Aro y borde amarillo | Dónde se usa |
|---|---|---|---|
| Normal | nada | no | — |
| `Iluminacion.posible` | mucho (`_aclarado = 0.4`) | sí | Partida: ahí se puede anotar el dado |
| `seleccionada` | mucho, igual que `posible` | sí | Preparación: la casilla donde va a caer el próximo número |

**Se ilumina o no, sin medias tintas** (desde el 2026-11-21). Hasta entonces, las
casillas pegadas al número del ancla cuya zona no aceptaba el otro dado se aclaraban un
poco (`Iluminacion.bloqueada`), y no se entendía si se podía o no. Ahora no se iluminan;
al tocarlas, igual se explica por qué no.

El cambio es una **transición suave** de 160 ms (`AnimatedContainer`). Solo se animan el
color y el aro. El tamaño queda fuera de la animación: si se animara, al achicar la
ventana el tablero se desbordaría mientras dura la transición.

Las constantes están al principio de `lib/ui/widgets/celda_widget.dart`.

### El número iluminado

En la partida, las casillas que tienen el número que sacó el dado ancla **iluminan su
número**: va en tinta sobre un círculo de cartón con borde de tinta, al centro de la
casilla. Así se ve
rápido junto a qué casillas se puede jugar. Es `numeroResaltado` en `CeldaWidget`.

**En el tablero no hay ninguna ⚓**: el ancla es solo un dado. Ver [[Turnos y jugadas]].

## Los dados

`DadoWidget` dibuja cada dado **como una pieza**: un cubo claro de 68 px con borde de tinta,
sombra dura y **los puntos** de su cara (de 1 a 6), repartidos en una grilla de 3×3.

- **El dado ancla se hunde** (casi sin sombra y un poco más abajo), se pinta del amarillo
  de ficha y, debajo, lleva ⚓ con la palabra **"ancla"**, que aparece con un fundido. Es
  el único lugar de la app donde aparece el ancla.
- Para lectores de pantalla (y para los tests), cada dado es un botón con la etiqueta
  "Dado: 4".

## La explicación

Al tocar una casilla vacía donde no se puede jugar, el motivo aparece **en la misma línea
de la indicación, arriba del tablero**, sin recuadro: un punto del color de la zona y el
texto, con un fundido (`LineaDeIndicacion`; con "Quitar animaciones", sin fundido). La casilla tocada lleva un **aro suave** en un
tono oscuro de su zona (`CeldaWidget.marcada`). A los 4 segundos, o con lo siguiente que
haga el jugador, vuelve la indicación de siempre. Puede ser que no está junto a ninguna
casilla con el número buscado, o la regla de la zona con lo que la zona ya tiene. Es lo
mismo en la partida de un jugador y en la partida en línea (`explicacion_de_jugada.dart`).
Ver [[Turnos y jugadas]].

> Hasta el 2026-11-11 iba en un recuadro color arena debajo del tablero; se cambió para que
> fuera más sutil y no moviera nada.

## Las reglas, a mano

En la preparación, en la partida y en la partida en línea, el botón **Reglas** (un libro,
arriba a la derecha) abre una hoja desde abajo sin salir de la partida
(`hoja_de_reglas.dart`): cómo se anota con el dado ancla y la regla de **cada color de
zona de ese mapa**, una vez cada uno, con una ficha de su color (en el Nivel 4, las dos
naranjas con su rango). En línea agrega cómo se ganan los puntos. Se cierra tocando fuera
o deslizando hacia abajo, y la partida sigue igual.

## Diálogos, avisos y el final

- **Lo que no tiene vuelta va en rojo.** Salir de la partida, rendirse y borrar la cuenta
  preguntan antes, con el botón de hacerlo en rojo y letra clara (`estiloDePeligro`); el
  de quedarse es un botón de texto. Las dos primeras usan la misma pregunta
  (`confirmacion.dart`). En un celular angosto los botones no caben en fila: van uno
  sobre otro, centrados, con el principal arriba (también en el diálogo del servidor).
- **Los íconos de los diálogos van en tinta**: el amarillo casi no se veía sobre el cartón.
- **Los avisos de la sesión** ("Cerraste sesión.", "Tu sesión venció…") llevan un ícono de
  información, no una palomita: no todos son buenas noticias.
- **El final**: el cartel del resultado lleva una **insignia**, una ficha redonda con el trofeo (`Insignia`). En línea, si ganaste, el
  cartel entero es amarillo; si ganó otro, de cartón con el trofeo amarillo; si nadie,
  con una bandera.
- **El código de la sala va en fichas**, una por letra, como las letras de un juego de
  mesa: así se dicta de a una. Para lectores de pantalla se anuncia entero.

## Animaciones (cartoon viejo)

Desde el 2026-11-17 las piezas se mueven como en los dibujos animados viejos, sin copiar
ninguno: con sus principios. Se decidió **solo movimiento** (sin grano ni efectos de
película: el fieltro, el cartón y la tinta quedan como están), **marcadas pero rápidas**
y el **iris solo al empezar y al terminar la partida**.

- **Aplastar y estirar:** las piezas se aplastan al chocar (más anchas y más bajas) y se
  estiran en el aire (`AplastarYEstirar`, desde abajo, como contra la mesa).
- **Rebote de goma** (`CurvaDeGoma`): se pasa de largo (alrededor de un 30 %) y vuelve
  con dos oscilaciones que se apagan, terminando exacto donde va.
- **"Animar en dos"** (`EnDos`): lo decorativo cambia a 12 cuadros por segundo, lo que
  da el aire de dibujo animado viejo; el movimiento de las piezas va suave.
- **Polvo y rayitas de brillo** (`NubesDePolvo`, `RayitasDeBrillo`): el "¡puf!" y el
  "¡ding!" de los cartoons, en cartón con borde de tinta y en tinta.

Todo vive en `lib/ui/animacion/cartoon.dart`, con las duraciones con nombre
(`Cartoon.toque`, `Cartoon.tirada`…). Reglas para todas:

- **Solo se mueve algo cuando pasa algo** (tocar, tirar, anotar, terminar, o aparecer en
  pantalla). **En reposo, casi nada** (ver [[Animaciones del menú]]): no gasta batería y las pruebas
  que esperan a que todo se quiete no se traban. Una prueba lo exige después de abrir cada pantalla.
- **Con "Quitar animaciones"** del sistema (`MediaQuery.disableAnimationsOf`), todo queda
  en su estado final al instante.
- **Solo transformaciones**, nunca cambios de tamaño: nada se desborda a mitad de camino.
- **Siempre dentro del mismo `Transform`**, también en reposo (con la identidad). Si una
  pieza que se toca cambia de lugar en el árbol al empezar a moverse, Flutter la crea de
  nuevo y se pierde el toque en curso: así los botones pedían dos toques hasta el
  2026-11-18 (ver [[Revisión de lógica]]).
- **El estado real cambia al instante**: lo que lee un lector de pantalla y lo que se
  puede tocar no esperan a la animación.
- **Medio segundo como máximo** cada una; el iris del final dura más, una vez por partida.

| Qué | Cuándo | Cómo |
|---|---|---|
| Botones principales (`PiezaPresionable`) | Al apretar y al soltar | Apretado, se hunde y se aplasta; al soltar, vuelve con la goma (se estira un instante) en 0,32 s |
| La tirada (`DadoWidget`) | Al tirar, y en línea con cada ronda (`tirada`) | Se agacha, salta estirándose y da una vuelta con las caras cambiando "en dos", y cae aplastado en su cara rebotando: 0,48 s; el segundo dado sale 60 ms después. La etiqueta "Dado: N" y el toque son siempre los de la cara real, aunque esté en el aire |
| El dado ancla | Al elegirlo | Brinca, cae aplastándose y queda hundido: 0,3 s |
| Anotar (`CeldaWidget`, `TableroWidget`) | Cuando aparece un número | El número aparece de golpe (de nada, se pasa y vuelve) y sale un "¡puf!" de polvo alrededor de la casilla, "en dos": 0,38 s. El polvo va encima de todo el tablero, para que no lo tape la ficha de al lado |
| "Aquí no se puede" | Al marcarse la casilla | Sacude la cabeza: de un lado al otro, tres veces, cada vez menos: 0,32 s |
| Casillas donde se puede anotar | Al encenderse | Un saltito, "¡aquí!", en ola desde arriba a la izquierda: 0,24 s cada una |
| Puntos (`FilaDePuntos`) | Cuando suben | El número nuevo hace "¡boing!" (aparece de golpe, se pasa y vuelve) y el viejo se achica; la pista de puntos crece pasándose un poco y se asienta: 0,42 s. La primera vez se dibujan donde están |
| La ficha del tiempo (`Sacudida`) | Cada segundo de los últimos 10 | Tiembla un instante, de un lado al otro, cada vez menos: 0,22 s |
| El logo (`LogoBrilliant`) | Al aparecer "Iniciar sesión" | Las 5 fichas caen una tras otra, como con gravedad, y rebotan al tocar la bandeja: 0,65 s, una sola vez |
| La insignia (`Insignia`) | Al aparecer el final | Entra de golpe con la goma y suelta rayitas de brillo alrededor, "en dos": 0,48 s |
| El iris al empezar (`Iris.apertura`) | Al empezar la ronda 1 | Se abre desde el centro, aunque la partida llegue de golpe sin pasar por la espera: 0,45 s; en su primera mitad, nada se puede tocar. Hasta el 2026-11-21, jugando solo, se cerraba antes sobre la preparación (`RutaConIris`, que se quitó con la partida sola) |
| El iris al terminar (`Iris.cierre`) | Al terminar la partida (no si se cerró el lobby) | Sobre toda la pantalla, con la barra de arriba (como el de empezar). El círculo se cierra hasta dejar solo el trofeo, se queda un instante y se vuelve a abrir: 1,1 s, una vez por partida. Si el trofeo quedó fuera de la pantalla, se lleva a la vista; si no se lo encuentra, se cierra sobre el centro. Mientras tapa (hasta que empieza a abrirse), lo de abajo no se puede tocar: no se ve (desde el 2026-11-18) |
| El aviso de zona (`PildoraDeAviso`) | Cuando alguien llena una zona, en la partida | Una píldora encima de la línea de indicación: aparece con un pop (escala con la goma y fundido, 0,22 s) y se va sola a los 2 s; si hay varios, de a uno. No mueve nada. Con "Quitar animaciones", entera de entrada. Desde el 2026-11-21 |
| Los tableros de los demás, al reordenarse (`TablerosDeLosDemas`) | Cuando cambia el orden por puntos | Cada ficha se desliza a su lugar nuevo: 0,32 s. Con "Quitar animaciones", cambia de lugar sin moverse |
| El parpadeo de la zona (`TableroChico`) | Mientras dura el aviso | En el tablero chico de quien la llenó, un aro claro en las casillas de la zona: prende y apaga tres veces "en dos" (1,2 s) y queda prendido hasta que se va el aviso. Con "Quitar animaciones", prendido sin parpadear |
| La estrella elegida (`EstrellaDeInicial`) | Al elegir una inicial en el reparto | Se agranda con la goma y queda amarilla: 0,24 s. Desde el 2026-11-21 |
| Una zona llena | La vez que se llena | Sus casillas se menean y se agrandan un poco, en ola: 0,46 s. Se detecta comparando el tablero de antes con el nuevo (`Region.completada`), así que sirve en cualquier sala |

Al dibujarse por primera vez (por ejemplo, al abrir una partida ya empezada) el tablero no
se mueve: todo sale de comparar con lo que había antes. Tampoco cuando pasa a ser el
tablero de otro mapa: compara la forma del mapa (qué casillas tiene cada zona, su color y
su regla), no la cantidad de zonas, y con otro mapa las casillas se dibujan de nuevo. Para que una casilla no pierda su
animación al volverse tocable, la ficha va siempre en el mismo lugar y el toque va
encima, en una capa aparte. Esa capa no se lee: para un lector de pantalla, la acción de
tocar va en la misma casilla que su número (hasta el 2026-11-18 quedaba como un botón
vacío encima de cada casilla). Si un botón se deshabilita con el dedo encima, se suelta
solo: no queda hundido ni aplastado al volver a habilitarse.

## Cómo se decidió

- **2026-11-17, animaciones de cartoon viejo:** se pidió que la app tuviera animaciones
  "estilo cartoon viejito". Se eligió solo movimiento (sin grano ni parpadeo de película,
  que ensuciaban el texto y gastaban batería), marcadas pero rápidas (ninguna jugada se
  frena más de medio segundo) y el iris solo al empezar y al terminar. Se descartaron las
  animaciones que se repiten solas (por ejemplo, casillas que laten en reposo): gastan
  batería y traban las pruebas que esperan a que todo se quiete. **El 2026-11-26** se pidió algo
  vivo en el menú; se hizo con ráfagas cortas lanzadas por un temporizador, no con animaciones sin
  fin (ver [[Animaciones del menú]]); la partida sigue sin moverse en reposo.

- **2026-11-13, lo que faltaba revisar:** se recorrieron en el emulador crear cuenta, los
  diálogos, el lobby y el resultado. Salieron: la ayuda del usuario cortada ("guio…"),
  el ícono del diálogo amarillo sobre cartón, "Rendirme" y "Salir" en el amarillo de los
  botones que invitan, los botones del diálogo apilados a la derecha, la ★ del ganador y
  "(se rindió)" cortados con el nombre, y el resultado sin cartel. Una prueba nueva
  encontró además que "Tirar dados" se desbordaba 9 px en 320 px.

- **2026-11-12, piezas de mesa:** con la skill `frontend-design` se propusieron tres
  direcciones (hoja cuadriculada, gemas, piezas de mesa) y se eligió la de piezas de mesa.
  El tema anterior (crema con acento lavanda y tarjetas blancas con sombra suave) era
  justo lo que la skill señala como genérico. Se revisó cada pantalla en el emulador:
  salieron y se arreglaron la hoja de reglas verde con letra oscura, el título cortado de
  la preparación en línea ("Quedan 57 s") y la fila de la ronda que no cabía en 320 px.
  Las pruebas de tamaños y la de la hoja de reglas lo vigilan.

- **2026-10-04, primera versión:** las jugadas válidas se marcaban con borde blanco y las
  bloqueadas se oscurecían, y la casilla seleccionada en la preparación llevaba borde
  ámbar.
- **2026-10-04, corrección:** el borde blanco hacía que la cuadrícula se viera blanca, y
  la idea era iluminar la casilla, no el borde. Se dejó la cuadrícula siempre negra y se
  pasó a aclarar el relleno. Las bloqueadas, en vez de oscurecerse, se iluminan un poco.
- **2026-10-04, regla del ancla:** las casillas con el número del dado ancla llevaban un ⚓
  chiquito en la esquina.
- **2026-10-09, el ancla es solo un dado:** se quitó la ⚓ del tablero, porque en el
  tablero no hay anclas, solo números. En su lugar, esas casillas iluminan su número.
- **2026-10-17, versión para celular:** el tablero medía siempre 360 px (7,5 casillas de
  48), y con los márgenes de la pantalla necesitaba 392 px: en un celular de 360 se
  desbordaba 32 px. Se hizo que las casillas se achiquen para caber, y las dos pantallas
  se envolvieron en `SafeArea` para no quedar debajo de la barra de navegación de Android.
  Ver [[Versión Android]].
- **2026-10-18, rediseño suave:** se pidió que la app fuera lo más amigable posible, con
  un estilo suave y pulido, y **sin mostrar coordenadas**. Se eligieron fichas
  redondeadas, dados con puntos y colores suaves.
  - **Se quitó la cuadrícula negra**, que se había pedido el 2026-10-04: las fichas
    separadas sobre una base ya marcan dónde termina cada casilla.
  - **Se quitaron las letras A–G y los números 1–7** alrededor del tablero, las chips
    "C1 = 4" de la preparación y el "C2 ·" de los mensajes.
  - Las casillas iniciales pasaron del borde negro grueso a un aro tenue de su color.
  - Al probar las capturas, las casillas aclaradas se veían desteñidas. Se les agregó el
    aro blanco con brillo, y el aclarado fuerte bajó de 0,55 a 0,4.
  - Los dados pasaron de un cuadro con el número a un dado con puntos.
- **2026-10-24, los 4 mapas:** se sumaron el gris y el naranja a la paleta, y la
  pantalla de elección de mapa con miniaturas. Ver [[Mapas]].
- **Cómo se pinta:** `CeldaWidget` no sabe nada de dados ni de reglas. Recibe
  `iluminacion`, `seleccionada` y `numeroResaltado`, y `TableroWidget` se los reparte con
  `iluminacionDe` y `numeroResaltadoEn`. Quien decide qué se ilumina es la pantalla, a
  partir de `state.evaluar(posicion)` y `state.tieneNumeroBuscado(posicion)` del bloc.
