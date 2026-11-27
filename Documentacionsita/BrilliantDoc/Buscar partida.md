# Buscar partida

La cola del multijugador en línea, como la del League of Legends: se busca, aparece "¡Partida
encontrada!" y hay unos segundos para aceptar o rechazar. **Es la única forma de que una
partida cuente para el rango**; las salas con código son amistosas. Construido el 2026-11-25.

Ver también: [[Clasificación y ELO]] · [[Multijugador]] · [[Modos de juego]] · [[Servidor de cuentas]]

## Cómo funciona

- **Se busca** con "Buscar partida" en el inicio en línea. Mientras se busca se ve cuánto
  lleva ("1:12 · 3 buscando") y "Cancelar"; no se puede crear ni unirse a una sala (el
  servidor tampoco lo deja: `ya_estas_en_la_cola`).
- **La cola arma partidas de hasta 4.** El que más espera manda: al principio busca de 4; a
  los 30 s acepta de 3 y al minuto de 2. Se juntan los de **MMR parecido**: la ventana empieza
  en ±150 y crece 10 por segundo de espera (al minuto, casi cualquiera).
- **La partida encontrada** sale encima de lo que se esté viendo (también sobre la
  Clasificación o un perfil), con una vibración, el tiempo que queda (15 s) en un anillo, una
  marca por cada jugador (verde si ya aceptó) y **Aceptar** / **Rechazar**. Nunca dice contra
  quién se juega. No se cierra tocando afuera ni con la flecha de atrás.
- **Si todos aceptan**, el servidor arma la sala (mapa al azar, ya en el reparto) y la app
  entra a ella, cerrando lo que hubiera encima.
