# Clasificación y ELO

El rating de los jugadores del servidor, sus rangos (al estilo del League of Legends de
2013 a 2018) y la clasificación de todos. Solo cuentan las partidas **en línea**: lo que
corre en el celular (contra bots, en la WiFi) no se puede comprobar y nunca le habla al
servidor (ver [[Modos de juego]]). Construido el 2026-11-24.

Ver también: [[Buscar partida]] · [[Modos de juego]] · [[Multijugador]] · [[Servidor de cuentas]] · [[Pruebas]]

## Qué sistema de rating se eligió, y por qué

Las partidas son de 2 a 6 jugadores, todos contra todos, y terminan con un orden. Se
compararon:

| Sistema | Qué tal para esto |
|---|---|
| **Elo** (y **Glicko-2**) | Están hechos para dos jugadores. Llevarlos a todos contra todos obliga a partir cada partida en duelos y a normalizar a mano; con 5 o 6 jugadores los cambios salen bruscos. Elo tampoco sabe cuándo un jugador es nuevo. |
| **TrueSkill** (Microsoft) | Está hecho para varios jugadores, pero es de Microsoft y tiene patente. |
| **OpenSkill** | La alternativa abierta a TrueSkill: el método bayesiano de Weng y Lin (2011), con precisión parecida y más rápido. Admite cualquier cantidad de jugadores, empates y **lleva la duda de cada jugador** (`mu` la habilidad, `sigma` la duda): los nuevos se acomodan rápido y los veteranos se mueven menos. |

Se eligió **OpenSkill, modelo Plackett-Luce** (`openskill` 6.2.0, licencia MIT, sin
dependencias). Se instala **en Python puro** (`--no-binary`, como `zeroconf`): la librería
trae partes compiladas y el Control de Aplicaciones de Windows ya bloqueó DLL sin firmar en
este proyecto.

