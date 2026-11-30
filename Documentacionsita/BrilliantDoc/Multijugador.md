# Multijugador

Partidas en línea de 2 a 6 jugadores, en salas a las que se entra con un código.
**El servidor manda:** tira los dados, valida cada jugada, reparte los puestos de las
zonas y calcula los puntos. La app solo dibuja lo que el servidor le dice y le manda lo
que toca el jugador. Construido el 2026-11-10; por ahora es **jugable, sin diseño**.

Ver también: [[Puntuación]] · [[Servidor de cuentas]] · [[Cuentas en la app]] ·
[[Revisión de lógica]] · [[Pruebas]]

## Decisiones

| Tema | Decisión |
|---|---|
| Conexión | HTTP: la app le pregunta al servidor cada segundo (`GET /salas/<código>/?version=N`, 304 si no cambió) |
| Quién manda | El servidor. Tiene las reglas del juego portadas a Python, y una prueba de paridad exige que den lo mismo que las de la app |
| Salirse o desconectarse | Fuera al instante. Con 2 jugadores, gana el otro. **Si se va el anfitrión, ganan los demás.** Con 3 o más, si se va otro, la partida sigue; si queda uno solo, gana |
| Privacidad | Desde el 2026-11-21 se ve **el tablero ya jugado de cada uno, con sus números**: lo ya jugado, sin la casilla de la ronda en curso. Entre el 2026-11-17 y el 2026-11-21 se veía solo **qué casillas ocupó cada uno** (su tablero chico, en el marcador), al terminar cada ronda: la casilla de la ronda en curso no se muestra hasta que la ronda termina, porque todos juegan a la vez con los mismos dados. Antes no se veía nada del tablero de otro |
| Fin | Cuando todos llenaron su tablero o ya nadie puede jugar |
| Salas | Viven en la memoria del servidor: si se reinicia, las partidas terminan |

## Cómo se juega

1. **Crear o unirse.** Con la cuenta, **el multijugador es el inicio** (desde el
   2026-11-20; ver [[Modos de juego]]): "Jugar con otros", sin flecha atrás y con "Mi
   cuenta" arriba. "Crear sala" da un código de 6 caracteres, sin los que se confunden al dictarlo (0/O,
   1/I/L). Quien lo recibe lo escribe en "Código de la sala" y toca "Unirme".
