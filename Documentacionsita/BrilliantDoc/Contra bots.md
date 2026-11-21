# Contra bots

Jugar contra la app, sin conexión y sin cuenta: de 1 a 5 bots, en fácil, normal o
difícil, sin reloj. Construido el 2026-11-20. Solo existe **sin conexión**: en línea no hay
bots, porque lo que corre en el celular no cuenta para el ELO (ver [[Modos de juego]]).

Ver también: [[Modos de juego]] · [[Multijugador]] · [[Pruebas]]

## Cómo se juega

1. El inicio sin conexión tiene dos opciones: **"Contra bots"** y "En esta WiFi"
   ([[Multijugador en LAN]]), y la línea "Las partidas sin conexión no se guardan.". Para
   practicar solo, un bot.
2. **"Contra bots"**, en una sola pantalla (desde el 2026-11-21): el mapa (los 4 en una
   fila de tarjetas compactas), cuántos bots (de 1 a 5) y la dificultad, y **"Empezar" fijo
   abajo**, siempre a la vista: no hay que bajar para empezar (lo de arriba solo se
   desplaza si la pantalla es muy baja). Sin el subtítulo "Sin reloj…", que ocupaba lugar.
   "Empezar" lleva directo al reparto, con el nombre del mapa arriba
   ("Reparte tus números" no cabía en un celular de 360, se vio en el emulador).
3. La partida es la del multijugador, con sus pantallas: el reparto, la partida, el
   marcador, las zonas y el resultado. **Sin cuenta regresiva**: los bots juegan tras una
   pausa corta (de 0,6 a 2 s, para que los "listo" aparezcan de a uno) y esperan al jugador.
   En la lista, en su tablero de arriba y en el marcador, los bots llevan un robot.
4. El resultado suma **"Jugar otra vez"**: otra partida con el mismo mapa, los mismos bots y
   la misma dificultad. Rendirse vuelve al inicio.

Los bots se llaman Tito, Lola, Paco, Nina, Rita (y Memo y Lupe si el jugador se llama como
uno de ellos): nunca como el jugador.

## Cómo está hecho

- La partida es una sala del `MotorDeSalas` dentro del celular, con
  `TiemposDeSala.sinLimites()`: nada vence y nadie queda fuera por no preguntar. El
  jugador la juega con `ClienteSalasLocal`, y la pantalla es `PantallaMultijugador` con esa
  sala (`codigoInicial`). Ver [[Multijugador#Las salas en el celular (2026-11-20)]].
- `ConductorDeBots` (`lib/multijugador/bots/`) hace jugar a los bots: cada vez que la
  pantalla pregunta (cada segundo) o manda algo, mira a quién le toca y le programa su
  jugada tras la pausa. Al salir de la partida deja de hacerlo. Para saber si a un bot le
  toca le pregunta al motor (`MotorDeSalas.leToca`), sin armar su vista; la vista se arma
  solo cuando juega (desde el 2026-11-21: antes armaba la de cada bot cada segundo).
- **Los bots piensan en segundo plano** (desde el 2026-11-21). El difícil mira las 21
  tiradas para cada jugada posible: en la PC tarda una mediana de 10 ms por jugada, 26 ms
  en el 5 % más lento y hasta 47 ms (repartir, 1 ms; el normal, 0,1 ms por jugada). En un
  celular eso son varios cuadros, y la pantalla se trababa un instante cada vez que un bot
  jugaba. Ahora decide en otro isolate (`compute`, con un `PedidoAlBot`: la dificultad, una
  semilla de su azar y su vista). Si se sale de la partida mientras piensa, lo que decida
  ya no se juega. En las pruebas piensa ahí mismo (`pensarAhora`): con el reloj falso un
  isolate no contesta. `BrilliantApp` lo da a las pantallas (`PensamientoDeLosBots`).
- **Un bot decide con la misma vista que vería un jugador** (`Bot.repartir` y `Bot.jugar`
  reciben una `VistaDeSala`): su tablero, sus jugadas legales, las zonas con sus puestos y,
  de los demás, solo qué casillas ocuparon. Desde el 2026-11-21 la vista también trae los
  números ya jugados de los demás, pero los bots no los miran (todavía).
- Para pensar rápido, el bot copia su tablero a uno liviano (`TableroDelBot`), con las
  mismas reglas de color de la app y el dado ancla pegado, sin diagonales.

## Las dificultades

- **Fácil**: reparte al azar entre los repartos válidos, y juega al azar entre las jugadas
  legales.
- **Normal**: reparte el que deja más tiradas con jugada (de 24 que prueba). En cada turno,
  cierra la zona que todavía paga; si no, avanza la zona a la que menos le falta; castiga
  dejar casillas donde ya no cabe ningún número; y prefiere conservar jugadas para la ronda
  siguiente.
- **Difícil**: reparte como el normal, probando 80. En cada turno, lo mismo, pero:
  - pesa cada zona por **los puntos que espera sacar de ella**: el puesto que sigue, menos
    los que van adelante, mirando la carrera por los tableros chicos de los demás (a quién
    le faltan menos casillas de esa zona);
  - cuenta la chance de cerrar la próxima las zonas a las que les falta una sola casilla;
  - **mira la tirada siguiente**: suma el promedio, sobre las 21 tiradas posibles, de su
    mejor jugada en la ronda que viene (quedarse sin jugada cuesta).

**Cuánto se nota** (2026-11-20, 200 partidas de 2 con semillas fijas, alternando mapas y
anfitrión): Normal le gana a Fácil en el 89-92 % de las partidas, y Difícil le gana a
Normal **entre el 61 % y el 64 %**, según la semilla. Para llegar ahí
se probaron otras ideas que no sirvieron: un "potencial" por zona (59-62 %) y medir lo que
falta en tiradas según la chance de llenar cada casilla (43-47 %). Los pesos del difícil
están en `bot.dart`, con la nota de cómo se eligieron.

## Pruebas

- `test/multijugador/bots/dificultades_test.dart`: 40 partidas de 2 a 6 bots de todas las
  dificultades en los 4 mapas, sin nada inválido y todas terminan; Normal le gana a Fácil y
  Difícil a Normal en más del 60 % de 200 partidas; los nombres.
- `test/multijugador/bots/conductor_de_bots_test.dart`: los bots reparten tras su pausa y no
  antes; juegan cada ronda y la ronda espera al jugador aunque pasen 10 minutos; al cerrar
  dejan de jugar; cada uno piensa con su dificultad y su vista, y si se cierra mientras
  piensa no juega; mientras piensa no se le pide otra vez.
- `test/ui/pantallas/contra_bots/contra_bots_de_punta_a_punta_test.dart`: por la pantalla y
  sin servidor, elegir, repartir y **jugar hasta el resultado**, sin reloj y con los
  robots, y "Jugar otra vez"; rendirse vuelve al inicio; en línea no hay bots. Desde que
  se quitó la partida sola (2026-11-21), es también el camino feliz por la pantalla.
- `test/ui/pantallas/tamanos/contra_bots_sin_desbordes_test.dart`: en los 5 tamaños, sin
  desbordes y, sin bajar, "Empezar" se ve entero; desde 360×640, también los mapas, los
  bots y la dificultad.