- **Si alguien rechaza o no acepta**, ese jugador sale de la cola (se le dice por qué: "No
  aceptaste a tiempo", "Rechazaste la partida") y **los demás vuelven a buscar con lo que
  llevaban esperando**, con el aviso "Alguien no aceptó. Sigues en la cola." Sin castigo.
- **Preguntar cuenta como estar conectado**: la app pregunta cada segundo; quien deja de
  preguntar 10 s sale de la cola. Al salir de la pantalla buscando, la app sale de la cola.

## Detalles que se cuidaron (revisión del 2026-11-26)

- **Si la cola te saca por dejar de preguntar** (sin red, app en segundo plano), al volver la app
  dice "Se perdió la conexión: saliste de la cola." en vez de mostrar "Buscar partida" como si nada.
- **Cancelar mientras una pregunta va en camino** no vuelve a poner "Buscando": la respuesta vieja
  se ignora.
- Si el servidor no pudiera armar la sala, nadie se pierde: todos siguen en la cola.
- En una sala de la cola **no se marca a nadie como anfitrión** (la lista de la preparación).
- **Rendirse** en una partida de la cola avisa: "Quedarás fuera de la partida y perderás LP como
  último."; en una sala con código, solo que quedas fuera.
- La racha de victorias no cuenta una partida de la que te fuiste, y en "Tu última partida" quien
  se fue de una anulada ve lo que perdió en vez de "Anulada".

## Las salas emparejadas

Una sala que armó la cola (`Sala.emparejada` en el servidor) **no tiene anfitrión que mande**:
la regla "se fue el anfitrión, ganan los demás" no corre, y la partida sigue mientras haya dos.
Es la única que deja un resumen para la clasificación. La vista de la sala no cambió (la
paridad con el motor de la app y la privacidad siguen igual): la app sabe que la partida es de
la cola porque ella misma la recogió (`SalidaDelMultijugador.codigoDeCola`).

## En el servidor

`salas/cola.py` (Python puro, con el cerrojo y el reloj de las salas: el tiempo solo corre
cuando alguien pregunta, sin hilos) y la API `/cola/`:

| Ruta | Qué hace |
|---|---|
| `POST cola/` | Se pone a buscar |
| `GET cola/` | `fuera`, `buscando`, `propuesta` o `lista` (con el `codigo` de la sala) |
| `POST cola/aceptar/` · `rechazar/` · `salir/` | Aceptar, rechazar o dejar de buscar |

## En la app

- `lib/multijugador/cola.dart` (el estado, *sealed*: `ColaFuera`, `ColaBuscando`,
  `ColaPropuesta`, `ColaLista`), `cliente_cola.dart` (interfaz + HTTP, con "respuesta rara"
  como las salas) y `cola_cubit.dart` (pregunta cada segundo y entrega el estado).
- `PantallaInicioEnLinea` tiene el `ColaCubit`: abre el diálogo
  (`dialogo_partida_encontrada.dart`) cuando aparece una propuesta, y con `ColaLista` cierra
  lo de encima y entra a la sala. `buscador_de_partida.dart` es el botón y la espera.
- El indicador de espera es un reloj de arena **quieto** a propósito: una animación sin fin
  impide que las pruebas den la pantalla por asentada.
- **La tarjeta "Clasificatoria"** del resultado sale solo en las partidas de la cola; en una
  sala con código sale "Partida amistosa" ([[Clasificación y ELO#Partidas anuladas]]).

## El inicio en línea, con barra de abajo (2026-11-26)

El inicio en línea ya no es una sola columna: tiene **una barra de abajo** (`BarraDelInicio`) con cinco
botones, **fuera** de lo que se desplaza, y cada botón es una **pestaña**: **Clasificación · Ligas ·
JUGAR · Sala · Amigos**. **Jugar** es la ficha amarilla redonda del centro, más grande, que sobresale
de la barra (un dado, o un reloj de arena mientras se busca partida: así se ve desde cualquier
pestaña). El elegido sube como una ficha amarilla con un rebote de goma. En la partida (y en el
lobby) la barra no está.

- **Jugar** (`vista_inicio_en_linea.dart`, de arriba abajo): **tu rango** (el emblema, la liga, la
  barra de LP, las cinco marcas de la clasificación y la **temporada**; recién empezada una
  temporada dice dónde quedaste en la anterior; al tocarlo, tu perfil), **Buscar partida**, **tu
  última partida** ("1.º de 4 · Nivel 2", "+18 LP · hace 2 h", la racha; las anuladas ni suman ni
  cortan la racha) y **el podio** con "Ver clasificación".
- **Sala** (`pestana_sala.dart`): "Jugar con amigos": **Crear sala** o **entrar con el código en seis
  casillas** como fichas (las del lobby, `FichaDeLetra`; la siguiente por escribir resaltada) y
  "Unirme". Por debajo hay un campo de texto de verdad, transparente (`CampoDeCodigo`, clave
  `campo-codigo`), que recibe el teclado y el pegado: solo letras y números, en mayúsculas. Mientras
  se busca partida se apaga y lo dice.
- **Clasificación** y **Ligas**: antes eran pantallas aparte; ahora son el contenido de su pestaña
  (`ContenidoDeClasificacion`, `ContenidoDeLigas`), con el título de la temporada arriba. Ver
  [[Clasificación y ELO]].
- **Amigos**: ver [[Amigos]]; el número rojo de la barra suma sus avisos.

**Cómo se arma** (`lib/ui/pantallas/inicio/`): `PestanaDelInicio` (el orden de la barra),
`PestanasDelInicio` (cada pestaña se **arma la primera vez que se visita** y se conserva, con su
desplazamiento y lo que ya pidió: no se vuelve a pedir todo; al cambiar, la nueva entra con un
fundido y un desliz corto) y `BarraDelInicio`. La pestaña que se ve vive en `PantallaInicioEnLinea`
(`ValueNotifier`) y llega por `SalidaDelMultijugador.pestana`: al volver de una sala, sigues en la
pestaña donde estabas. El título de arriba cambia con la pestaña y **la flecha de atrás vuelve a
Jugar** antes de salir de la app. Los indicadores de espera están **quietos** a propósito (un reloj
de arena): una animación sin fin impide que las pruebas den la pantalla por asentada.

## Pruebas

El inicio: `test/ui/pantallas/multijugador/inicio/inicio_en_linea_test.dart` (tu rango en cada caso, la
temporada, la última partida y la racha, el podio, los fallos, el código en casillas y los 5 tamaños) y
`test/ui/pantallas/inicio/barra_y_pestanas_test.dart` (la barra y las pestañas).
Servidor: `test_cola.py` (el tamaño según la espera, la ventana de MMR, aceptar, rechazar o no
contestar, volver con su espera, no estar en cola y en sala a la vez) y `test_api_cola.py`. App:
el cliente (`test/multijugador/cliente_cola_test.dart`), el cubit (`cola_cubit_test.dart`) y las
pantallas con una cola falsa (`test/ui/pantallas/multijugador/cola/`), en los 5 tamaños. Y contra
el servidor de verdad: 4 cuentas buscan, aceptan, juegan y quedan registradas; una sala con
código no; y buscar y cancelar. Ver [[Pruebas]].

## Lo que queda

- Un jugador que se rinde apenas empieza sigue perjudicando a los demás (pierden la partida, no
  LP: ver partidas anuladas).
- Cómo evitar que dos amigos busquen a la vez para caer juntos.
- Elegir entre duelo y todos contra todos (hoy la cola decide el tamaño).