2. **El lobby.** El código en fichas (con botón para copiarlo), la meta de puntos ("Gana el
   primero que llegue a 26 puntos.", que baja al entrar más jugadores), los jugadores (el
   anfitrión con estrella, hasta 6) y el mapa. **El mapa se elige con las mismas tarjetas de "Elige
   un mapa"**, con su tablero en miniatura (`TarjetaDeMapa`); la elegida lleva un borde de
   amarilla. Quien no es el anfitrión ve solo la tarjeta del mapa elegido. "Empezar" se
   habilita con 2 o más. **Salir del lobby** (o la flecha de atrás) vuelve directo al
   inicio; el anfitrión antes confirma ("¿Cerrar la sala? Los demás quedarán
   fuera.", desde el 2026-11-18), porque cerrarla deja fuera a todos. Si el anfitrión
   cierra la sala, los demás ven "El anfitrión cerró la sala." (no un resultado: no hubo
   partida). Si mientras sale la partida ya empezó, salir no hace nada: no se rinde sin
   preguntar.
3. **La preparación.** La misma pantalla del modo de un jugador (`PantallaPreparacion`, con
   `alConfirmar` y `titulo`), a pantalla completa, con la cuenta regresiva en el título
   ("Quedan 60 s"). Al tocar "Inicio" el reparto va al servidor y se espera
   a los demás, viendo quién ya terminó. A los 60 s, el servidor reparte al azar a quien
   no lo hizo. Si el servidor rechaza el reparto, o no le llega, la pantalla vuelve a ser
   editable con los mismos números (`PreparacionReabierta`) para corregirlo.
4. **La partida** (desde el 2026-11-21, ver [[#La partida, de arriba abajo (2026-11-21)]]).
   Arriba, la ronda, su cuenta regresiva y mis puntos; los **tableros de los demás**, con
   sus puntos y si ya jugaron; mi tablero; y abajo, los dos dados (los mismos para todos).
   El marcador y las zonas están en **"Cómo va"**, junto a "Reglas". Se toca un dado (el
   ancla) y una casilla iluminada; las casillas legales las calcula el
   servidor. Quien no tiene jugada con la tirada pasa solo; quien no juega en 60 s, pasa.
   Solo se iluminan las casillas donde se puede anotar; al tocar una casilla que no vale, la línea de arriba explica por qué, con las reglas de la app (la
   jugada nunca se manda).
5. **El resultado.** Quién ganó y por qué ("Se alcanzó la meta: 26 puntos.", "Todos
   llenaron su tablero", "Ya nadie puede jugar", "El anfitrión se fue: ganan los
   demás"…) y el ranking con puntos, primeros puestos y el tablero chico de cada uno (se
   toca para verlo en grande). Cómo quedaron las zonas, en "Cómo quedó", arriba.

**Gana el primero que llega a la meta**: 26 puntos con 2 jugadores, 24 con 3, 22 con 4 y
20 con 5 o 6. Se fija al empezar. Ver [[Puntuación#La meta (2026-11-17)]].

**"Rendirme" es una banderita en la barra de arriba durante la partida** (desde el 2026-11-30; antes era
un botón al fondo que siempre quedaba fuera de la vista; tiene su texto de ayuda "Rendirme"). Ella y
la flecha de atrás, durante el reparto o la partida, preguntan lo mismo:
"¿Rendirte? Quedarás fuera de la partida.". **Quien se rinde vuelve directo al inicio** (desde el 2026-11-18), con 2 o con más jugadores: no ve el resultado, y la
partida de los demás sigue. Si la partida termina con el diálogo abierto, el "sí" ya no
rinde a nadie. Quien quedó fuera por desconexión ve "Te desconectaste de la partida." y
sale sin que se le pregunte. Quien se rinde o se desconecta conserva sus puntos, pero no
puede ganar, ni se lleva el puesto de una zona que llenó en la ronda en que se fue.

## La partida, de arriba abajo (2026-11-21)

`vista_partida_en_linea.dart`, igual en las salas del servidor, contra bots y en la WiFi:

1. **La ronda**, su cuenta regresiva (sin reloj contra bots) y **mis puntos** ("Tú: 12 de
   26"). Si falta lugar se achican, la ronda menos que los puntos.
2. **Los tableros de los demás** (`tableros_de_los_demas.dart`), en una fila, **ordenados
   por puntos de izquierda a derecha**, como el marcador (`compararPorPuntos`). Cuando
   cambia el orden, cada ficha se desliza a su lugar (0,32 s; con "Quitar animaciones", sin
   moverse). Cada uno, en una ficha de cartón: su tablero chico,
   el nombre (con el robot si es bot, tachado si se fue), los puntos y si ya jugó la ronda
   (palomita o reloj de arena; si se fue, el ícono de salida). Se achican para que entren
   hasta 5 en una fila a 320 px. **Tocar uno abre su tablero en grande**.
3. La línea de indicación, mi tablero y, **abajo, los dados** y "Pasar turno". Antes los
   dados iban arriba del tablero; ahí van ahora los tableros de los demás.

**El tablero de otro en grande** (`detalle_del_tablero.dart`): un diálogo encima de la
partida con su nombre, sus puntos, cuántas casillas lleva, su tablero con **sus números**
(lo ya jugado, sin la ronda en curso, ver [[#El tablero chico de cada uno (2026-11-17)]]),
lo de la última ronda resaltado y sus zonas llenas. Se pone al día solo mientras está
abierto: al terminar la ronda aparece su número nuevo. En el resultado, el tablero chico de
cada fila también se abre. Con un servidor que todavía no manda los números, dibuja su tablero chico en grande y
dice "Este servidor todavía no manda los números.". Si ese jugador (o la sala) ya no está,
se cierra solo; "Cómo va", igual.

**El título de la barra**, en la partida y el resultado, es el nombre del mapa ("Nivel 4"),
contra bots, en la WiFi y en línea; en el lobby, "Multijugador".

**"Cómo va"** (`hoja_como_va.dart`, el ícono de barras junto a "Reglas"): una hoja que sube
desde abajo, viva, con el **marcador**, **"Lo que pasó"** (cada zona llena, de la más nueva a
la más vieja: "Ronda 7 · Lola llenó una zona verde: 1.º, +5"; sale de los puestos de cada
zona, así se ve entera aunque uno entre a mitad de la partida) y las **zonas**. Al terminar
dice "Cómo quedó", sin el marcador, que ya está en el resultado.

**El aviso de zona** (`avisos_de_zona.dart`): cuando alguien llena una zona, un popup
rápido lo dice ("Paco llenó una zona roja: 2.º, +4", "Llenaste…", o "…: 4.º, sin puntos"):
una píldora amarilla de una línea **encima de la línea de indicación**, entre los tableros
de los demás y el mío (`PildoraDeAviso`). No tapa los puntos, el reloj ni ningún tablero,
no mueve nada ni se puede tocar, aparece con un pop y se va sola a los 2 s. Si se llenan
varias en la misma ronda, salen de a una; el detalle queda en "Lo que pasó". Hasta el
2026-11-21 era un recuadro arriba, que tapaba la ronda, el reloj y mis puntos. Mientras dura, esa zona **parpadea** en
el tablero chico de quien la llenó (tres veces, y queda marcada hasta que se va el aviso;
con "Quitar animaciones", marcada sin parpadear). Se detecta comparando los puestos de cada
zona con los que ya se vieron: al entrar a una sala (o retomarla) no se avisa lo que ya
pasó, y en el resultado tampoco. El lector de pantalla lo anuncia.

Se vio en el emulador el 2026-11-21: contra 3 bots en difícil, los avisos de Lola y Paco
con el parpadeo, "Cómo va" con lo que pasó, y el tablero de la PC con sus números en la
WiFi.

## El marcador y el panel de zonas

En la hoja "Cómo va" (hasta el 2026-11-21 iban debajo del tablero), dos tarjetas de cartón
con borde de tinta, como las de los mapas:

- **Marcador** (`marcador.dart`). Los jugadores ordenados por puntos (si empatan, por
  primeros puestos; los empatados en todo comparten puesto) y los que se fueron al
  final, tachados. Cada fila: el puesto en un círculo (amarillo para el que va primero,
  cuando ya hay puntos), el nombre solo, debajo **"Tú" y si se fue** ("Tú, se rindió"),
  **un punto del color de cada zona que llenó**, si ya jugó la ronda y los **puntos
  grandes**, que cambian con un fundido suave, y una **pista de puntos**: una barra fina
  que se llena hasta la meta, para ver quién está cerca. La nota de arriba dice la meta. Mi fila va en amarillo suave. Las
  etiquetas van debajo y no pegadas al nombre: en un celular se cortaban con él. El
  resultado final usa las mismas filas (`FilaDePuntos`), con los primeros puestos en la
  misma línea de abajo, y arriba un cartel con quién ganó (ver
  [[Interfaz del tablero#Diálogos, avisos y el final]]).
- **Zonas** (`panel_de_zonas.dart`). Una fila por zona: una franja de su color, "Azul, 4
  casillas", sus **tres puestos** —los tomados con quién ("1.º ana") y los libres con lo
  que pagan ("2.º: 5"), el próximo con borde más marcado— y a la derecha lo que da ahora
  ("Da 5") o "Agotada" (la fila se apaga). Al dejar el dedo encima se ve en qué ronda la
  llenó cada uno. Para esto el servidor manda `puntos_por_puesto` en cada zona.

### El tablero chico de cada uno (2026-11-17)

El **tablero chico** de cada jugador (`tablero_chico.dart`, un solo `CustomPainter`) va,
desde el 2026-11-21, arriba de mi tablero (el de los demás) y en cada fila del resultado.
Antes iba en cada fila del marcador. Se escala al lado que le toca (`lado`):

- las casillas **ocupadas** con el color pleno de su zona y **un punto oscuro al centro**,
  como una ficha puesta (desde el 2026-11-21: sin él, en un celular costaba ver cuáles
  eran), y las **vacías** muy aclaradas hacia el cartón;
- sin los números (el tablero chico es muy chico para ellos). Hasta el 2026-11-21 la sala
  mandaba solo los nombres de las casillas (`ocupadas`); desde entonces manda también sus
  números (`numeros`), para ver el tablero de otro en grande;
- la casilla que ocupó en la **última ronda** con un **aro amarillo**, dibujado sobre la
  tinta de alrededor para que se vea aunque la casilla sea amarilla (`ultima`);
- el de quien se fue, apagado.

El servidor guarda la casilla de cada jugador por ronda: la de la ronda en curso no se
manda hasta que la ronda termina; en la preparación no se manda nada (el reparto es
secreto); al terminar la partida, todo. Al lado del nombre no cabía en un celular de
320 px, por eso va debajo, con lo demás (las zonas llenas, "Tú" y la pista de puntos) a
su derecha.

Así se sabe quién va ganando, cómo avanza cada uno y qué zonas siguen dando puntos sin
ver los números de nadie. Los puntos de cada puesto están en [[Puntuación]].

**Los números de los demás (2026-11-21).** Se decidió que el tablero de otro se pueda ver
con sus números. La sala (el servidor y el motor del celular, iguales por la paridad) manda
`numeros` (casilla -> número) con **las mismas casillas que `ocupadas`**: en la
preparación, nada (el reparto sigue secreto); la de la ronda en curso, tampoco, hasta que
la ronda termina; al terminar la partida, todo. Las jugadas legales y el tablero en curso
siguen siendo solo de cada uno. Un servidor viejo no los manda, y la app los toma como
vacíos. Los bots no los miran. La sala de la WiFi pasó a la versión 2, para que una app
vieja y una nueva no jueguen viendo cosas distintas.

## Desconexiones

- La app pregunta cada segundo; preguntar (o cualquier otro pedido) es lo que le dice al
  servidor que el jugador sigue ahí.
- **3 s sin respuesta:** "Reconectando con el servidor…". **10 s:** "Se perdió la conexión.
  Si no vuelve, quedas fuera de la partida." Mientras tanto se sigue viendo el tablero.
- **El servidor saca a quien pasa más de 10 s sin hablarle.** Un corte más corto no cuenta.
- La cuenta regresiva de la ronda se descuenta en la app (`SalaState.segundosQueQuedan`):
  el 304 no trae los segundos nuevos, y sin esto el tiempo se quedaba congelado. Nunca baja
  de "0 s".
- El tiempo se mide con un cronómetro (`relojMonotono`), no con la hora del teléfono: si
  el teléfono ajusta su reloj a mitad de partida, la cuenta no salta.
- Si el servidor se reinició, la sala ya no existe: la app lo dice y deja volver.
- ⚠️ Si el celular pasa a segundo plano más de 10 s, queda fuera.

## Fluidez (2026-11-21)

La app le pregunta a la sala cada segundo, y antes **la pantalla entera se volvía a dibujar
con cada pregunta**, aunque no hubiera cambiado nada: el estado cambia de hora para que la
cuenta regresiva baje. Ahora:

- `PantallaMultijugador` solo se redibuja si cambió algo más que la hora
  (`SalaState.soloCambiaLaHora`);
- la cuenta regresiva de la ronda, el "Quedan N s" del reparto y el "Esperando a los
  demás (N s)" escuchan los segundos por su cuenta (`BlocSelector` del segundo redondeado);
- mi tablero se arma una vez por cada tablero que manda la sala, y el vacío de cada mapa
  una sola vez (`Tablero.desdeMapa` lo guarda: el tablero no cambia nunca);
- el detalle del tablero de otro y "Cómo va" se redibujan solo cuando llega otra sala;
- las miniaturas de las tarjetas de mapa se dibujan con un solo pintor;
- los bots piensan en otro isolate (ver [[Contra bots]]).

Una prueba lo exige: con tres segundos que pasan sin cambios, el reloj baja y el tablero
es el mismo objeto (sin el arreglo, falla).

## Código

- **App:** `lib/multijugador/` (modelos, `ClienteSalas` con `ClienteSalasHttp`, `SalaBloc`,
  sus eventos y su estado) y `lib/ui/pantallas/multijugador/` (una vista por etapa,
  `ListaDeJugadores`, `PanelDeZonas`). El token no sale del `SesionBloc`: el cliente de salas
  lo pide prestado con `conToken`.
- **Servidor:** `Brilliant-servidor/salas/` (`dominio.py`, Python puro con un reloj que los
  tests controlan; `views.py`, la API) y `juego/` (las reglas y los puntos). La API está en
  el README del servidor.
- **Las reglas compartidas:** la app genera `tool/exportado/mapas.json`,
  `casos_de_jugadas.json`, `puntos.json` y `casos_de_salas.json` (`dart run
  tool/exportar_para_el_servidor.dart`), que se copian a mano a
  `Brilliant-servidor/juego/datos/`. Un test de cada lado falla si no coinciden.

## Las salas en el celular (2026-11-20)

Sin conexión (ver [[Modos de juego]]) no hay servidor: las salas se juegan dentro del
celular, contra bots o con un celular de anfitrión en la WiFi. Para eso la app tiene un port
de `salas/dominio.py`:

- `lib/multijugador/motor/motor_de_salas.dart` — `MotorDeSalas`: el lobby, el reparto, las
  rondas, las salidas, los puestos, la meta y la vista de cada jugador, con los mismos
  estados, códigos y mensajes. El reloj, los dados, el azar del reparto vencido y el código
  de la sala se le pasan (los tests los fijan). `TiemposDeSala` dice cuánto dura cada cosa;
  con `TiemposDeSala.sinLimites()` no vence nada ni nadie queda fuera por no preguntar
  (contra bots, que esperan al jugador). Un jugador puede ser un bot: la vista lo dice con
  `"bot": true` (el servidor no lo manda).
- `lib/multijugador/motor/puntuacion.dart` — la tabla de puntos, la meta y los puestos, y
  el nombre de cada tipo de zona (`nombreDelTipo`, que antes vivía en la herramienta de
  exportar).
- `lib/multijugador/motor/cliente_salas_local.dart` — `ClienteSalasLocal`, un
  `ClienteSalas` que le habla al motor como un jugador. Cada vista pasa por JSON y por
  `VistaDeSala.desdeJson`, igual que la que llega por HTTP: **las pantallas son las mismas**
  y no saben dónde está la sala.
- `SalaBloc` puede empezar dentro de una sala que ya existe (`SalaRetomada`), y
  `PantallaMultijugador` recibe su `ClienteSalas` y ese código (`salas`, `codigoInicial`).
- `lib/juego/validacion_jugada.dart` suma `jugadasLegales` y `hayJugadaPosible`, que solo
  existían en Python.

Sobre esto se juega [[Contra bots]]: los bots son jugadores de la sala que la app hace
jugar (`ConductorDeBots`), y `PantallaMultijugador` ofrece "Jugar otra vez" en el
resultado (`alJugarOtraVez`). El robot de cada bot sale de `"bot": true` en la vista
(`JugadorEnSala.esBot`).

Y sobre esto mismo se juega [[Multijugador en LAN]] ("En esta WiFi"): el celular anfitrión
atiende su `MotorDeSalas` por HTTP (`SalaLan`, `lib/multijugador/lan/`), con las mismas
rutas y el mismo JSON que el servidor de la PC, y los invitados juegan con el
`ClienteSalasHttp` de siempre. `PantallaMultijugador` con `enLaWifi: true` solo cambia el
lobby: el nombre de la sala en lugar del código.

**La paridad.** `casos_de_salas.json` son partidas guionadas que juega el motor de la app
(una entera por mapa, rendirse, el anfitrión que se va, una desconexión, el reparto y la
ronda vencidos, y el lobby con 30 pedidos que se rechazan): cada paso con quién hizo qué, a
qué hora y lo que vio después. El servidor (`salas/tests/test_paridad_con_la_app.py`) repite
cada paso con `Salas`, con los mismos dados, el mismo azar y los mismos códigos, y exige ver
lo mismo: la sala, o el error con su código, su motivo y su mensaje. Para barajar igual el
reparto vencido, los dos lados usan el generador de la herramienta y barajan desde el final
(como `random.shuffle`). Se comprobó que la prueba falla si una vista cambia en un solo
punto.

## Pruebas

En la app, un archivo por situación en `test/multijugador/` y
`test/ui/pantallas/multijugador/` (lobby, preparación, partida, desconexión, privacidad,
resultado), más los 5 tamaños de pantalla. Contra el servidor real, 14 partidas con
varios clientes. En el servidor, 239 tests de salas. El detalle, en [[Pruebas]].

## Buscar partida (2026-11-25)

Además de las salas con código (que ahora son **amistosas**: no cuentan para el rango), el
inicio en línea tiene "Buscar partida": una cola que junta de 2 a 4 jugadores de MMR parecido y
arma una sala sin anfitrión. Ver [[Buscar partida]] y [[Clasificación y ELO]].

## Pendiente

- El diseño de las pantallas (por ahora son funcionales).
- Probar con varios celulares de verdad en la misma WiFi.

## Los botones mientras va un pedido (2026-11-18)

- Mientras un pedido va al servidor, lo que lo mandaría otra vez no responde: las
  casillas, "Pasar turno", "Inicio" en el reparto y "Rendirme". Así un doble toque manda
  un solo pedido.
- La jugada y "Pasar" llevan la ronda que el jugador veía al tocar: si mientras tanto
  llegó la siguiente, el servidor la rechaza ("La ronda ya cambió.") en lugar de anotarla
  en la ronda nueva.
- Un error de la sala se va solo cuando cambia la ronda o el estado.
- Un dado sin jugadas se ve apagado; tocar el mapa ya elegido no manda nada; "Jugadores
  (n/6)" cuenta solo a los que siguen; copiar el código lo dice con una palomita.
- Una sala con un mapa que la app no tiene, o una casilla fuera del tablero, se avisa como
  respuesta rara al leerla, en lugar de romper la pantalla.

## Los mensajes de la sala (2026-11-18)

Cortos, que dicen lo que pasó, y ninguno si la pantalla ya lo muestra:

- **Sin conexión** en una acción: "Sin conexión. Intenta de nuevo." (no si ya se ve
  "Reconectando…" o "Se perdió la conexión.").
- **Una jugada rechazada**: "Esa casilla ya tiene número.", "Esa casilla no está junto al
  número del dado ancla.", "Esa zona no acepta ese número."; "La ronda ya cambió.".
- **Nada** cuando la sala ya está en otro momento (la partida empezó o terminó, el reparto
  venció, faltan jugadores, ya no juego): la pantalla ya lo muestra.
- El código vacío se dice bajo el campo: "Escribe el código".
- El mensaje del servidor se muestra solo si es uno suyo (trae código): nunca el de DRF en
  inglés. Una respuesta que la app no entiende: "La app no es compatible con este
  servidor. Actualízala.".
- "La sala ya no existe.", "Se perdió la conexión.", "Te desconectaste de la partida.";
  un motivo de fin desconocido: "La partida terminó.".
