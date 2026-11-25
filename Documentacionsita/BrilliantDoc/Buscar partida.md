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

## Pruebas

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
