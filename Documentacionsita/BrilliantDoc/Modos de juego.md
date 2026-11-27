# Modos de juego

La app tiene dos modos: **Sin conexión** (casual) y **En línea** (competitivo). Se separan
porque a futuro el servidor dará ELO, puntos de clasificación e historial, y eso solo puede
salir de partidas que el servidor vio y validó. Construido el 2026-11-20.

Ver también: [[Cuentas en la app]] · [[Multijugador]] · [[Contra bots]] · [[Multijugador en LAN]] · [[Arquitectura general]]

## La tabla

| | Sin conexión | En línea |
|---|---|---|
| Quién eres | un nombre, sin contraseña | tu cuenta |
| Cómo se entra | sin servidor, o con "Jugar sin conexión" | con un servidor disponible, iniciando sesión |
| Qué se juega | contra bots y en esta WiFi | las salas del servidor |
| Dónde corren las reglas | en el celular | en el servidor |
| Qué queda registrado | nada, nunca | hoy nada; a futuro, ELO, historial y clasificación |

En el código, `ModoDeJuego` (`lib/cuenta/modo_de_juego.dart`) y las etapas `conSesion`
(en línea) y `sinConexion` del `SesionBloc`. Las salas sin conexión las juega el
`MotorDeSalas`, un port del de servidor que da lo mismo (ver
[[Multijugador#Las salas en el celular (2026-11-20)]]).

## La garantía para lo competitivo

**El código de sin conexión nunca le habla al servidor.** Solo lo que valida el servidor
puede contar: contra bots y en la WiFi, la sala corre en un celular (en la WiFi, el de
uno de los jugadores), y el servidor no puede comprobar nada de lo que pasó ahí. Por eso
no están en línea. En sin conexión, ni siquiera se busca el servidor solo cada tanto:
solo en "Entrar" y en "Tu nombre".

## Cómo se entra, sin saltos

"Entrar" es una sola tarjeta con dos caras ([[Cuentas en la app#Los dos modos (2026-11-20)]]):

- **En línea**: usuario y contraseña, "Entrar", crear la cuenta y, discreto, "Jugar sin
  conexión".
- **Sin conexión**: solo el usuario y "Jugar sin conexión"; si aparece un servidor, el
  enlace "Iniciar sesión".

La cara la decide el servidor, pero sin saltos:

- el campo "Usuario" es el mismo en las dos: no se mueve ni pierde lo escrito o el foco;
- solo cambia con un resultado firme ("Servidor disponible" o "Sin servidor"); "Buscando…"
  nunca la cambia, y mientras tanto se ve la del último modo con que se entró;
- nunca a mitad de algo: con la contraseña escrita o un pedido en camino, no pasa a sin
  conexión (el botón "Entrar" se apaga y el enlace "Jugar sin conexión" ya está);
- si el jugador eligió una cara con su enlace, se respeta mientras siga en la pantalla;
- lo que cambia entra y sale plegándose con un fundido, y sin animación si el sistema
  tiene "Quitar animaciones".

Para que no salte, también se arregló el indicador: **la revisión automática cada 10 s ya
no pasa por "Buscando…"** si ya estaba "Sin servidor" (se vio en el emulador el
2026-11-19: alternaba cada pocos segundos).

## Después de entrar

- **Sin conexión**: el inicio (`PantallaInicioSinConexion`) pregunta "¿Cómo quieres
  jugar?" y ofrece dos opciones: [[Contra bots]] y "En esta WiFi" ([[Multijugador en
  LAN]]; en la web no). Abajo, "Las partidas sin conexión no se guardan.". El ícono de
  persona abre **"Tu nombre"**: cambiar el nombre, el indicador del servidor e "Iniciar
  sesión", que vuelve a "Entrar" en la cara de la cuenta.
- **Jugar solo se quitó el 2026-11-21**: no es una forma de jugar. Para practicar está
  "Contra bots" con un bot.
- **En línea**: el inicio es **el multijugador**, sin flecha atrás y con "Mi cuenta" arriba.
  Desde el 2026-11-26 tiene **una barra de abajo** con cinco pestañas ([[Buscar partida#El inicio en
  línea, con barra de abajo (2026-11-26)]]): **Clasificación · Ligas · JUGAR (al centro) · Sala ·
  Amigos**. Jugar trae tu rango, "Buscar partida", tu última partida y el podio; Sala, crear una sala
  o entrar con el código en casillas. Dentro de una sala no hay barra, la flecha sale de ella
  (preguntando si hace falta) y vuelve al inicio, a la pestaña donde estabas. El historial de cada jugador está en su perfil ([[Clasificación y ELO]]).

## Cambiar de modo lo decide el jugador

- **Con la cuenta y el servidor caído, se sigue en línea**: nada cambia solo. En el
  inicio en línea, si el servidor no contesta, aparece el enlace "Jugar sin conexión"; y
  en "Mi cuenta" está siempre.
- **Pasar a sin conexión cierra la sesión de la cuenta** y entra con el mismo nombre. Una
  cuenta tiene una sola sesión activa, y un token guardado que nadie usa vence igual a los
  5 minutos. Sin servidor, el cierre queda pendiente y se manda después.
- Un nombre sin conexión puede ser igual al de una cuenta: no importa, porque nada se
  registra. En línea, el nombre siempre es una cuenta.

## Lo competitivo (2026-11-24)

Ya existe: el servidor guarda cada partida terminada, le da a cada cuenta un rating
(OpenSkill) con rangos al estilo del LoL antiguo, y la app muestra la clasificación y el
perfil de cada jugador. Ver [[Clasificación y ELO]]. Solo cuentan las partidas que arma la cola del servidor.

- **Decidido:** rendirse o desconectarse cuenta como último lugar; **solo cuenta la partida
  que arma "Buscar partida"** (las salas con código son amistosas); las partidas que terminan
  por abandono antes de la ronda 3 se anulan; hay temporadas, que se cierran a mano. Ver
  [[Buscar partida]].
- **Por decidir:**
  - cómo evitar los acuerdos entre jugadores;
  - elegir entre duelo y todos contra todos.
- **Lo que ya ayuda:** una sola sesión activa por cuenta, y que el servidor tira los dados
  y valida todo.

## Pruebas

`test/ui/pantallas/cuenta/modos/` (la cara según el servidor, que no salta a mitad de
algo, entrar sin conexión, cambiar de modo), `test/cuenta/sesion_sin_conexion_test.dart`
y, en `servidor_cubit_test.dart`, que la revisión automática no parpadea y que sin
conexión no se reintenta sola. Ver [[Pruebas]].