Fuentes: [OpenSkill (arXiv 2401.05451)](https://arxiv.org/abs/2401.05451), [openskill en
PyPI](https://pypi.org/project/openskill/), [la evaluación de sistemas de rating en juegos
todos contra todos (arXiv 2008.06787)](https://arxiv.org/abs/2008.06787), el [wiki de rangos
del LoL](https://wiki.leagueoflegends.com/en-us/Rank_(League_of_Legends)) y las
[notas de Riot sobre las series y los LP](https://support-leagueoflegends.riotgames.com/hc/en-us/articles/4405783687443).

## Qué partida cuenta, y el puesto de cada uno

- Cuenta **solo la partida que armó [[Buscar partida|la cola]]** (desde el 2026-11-25), con 2
  o más jugadores y sea cual sea su motivo de fin. **Las salas con código son amistosas**: se
  juegan igual pero no tocan el rango ni se guardan. Así nadie elige contra quién sube. **Irse
  durante el reparto sí cuenta.**
- **Puesto:** primero los que siguen jugando, por puntos y después por primeros puestos (los
  empatados comparten puesto). Detrás, **los que se rindieron o desconectaron**: el que se
  fue antes queda más abajo. Así nadie se va para no perder LP. Antes de esto el servidor no
  sabía en qué orden se iban (`Jugador.salio_en`).
- **Quien se fue pierde LP como último, siempre** (revisión del 2026-11-26): aunque su salida haya
  sido tarde y el orden de salida lo deje a media tabla, los LP se calculan con el último puesto, y
  nunca suma una victoria. El orden de salida solo cuenta para el rating oculto (es información
  real de habilidad). Antes, quien se iba tarde podía **ganar** LP.
- Quien ya no tiene cuenta (se borró a mitad de la partida) no cuenta para el rating; los
  demás sí, y **los puestos se vuelven a numerar** entre las cuentas que quedan (si no, los LP
  salían de escala). Con menos de 2 cuentas vivas no hay contra quién y no se toca ningún rating.

## Las ligas y los Puntos de Liga (LP)

Como el LoL de 2013 a 2018: **Bronce, Plata, Oro, Platino y Diamante**, cada una con
divisiones de la **V a la I** (25 divisiones), y **Maestro**. **Retador** son los 3 de
Maestro con más LP, con 100 o más (se calcula al leer, no se guarda). Hierro y Gran Maestro
llegaron en 2019: no hay. No hay series de ascenso.

- **El MMR oculto** sale de la habilidad: `1000 + 40·(mu − 25)`. Una cuenta nueva tiene 1000
  (cerca de Plata V). Cada división tiene un MMR de referencia, de 700 (Bronce V) a 2140
  (Diamante I), de 60 en 60; Maestro, 2200.
- **5 partidas de clasificación** al empezar, sin rango a la vista ("3 de 5"). Con la quinta
  se entra en la división que le toca al MMR, con 0 LP y **como mucho en Platino I**.
- **LP por partida:** de +20 al primero a −20 al último, en línea recta. Con 2 jugadores,
  ±20; con 6, +20, +12, +4, −4, −12, −20. Los empatados promedian su puesto.
- **Ajuste por MMR:** si el MMR está por encima de la división, se gana más y se pierde
  menos; por debajo, al revés (entre la mitad y una vez y media, 100 % por cada 300 puntos de
  diferencia). Quien está por encima de la mitad gana al menos 3, y quien está por debajo
  pierde al menos 3. Es lo que hace el MMR de LoL: quien va por debajo de su nivel sube más
  rápido.
- **Subir:** con 100 LP, a la división siguiente con los LP que sobran (de Diamante I, a
  Maestro, donde los LP no tienen tope).
- **Bajar:** con menos de 0, a la división anterior con 75 LP. **Después de subir hay 3
  partidas de colchón** en que se queda en 0 en vez de bajar. En Bronce V no se baja más.
- **No hay pérdida de LP por inactividad.** Con temporadas y pocos jugadores castiga de más;
  en su lugar, **Retador pide haber jugado en los últimos 14 días**.

## Temporadas (2026-11-25)

Las cierra **a mano** quien administra el servidor (`manage.py nueva_temporada`, con el servidor
encendido o apagado) **o solas, si tienen fecha de fin** (desde el 2026-11-30, ver más abajo).
Cerrar hace todo en una transacción:

- guarda cómo quedó cada cuenta (`TemporadaJugada`: liga, LP, si era Retador, partidas,
  victorias y mejor liga), que sale en su perfil como **"Temporadas pasadas"**;
- **reinicio suave**, como el LoL: la habilidad `mu` se queda en la mitad del camino a 25 y la
  duda `sigma` vuelve a ser al menos 5, así que las 5 partidas de clasificación ubican a cada
  uno cerca de donde estaba (y un poco más abajo si estaba muy arriba);
- cada cuenta vuelve a jugar sus **5 de clasificación** (0 LP, sin colchón; las partidas y las
  victorias de la temporada, en 0);
- abre la temporada siguiente. Cada partida guarda en qué temporada se jugó; la **Temporada 1** es
  todo lo anterior.

La foto se guarda **solo de quien jugó en esa temporada** (el reinicio sí es para todos): así el
perfil no se llena de "Sin clasificar" de temporadas en las que ni estuvo.

La tabla, "mi rango" y el perfil dicen en qué temporada estamos.

### Con fecha de fin, y lo que se lleva cada quien (2026-11-30)

- **La fecha la pone quien administra** (`manage.py fin_de_temporada 2027-01-31`, o
  `nueva_temporada --termina FECHA` para la que empieza; `--sin-fecha` la quita). Sin fecha, la
  temporada sigue abierta como antes. La fecha `AAAA-MM-DD` es el final de ese día, a la hora de la
  máquina donde se corre el comando; el servidor guarda en UTC. La temporada nueva **empieza sin
  fecha**.
- **Se cierra sola, sin programar nada**: la primera petición después de la fecha (la tabla, mi rango,
  una partida que se guarda, buscar partida, la lista de amigos, la lista de temporadas o una tabla
  final) la cierra, bajo un cerrojo y con un
  `UPDATE` condicional, así que cierra una sola aunque lleguen varias a la vez. `termino` y el
  `empezo` de la siguiente son la fecha planeada, no la hora de esa petición.
- **Una partida que termina después de la fecha** cuenta en la temporada nueva, como la primera de
  clasificación de quien la juega (los rangos ya se reiniciaron).
- **La insignia**: por cada temporada en que se clasificó, su mejor liga de entonces (o Retador).
  Sale en su perfil ("T1 · Oro") y en cada temporada pasada, con su **puesto final** de tantos
  clasificados.
- **El marco del emblema**: la liga de su insignia de la **última temporada que cerró**, hasta que
  cierre la siguiente. Se ve en la tabla, en el perfil y en la lista de amigos.
- **El resumen de fin de temporada**: la primera vez que abre la app después del cierre, un diálogo con
  su liga final, su puesto y su insignia. Se muestra **una sola vez**: el servidor anota que ya lo vio
  (`POST clasificacion/temporadas/<n>/visto/`), así que no vuelve ni reinstalando. Nunca tapa una sala: si
  llega cuando ya se entró a una, se muestra al volver al inicio.
- **La tabla final** de cada temporada que ya cerró se puede ver por páginas
  (`GET clasificacion/temporadas/<n>/`), con el puesto final de cada cuenta.

**En la app** (2026-11-30):

- **La cuenta regresiva**: "Temporada 3 · termina en 12 días" en Jugar, y "Termina en 12 días" bajo el título de
  la pestaña Clasificación (solo si la temporada tiene fecha). Son **días de calendario** en la hora del
  aparato: el último día dice "termina hoy" y el anterior "termina mañana" (antes se contaban bloques de 24 h
  y el último día decía "mañana"). El comando `fin_de_temporada` cuenta igual, en la hora de la máquina.
- **El marco**: `EmblemaDeRango(marco: liga)` pinta un aro del color de esa liga (el de Retador, con un hilo
  azul) alrededor del escudo, **sin cambiar el tamaño del emblema**. Se ve en la tabla, tu fila fija, Jugar,
  el podio, el perfil, los amigos y las tablas finales. El lector de pantalla dice "marco de Oro".
- **La insignia** ("T2 · Oro", una píldora con un punto del color de la liga) sale en el perfil, en una fila
  de hasta tres con un "+N" si sobran.
- **La tabla final**: al tocar el título de la pestaña Clasificación ("Temporada 3 ▾") se abre la lista de
  temporadas (la actual y las que ya terminaron, con cuántos se clasificaron); al elegir una ya terminada, la
  pestaña muestra su tabla final por páginas (el puesto con que terminó cada uno, con el marco de su insignia) y
  tu puesto final fijo abajo si jugaste; "La actual" vuelve. Sin buscar ni actualizar.
- **El resumen** (`resumen_de_temporada.dart`): al abrir el inicio en línea, la app pide `yo`; si trae
  `resumen_pendiente`, abre un diálogo con tu emblema (con su "¡ding!" y su marco), "La temporada 2 terminó",
  "Quedaste Oro II · 17.º de 140" (o "No llegaste a clasificarte"), la insignia y "Tu emblema lleva el marco de
  Oro hasta que cierre la próxima temporada". Al cerrarlo avisa al servidor (`visto`), y no vuelve. Si el
  servidor no contesta no molesta; tampoco se muestra encima de una partida encontrada por aceptar.

## Partidas anuladas

Como el *remake* del LoL: si la partida termina **por abandono antes de la ronda 3**
(`ultimo_jugador` o `todos_se_fueron`), **quien se fue pierde LP igual** (como último) y **a los
que se quedaron no se les toca nada** (queda su participación con cambio 0). Así nadie le regala
LP a otro rindiéndose apenas empieza. En la tarjeta del resultado: "Partida anulada: alguien se
fue al empezar" para quien se quedó, y "Te fuiste al empezar la partida" con su −LP para quien
se fue. El historial del perfil las marca.

El código está en `Brilliant-servidor/clasificacion/` (`ligas.py`, Python puro y probado
aparte; `rating.py`; `guardado.py`; `views.py`).

## Cómo llega una partida a la base

El dominio de las salas (`salas/dominio.py`) sigue siendo Python puro, sin base y bajo un
cerrojo. Al terminar una partida que cuenta, `Salas._terminar` deja un `ResumenDePartida` en
una cola (`retirar_resumenes`). Las vistas de `/salas/` lo guardan al contestar, **ya sin el
cerrojo** (`finalize_response`). Si guardar falla, se anota en el registro de errores y el
pedido responde igual. Como el tiempo de una sala solo corre cuando alguien le pregunta, una
partida abandonada se guarda recién cuando alguien pregunta o crea una sala.

**La vista de la sala no cambió:** la paridad con el motor de la app (`test_paridad_con_la_app.py`)
compara la vista entera, y la privacidad fija las claves del resultado. Por eso el rating va
por rutas aparte.

Los modelos: `PartidaClasificatoria`, `Participacion` (puesto, puntos, rango antes y después,
cambio de LP) y `Clasificacion` (una por cuenta: `mu`, `sigma`, división, LP, partidas,
victorias, clasificación, colchón, mejor liga). **Si se borra una cuenta**, su `Clasificacion`
se borra y sus participaciones quedan con el nombre y sin usuario: los demás conservan su
historial.

## La API (`/clasificacion/`, todo pide sesión)

| Ruta | Qué devuelve |
|---|---|
| `GET clasificacion/` | La tabla **por páginas** (`desde`, `cuantos`, `liga`, `buscar`, `con_clasificandose`): el total, cuántos hay en cada liga, los clasificados en orden con su puesto de toda la tabla, quiénes siguen en clasificación, y **`yo`**: mi puesto y mi rango aunque no salga en la página |
| `GET clasificacion/yo/` | La temporada (con su fecha de fin), mi rango y mis estadísticas, mi puesto, el marco, mis insignias y el resumen de fin de temporada pendiente |
| `GET clasificacion/jugadores/<usuario>/` | El perfil: rango, puesto, marco, insignias, mejor liga, estadísticas, las últimas 20 partidas y las temporadas pasadas (con su puesto y su insignia) |
| `GET clasificacion/jugadores/<usuario>/partidas/` | Su historial por páginas, con el total |
| `GET clasificacion/partidas/<código>/` | Cómo me fue en esa partida: puesto, cambio de LP (**el que se aplicó**), la `proteccion` (colchón o suelo), el `movimiento` y rango antes y después, y los demás participantes |
| `GET clasificacion/detalle/<id>/` | Una partida guardada con todos los que la jugaron y su cambio de LP |
| `GET clasificacion/temporadas/` · `…/<n>/` · `POST …/<n>/visto/` | Las temporadas que cerraron, la tabla final de una, y avisar que vi el resumen |

**El cambio de LP que se muestra es el que se aplicó** (desde el 2026-11-30): antes la tarjeta decía "−12 LP" aunque el colchón (las 3
partidas sin bajar después de subir) o el suelo de Bronce V te dejaran en 0. Ahora, con la protección,
solo se pierden los LP que se tenían, y la partida dice qué la frenó.

Es **el primer listado público de nombres de usuario** del servidor: antes no había forma de
ver las cuentas de otros (ver [[Servidor de cuentas]]). Pide sesión, como todo.

## En la app (solo en línea)

- **El inicio en línea** (`vista_inicio_en_linea.dart`) muestra tu rango, tu última partida y
  el podio, y tiene la opción **"Clasificación"**. Ver [[Buscar partida#El inicio en línea]].
- **La pestaña "Clasificación"** (`pantalla_clasificacion.dart`, 2026-11-30): una hoja que **no se
  desplaza**. Arriba, la temporada (y cuánto falta para que termine, si tiene fecha), **buscar
  jugador** y actualizar; debajo, **la tabla por páginas que caben** ("◀ 2 de 9 ▶", o deslizando el
  dedo), con una fila por jugador: el puesto **de toda la tabla**, su emblema, su nombre, "Oro II ·
  45 LP", su % de victorias y sus partidas. Al final de la lista, los que **siguen en su
  clasificación** (sin puesto, con su "3 de 5"). **Fija abajo, tu fila**: tu puesto y tu rango (aunque
  estés en la página 40), o "En clasificación · 3 de 5", o "Juega 5 partidas en línea para
  clasificarte"; con un botón para **ir a mi página**. La tabla se pide por trozos de 50 (solo lo que
  se ve). **Buscar** abre un campo en la cabecera: espera a que dejes de escribir y trae los
  jugadores cuyo nombre contiene ese texto, con su puesto real (también los que siguen
  clasificándose). Al tocar a uno se abre su perfil. Sin conexión lo dice y deja "Intentar de nuevo".
  (Antes decía "Todavía no tienes rango" a quien estaba fuera de los 200 primeros: ya no.)
- **`PantallaPerfilDeJugador`** (2026-11-30: una hoja que no se desplaza): arriba el emblema (72), el
  nombre, el rango, la barra de LP (de 0 a 100) y su **puesto en la tabla**; las cifras (partidas,
  victorias y % ganadas); y "Temporada 3 · Mejor liga: Oro I". Debajo, dos fichas, **Partidas** y
  **Temporadas** (la segunda solo si tiene temporadas pasadas), y la **lista por páginas** de lo que se
  eligió. Las partidas: la fecha, el puesto ("1.º de 4"), el mapa, si se rindió o fue anulada y **+18 LP**
  o **−12 LP** (el que se aplicó; "Clasificación" mientras se clasifica). Vienen las últimas 20 con el
  perfil y las demás se piden al servidor por páginas. **Al tocar una partida** se abre el **detalle**
  (`hoja_de_la_partida.dart`): quién jugó, el puesto, los puntos y los LP de cada uno, con una nota si
  subió, bajó o lo protegió el colchón; "Cuenta borrada" si ya no existe, y al tocar a otro se abre su
  perfil. Las temporadas pasadas: T1, T2… con el rango en que terminó, sus partidas y victorias y su mejor
  liga. "Mi cuenta" suma **"Ver mi perfil"**.
- **El emblema** (`EmblemaDeRango`) es un escudo dibujado, del color de su liga, con el número
  de su división; una estrella en Maestro y un trofeo en Retador; gris con "?" en clasificación.
  Está dibujado aquí: no son las imágenes de Riot. Colores: Bronce cobre, Plata gris azulado,
  Oro amarillo de ficha, Platino verde agua, Diamante celeste, Maestro morado, Retador dorado
  con borde azul.
- **La pestaña "Ligas"** (`pantalla_ligas.dart`; 2026-11-25, rehecha el 2026-11-30): una **escalera
  de ocho filas que cabe en la pantalla**, de Retador a Bronce y "En clasificación". Cada fila lleva
  el emblema de la liga (su división I, la estrella o el trofeo), su nombre y **cuántos jugadores
  tiene según el servidor** (de toda la tabla, no de los 200 primeros; "Nadie todavía" si está
  vacía). **Tu liga lleva la marca "tú"**. Las filas miden lo que reparte el alto que sobra (de 40 a
  56 dp). Arriba, la temporada y cuántos clasificados hay, y el ícono **"¿Cómo funcionan los
  rangos?"** (la hoja con las divisiones, los LP, la clasificación, las temporadas y qué partidas
  cuentan). **Al tocar una liga** se abre una hoja con sus jugadores **por páginas** (se piden al
  servidor con `liga=`, por trozos de 50), con su división y sus LP; tu fila queda fija abajo si
  estás en esa liga, y tocar a uno abre su perfil. "En clasificación" abre la lista de quienes
  siguen clasificándose, con sus cinco marcas ("3 de 5"). (Antes cada liga se abría ahí mismo y la
  pantalla se desplazaba; los conteos salían de las 200 primeras filas.)
- **El perfil** suma la temporada, **"Temporadas pasadas"** (T1, T2…: el rango en que terminó, sus
  partidas y victorias y su mejor liga; "Sin clasificar" si no terminó sus 5) y marca las partidas
  anuladas en el historial.
- **El cliente** (`lib/clasificacion/cliente_clasificacion.dart`) sigue el patrón de
  `ClienteSalasHttp`: una interfaz (`ClienteClasificacion`), la HTTP sobre `ClienteCuentas` y
  el token de la sesión, y una respuesta con otra forma es una "respuesta rara".

## La tarjeta "Clasificatoria" del resultado (2026-11-24)

Al terminar una partida **de la cola**, el resultado suma una tarjeta con lo que le pasó a
tu rango (`tarjeta_clasificatoria.dart`):

- **"+18 LP"** o **"−12 LP"** y en qué rango quedaste ("Oro II · 45 LP");
- **"¡Subiste a Oro I!"** o **"Bajaste a Plata I"** si cambiaste de división;
- **"Partida de clasificación 3 de 5"**, y con la quinta, la liga en que entraste.

**Es una escena corta** (desde el 2026-11-30), que empieza cuando ya se cerró el iris del final y
llegaron los datos (con "Quitar animaciones" se ve directo cómo quedó):

- **Normal**: el "+18 LP" entra con rebote de goma y la barra de LP (con su "27 / 100") se llena o se
  vacía de donde estaba a donde quedó; al final aparece **"154.º del servidor"** (de `GET clasificacion/yo/`;
  si no llega, no se muestra).
- **Subir de división**: la barra llega a 100, el emblema viejo se achica y entra el nuevo **con su
  "¡ding!"**; la barra vuelve a empezar en la división nueva.
- **Bajar**: la barra se vacía, el emblema tiembla y cae unos puntos, y la barra se vuelve a llenar hasta
  donde cae (75). Sin "¡ding!".
- **Colchón o Bronce V**: el cambio es el que se aplicó ("−5 LP", no los 12 que tocaban) y una ficha dice
  "Colchón: no bajas de división" o "No se baja de Bronce V".
- En **Maestro y Retador** no hay barra (los LP no tienen tope): solo el número. Las partidas de
  clasificación no tienen barra: dicen cuántas lleva. Una partida anulada no tiene escena.

El resultado entero es una hoja sin desplazar: el cartel en una fila, la escena, y el **ranking por
páginas** (cada fila con su tablero chico de 44, al tocarla se ve en grande), con "Jugar otra vez" y
"Salir" fijos abajo.

Se pide `clasificacion/partidas/<código>/`. El servidor guarda la partida al contestar el
pedido que la termina, así que a veces todavía no está: se reintenta (4 intentos en total, con unos
segundos entre cada uno), y si nunca aparece la tarjeta se va sin estorbar y el resultado se ve
igual. `PantallaInicioEnLinea` recuerda el código de la sala que armó la cola
(`SalidaDelMultijugador.codigoDeCola`): **solo esa partida** lleva la tarjeta. En una sala con
código sale "Partida amistosa: las salas con código no cuentan para tu rango"; contra bots y en
la WiFi, nada, porque no le hablan al servidor.

## La revisión del 2026-11-25

Con el diseño en la mano: se **mantienen** OpenSkill, la escalera de 25 divisiones más Maestro y
Retador, las 5 de clasificación con tope en Platino I, los LP por puesto con el ajuste por MMR,
el colchón y que quien se va cuente como último. Lo que **cambió**: las temporadas (antes no
había), la pérdida por inactividad **se descartó** (Retador pide actividad), la cola reemplaza a
"toda sala cuenta" (y con eso quedaron resueltos "salas amistosas o clasificatorias", "el
anfitrión se fue" y "un mínimo de jugadores"), y las partidas anuladas cierran el hueco de
regalar LP rindiéndose al empezar.

## Lo que queda por decidir

- Cómo evitar los acuerdos entre jugadores: la cola ya no deja elegir rival, pero dos amigos
  que buscan a la vez pueden caer juntos.
- Elegir entre duelo y todos contra todos (hoy la cola decide el tamaño).
- Una temporada que se cierre sola por fecha (hoy es a mano).

## Pruebas

- **Servidor** (`clasificacion/tests/`, 78; las temporadas, las anuladas y el comando
  `limpiar_pruebas` suman 25): las ligas y los LP (puntos por puesto con 2 a 6
  y con empates, el ajuste por MMR, subir, bajar, el colchón, Maestro y Retador), el rating
  (clasificación, quien se fue cuenta como último, cuentas borradas) y **una simulación de 250
  partidas con jugadores de habilidad fija** que deja la tabla en el orden real, y la API.
  Y `salas/tests/test_resumenes.py`: el resumen de cada partida, una sola vez.
- **App:** el cliente y los modelos (`test/clasificacion/`), el emblema, y las pantallas con un
  cliente falso (`ClasificacionFalsa`), en los 5 tamaños, incluidas las ligas
  (`ligas_test.dart`) y el perfil con temporadas. La tarjeta del resultado: sube,
  baja, clasificación, el reintento y que fuera del inicio en línea no aparece
  (`resultado/clasificatoria_test.dart`).
- **Contra el servidor de verdad** (`multijugador/contra_el_servidor_test.dart`): cuatro cuentas
  buscan partida, aceptan, juegan una entera y después piden la partida, su perfil y la tabla; y
  una sala con código no deja nada. Las cuentas `prueba_*` se limpian con `manage.py
  limpiar_pruebas` (lo corre `tool/probar_todo.sh` antes y después).
