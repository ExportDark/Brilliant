# Pruebas

Cómo está probado el proyecto: qué cubre cada carpeta de `test/`, cómo están organizadas
las pruebas y qué se aprendió de ellas. 1063 tests, todos pasando, más 18 que hablan con el
servidor de verdad y solo corren si se piden (2026-11-20). El servidor tiene los suyos
(1113, ver abajo).

Ver también: [[Cómo trabajar en el proyecto]] · [[Estado del proyecto]] · [[Historial de cambios]]

## Correrlas

```bash
bash tool/probar_todo.sh                                   # todo: servidor, app y contra el servidor
C:\src\flutter\bin\flutter.bat test                       # todas las de la app
C:\src\flutter\bin\flutter.bat test test/juego             # solo una carpeta
C:\src\flutter\bin\flutter.bat test test/juego/partida/dados_iguales_test.dart
```

Si `flutter test` vuelve a fallar por el Application Control de Windows,
`dart analyze` sirve de respaldo. Ver [[Cómo trabajar en el proyecto]].

## Qué cubre cada carpeta

| Carpeta | Tests | Qué prueba |
|---|---|---|
| `test/modelo/` | 80 | `Posicion` (notación, vecinas), `Celda`, `Region`, `extraerValores`, `TipoRegion`, `Tablero` (layout del manual, anotar y vaciar casillas) y los 4 mapas |
| `test/reglas/` | 46 | Las funciones puras de cada restricción, las clases de cada color (con el gris y el naranja) y su `descripcion`. Algunos casos usan datos reales de la Partida 1 del manual |
| `test/juego/` | 130 | `PreparacionBloc`, `PartidaBloc`, `PartidaState`, `evaluarJugada` / `hayJugada`, las casillas exactas que se iluminan, y las partidas completas simuladas y el camino feliz en los 4 mapas |
| `test/cuenta/` | 164 (+4) | Las reglas del usuario y la contraseña, `ClienteCuentas` (cada pedido y cada error), `ServidorCubit` (revisar, buscar en la red, elegir, volver a revisar solo), `SesionBloc` (abrir, entrar, crear, salir, borrar, cuando el servidor se mudó, el latido y la sesión en otro aparato), leer la dirección que escribe el jugador y, si se pide, las pruebas contra el servidor de verdad |
| `test/multijugador/` | 171 (+14) | El motor de salas del celular (`motor/`), los bots (`bots/`) y la sala de la WiFi por HTTP en `localhost` (`lan/`); los modelos que manda el servidor, `ClienteSalas` (cada ruta y cada error, con `MockClient`), `SalaBloc` (preguntar cada segundo, reconectando, conexión perdida, sala que desapareció o que cerró el anfitrión, doble toque…) y el reloj que no depende de la hora del teléfono; y, si se pide, partidas contra el servidor de verdad |
| `test/ui/` | 463 | `CeldaWidget`, `TableroWidget`, `DadoWidget`, el tema, la elección de mapa, la pantalla de preparación y la de partida, las de cuenta (con la lista de servidores, el usuario recordado, los mensajes y los dos modos), contra bots, en esta WiFi, el indicador y el diálogo del servidor, las del multijugador, las pantallas en 5 tamaños, del celular chico al escritorio, y los caminos felices por la pantalla: la partida en los 4 mapas y las cuentas |
| `test/herramientas/` | 6 | Que los JSON que se copian al servidor (`tool/exportado/`) coincidan con lo que generaría el código de hoy, y que los casos de salas cubran los 4 mapas, cómo termina una partida y cada rechazo |
| `test/main/` | 3 | Que la app arranque en elegir el mapa sin conexión, en el inicio en línea con la sesión de la cuenta, y en "Entrar" sin ninguna |

## Cómo están organizadas

- **Un archivo de test por archivo de lógica**, con la misma estructura de carpetas que
  `lib/`. Por ejemplo, `lib/juego/partida_bloc.dart` se prueba en
  `test/juego/partida_bloc_test.dart`. Son los tests que se escribieron junto con cada
  pieza.
- **Las pruebas sueltas, una por archivo.** Todo test que se agrega después para cubrir un
  caso puntual vive en su propio archivo, dentro de una subcarpeta con el nombre de lo que
  prueba (`test/modelo/region/`, `test/juego/partida/`, `test/ui/pantallas/partida/`…). El
  nombre del archivo dice qué prueba. La lista completa está abajo.
- **Ayudantes compartidos**, en archivos que no terminan en `_test.dart` (así `flutter test`
  no los corre solos):
  - `test/juego/ayudantes.dart`: `pos('C1')`, `tableroPartida1()` (los valores iniciales de
    la Partida 1: C1=4, F2=1, B4=2, E4=5, C6=3, E7=6), `repartoDePrueba(mapa)` y
    `tableroPreparado(mapa)` (lo mismo en cualquier mapa), `llenoMenos('E5')`,
    `soloCabeElSeisEnE5()`, `dadoConCaras([4, 3])`, `partidaBloc()`, `evaluarEn()`, y
    `posiblesEn()` / `bloqueadasEn()` / `casillasDonde()`, que dan en notación las casillas
    que se iluminan. Para partidas enteras: `enviar()`, `jugarHastaElFinal()` (el jugador
    automático), `expectZonasCumplenSusReglas()` y `dadosConTodasLasCombinaciones()`.
  - `test/ui/pantallas/ayudantes_pantallas.dart`: `abrirApp()` (la app entera, con dados
    fijos), `abrirPreparacion()`, `abrirPartida()`,
    `tocar()`, `tirarYElegirAncla()`, `celdaEn()`, `celdasDibujadasDonde()` y los
    buscadores de botones, dados y casillas. Desde el 2026-11-18, `tocar()` toca como un
    dedo: lo apoya, dibuja un cuadro y recién entonces lo levanta, sin adelantar el reloj.
    `tester.tap` lo levanta sin dibujar nada en el medio, y así no se veía que los
    botones, al aplastarse, perdían el toque.
  - `test/ui/animacion/ayudantes_animacion.dart`: `conMovimientoReducido()`,
    `expectQuieto()` (no queda ningún cuadro pendiente) y, para los recorridos de
    pantalla, qué se está moviendo ahora: `irisPintando()`, `polvoEnElTablero()`,
    `casillaMovida()`, `escalaDelNumero()`, `alturaDelDado()` y `expectNadaSeMueve()`
    (ninguna pieza fuera de su lugar, ni iris, ni polvo, ni un botón aplastado).

## Las pruebas sueltas

Todas las rutas son dentro de `test/`.

### Modelo y reglas

| Archivo | Qué prueba |
|---|---|
| `modelo/region/con_casilla_test.dart` | `Region.conCasilla` anota solo esa casilla, conserva la región y no muta la original |
| `modelo/region/sin_casilla_test.dart` | `Region.sinCasilla` vacía solo esa casilla |
| `modelo/region/con_casilla_fuera_de_la_region_test.dart` | Una casilla que no es de la región no cambia nada |
| `modelo/celda/sin_valor_conserva_datos_test.dart` | `Celda.sinValor` vacía y conserva posición, color y si es inicial |
| `modelo/posicion/vecinas_dentro_del_tablero_test.dart` | En el tablero, las esquinas tienen 2 vecinas, los bordes 3 y el interior 4 |
| `reglas/descripcion/cada_regla_se_describe_test.dart` | Cada color se describe con el nombre de su regla del manual |
| `reglas/descripcion/no_dicen_cuantas_casillas_test.dart` | Ninguna descripción dice cuántas casillas tiene la zona, porque cambia según el mapa |

### Mapas

Los de `mapa_test.dart` se repiten en los 4 mapas. Ver [[Mapas]].

| Archivo | Qué prueba |
|---|---|
| `modelo/mapa_test.dart` | Los 4 niveles en orden; cada mapa se arma, tiene 49 casillas vacías, y cada color tiene las zonas y los tamaños de su tarjeta |
| `modelo/mapa/colores_coinciden_con_la_foto_test.dart` | El color de las 49 casillas de cada mapa coincide con una tabla escrita a mano en el test, leída de la foto |
| `modelo/mapa/iniciales_en_zonas_distintas_test.dart` | Las 6 iniciales de cada mapa son las de la estrellita de su tarjeta, cada una en una zona distinta |
| `modelo/tablero/acepta_como_inicial_test.dart` | `aceptaComoInicial`: en el Nivel 4, E1 solo acepta del 4 al 6 y B7 del 1 al 3; las demás iniciales, y las de los otros mapas, cualquier número |
| `modelo/mapa/nivel_1_es_el_mapa_de_siempre_test.dart` | El Nivel 1 arma exactamente el mismo tablero que tenía el juego antes de los mapas |
| `juego/validacion/naranja_fuera_de_rango_test.dart` | En el Nivel 4, la fila "4-6" (con el 4 de E1) rechaza un 2 en D1 y acepta un 5 |
| `juego/validacion/gris_lejano_bloquea_test.dart` | En el Nivel 3, el número de la inicial D4 bloquea otro distinto en G2: la zona gris está dispersa |

Las reglas nuevas tienen su archivo, como las demás: `reglas/regla_rango_test.dart`,
`reglas/regla_naranja_test.dart` y `reglas/regla_gris_test.dart`.

### Preparación

| Archivo | Qué prueba |
|---|---|
| `juego/preparacion/aleatorio_con_una_vacia_test.dart` | Si falta una sola casilla, Aleatorio pone justo el número que falta |
| `juego/preparacion/aleatorio_reproducible_test.dart` | Con la misma semilla, Aleatorio reparte exactamente igual |
| `juego/preparacion/naranja_solo_admite_su_rango_test.dart` | En el Nivel 4, E1 no acepta un 2 pero sí un 5, y B7 acepta un 2 (2 casos) |
| `juego/preparacion/aleatorio_respeta_los_rangos_test.dart` | En el Nivel 4, con 20 semillas, Aleatorio pone del 4 al 6 en E1 y del 1 al 3 en B7 |
| `juego/preparacion/aleatorio_sin_salida_revuelve_todo_test.dart` | Si el 4, el 5 y el 6 ya están usados con E1 vacía, Aleatorio revuelve todo y respeta los rangos |
| `juego/preparacion/asignar_tras_confirmar_test.dart` | Una vez confirmada, no acepta ni siquiera reasignar el mismo número |

### Partida (el bloc y su estado)

| Archivo | Qué prueba |
|---|---|
| `juego/partida/numero_recien_anotado_test.dart` | Un número recién anotado ya cuenta al buscar en el turno siguiente |
| `juego/partida/jugar_junto_al_numero_nuevo_test.dart` | Se puede jugar junto a ese número nuevo, aunque quede lejos de las iniciales |
| `juego/partida/iluminacion_crece_con_la_cadena_test.dart` | Con un 4 anotado en C2, sus vecinas se suman a las que se iluminan: {B1, D1, B2, C3}, y D2 apenas |
| `juego/partida/dados_iguales_test.dart` | Con 4 y 4, el dado ancla y el número a anotar son el mismo |
| `juego/partida/dado_ancla_sin_jugada_test.dart` | Elegir un dado ancla sin jugada no ilumina nada, y el otro dado sí |
| `juego/partida/ningun_numero_en_el_tablero_test.dart` | Si ningún dado sacó un número que esté en el tablero, no hay jugada |
| `juego/partida/tirar_tras_pasar_test.dart` | Después de pasar el turno se vuelve a tirar |
| `juego/partida/fin_tras_la_ultima_jugada_test.dart` | Al anotar la última jugada posible la partida termina y ya no deja tirar |
| `juego/partida/estado_sin_dado_ancla_test.dart` | Sin dado ancla elegido, el estado no evalúa ni resalta nada |
| `juego/partida/dado_por_defecto_test.dart` | El dado de la app saca caras del 1 al 6, y en 200 dados salen todas |
| `juego/partida/indice_negativo_test.dart` | Un índice de dado negativo se ignora |
| `juego/partida/posicion_fuera_del_tablero_test.dart` | Una posición fuera del tablero se ignora sin errores |

### Validación: qué casillas se iluminan

| Archivo | Qué prueba |
|---|---|
| `juego/validacion/seis_numeros_iniciales_test.dart` | Para cada uno de los 6 números iniciales, las casillas exactas que se iluminan mucho y poco (6 casos) |
| `juego/validacion/varias_casillas_con_el_numero_test.dart` | Con dos casillas que tienen el número, cuentan las vecinas de las dos |
| `juego/validacion/numero_en_la_esquina_test.dart` | Un número en la esquina solo tiene 2 vecinas donde jugar |
| `juego/validacion/ocupada_junto_al_numero_test.dart` | Una vecina ya ocupada no se ilumina |
| `juego/validacion/amarillo_bloquea_lejos_test.dart` | Un número amarillo bloquea a las otras casillas amarillas, aunque estén lejos |
| `juego/validacion/lejos_del_numero_gana_test.dart` | Si una casilla está lejos del número y además rompe la regla, se explica lo del número |
| `juego/validacion/ocupada_gana_test.dart` | Una casilla ocupada gana sobre todo lo demás |

### Interfaz

| Archivo | Qué prueba |
|---|---|
| `ui/animacion/curvas_cartoon_test.dart` | La goma empieza en 0, se pasa de 1 y termina exacto en 1; "en dos" se queda quieto dentro de cada cuadro de 1/12 s (3 casos) |
| `ui/animacion/el_tablero_festeja_test.dart` | Al anotar, el número aparece de golpe (por debajo de 1, después por encima) con polvo, y queda quieto; al dibujarse con números ya anotados no se mueve; la marcada sacude la cabeza; las que se encienden saltan en ola (la lejana, después); al llenarse una zona se menean solo sus casillas y solo esa vez; con movimiento reducido, nada (6 casos) |
| `ui/animacion/festejos_test.dart` | Los puntos nuevos se pasan de tamaño y vuelven, la pista se pasa un poco y se asienta (y la primera vez se dibuja donde está); la ficha del tiempo tiembla solo en los últimos 10 s; las fichas del logo caen una tras otra; la insignia entra rebotando con rayitas que se van; con movimiento reducido, nada (5 casos) |
| `ui/animacion/el_iris_cubre_toda_la_pantalla_test.dart` | A mitad del iris, la tinta tapa la pantalla entera, con la barra de arriba: el del final jugando solo (tras anotar el último número), y en línea el de empezar y el del final (2 casos; sin el arreglo empezaba debajo de la barra y terminaba donde terminaba el contenido) |
| `ui/animacion/tablero_de_otro_mapa_no_festeja_test.dart` | El Nivel 3 y el Nivel 4 tienen 8 zonas cada uno; si el tablero pasa a ser de otro mapa con números, no sale polvo ni aparece ningún número, y con los mismos números en otras zonas no se menea ninguna; en el mismo mapa, el número que llena una zona aparece con polvo y las otras casillas de la zona se menean (4 casos; sin el arreglo salía polvo y se meneaban D2 y B4) |
| `ui/animacion/inicio_y_vuelta_con_iris_test.dart` | La app entera: "Inicio" entra a la partida con el iris y después queda solo la partida; mientras el iris se cierra, un toque donde va a estar "Tirar dados" no tira nada; un doble toque en "Inicio" entra una sola vez (y atrás vuelve a elegir el mapa); salir de la partida vuelve a elegir el mapa con el iris al revés (4 casos; sin el arreglo, el toque a ciegas tiraba los dados) |
| `ui/animacion/partida_sola_animada_test.dart` | Un recorrido por la pantalla: la tirada salta, el ancla se elige con el dado en el aire, las casillas que se encienden dan su saltito, anotar suelta polvo una vez y el número aparece, y el turno siguiente vuelve a saltar sin mover el número de antes; tocar donde no se puede sacude la cabeza sin polvo ni número (2 casos) |
| `ui/animacion/fin_de_partida_con_iris_test.dart` | Con la última jugada, el iris se cierra sobre el trofeo (su centro, radio 52) y se vuelve a abrir; en 320×568, lleva el trofeo a la vista y se cierra sobre él; mientras el iris tapa, "Jugar otra vez" no responde, y abierto lleva a la preparación (hasta el 2026-11-18 se podía tocar a ciegas); una partida que se abre ya terminada no juega el iris (4 casos) |
| `ui/animacion/en_linea_animada_test.dart` | En línea: el iris al empezar sale después de esperar a los demás y directo desde el reparto, y no se repite con cada pregunta; los dados saltan con cada ronda nueva y no con cada pregunta ni cuando otro anota; mi jugada aceptada aparece con polvo una sola vez; al terminar, el iris se cierra sobre el trofeo del resultado; si el anfitrión cierra la sala, no hay iris (7 casos) |
| `ui/animacion/todo_sin_movimiento_test.dart` | Con "Quitar animaciones", mirando el cuadro siguiente a cada toque y uno un poco después: "Inicio" y salir sin iris; una partida sola entera, turno por turno, sin que nada se mueva; y en línea empezar, anotar, la ronda nueva con pocos segundos y el resultado (3 casos) |
| `ui/animacion/dos_jugadas_seguidas_test.dart` | Dos números antes de que se vaya el polvo del primero: los dos aparecen y el polvo sale entero con el segundo; el mismo tablero otra vez (otra respuesta igual) no vuelve a festejar (2 casos) |
| `ui/animacion/iris_test.dart` | "Inicio" entra con el iris (la pantalla nueva ya está aunque no se vea) y al terminar no queda tinta; con movimiento reducido no hay iris; al terminar, el iris se queda alrededor del trofeo (su centro, radio 52) y se vuelve a abrir; la apertura se juega al aparecer si se pide; sin disparador, nada (5 casos) |
| `ui/animacion/nada_se_mueve_solo_test.dart` | Después de abrir cada pantalla y dejar que se asiente, no queda ningún cuadro pendiente: iniciar sesión, elegir mapa, preparación, partida con los dados, lobby, partida en línea y resultado (5 casos) |
| `ui/animacion/la_tirada_salta_test.dart` | El dado salta, gira y cae quieto y derecho en su cara; durante el salto se lee "Dado: N" con la cara real y se puede tocar; salta cuando cambia la tirada y no si sigue la misma; el ancla brinca; con movimiento reducido, nada (5 casos) |
| `ui/animacion/un_toque_alcanza_test.dart` | Con el dedo apoyado varios cuadros, como un dedo de verdad: un botón que se aplasta responde a un solo toque (y otra vez después del rebote); "Entrar" entra; "Tirar dados" tira; un dado que está cayendo se elige de ancla (4 casos; sin el arreglo, los 4 perdían el toque) |
| `ui/animacion/pieza_que_se_aplasta_test.dart` | El botón se aplasta al apretarlo, al soltarlo se estira un instante y se asienta como era, y después no queda nada moviéndose; con movimiento reducido o deshabilitado, no se aplasta (3 casos) |
| `ui/animacion/boton_que_se_deshabilita_apretado_test.dart` | Si el botón se deshabilita con el dedo encima, al volver a habilitarse no queda hundido ni aplastado; y si se habilita antes de soltar, tampoco (2 casos; sin el arreglo quedaba aplastado en 0,08) |
| `ui/animacion/explicacion_sin_movimiento_test.dart` | La explicación aparece con un fundido; con movimiento reducido aparece y se va de una vez (2 casos) |
| `ui/widgets/tablero/casilla_tocable_es_un_solo_elemento_test.dart` | Para el lector de pantalla, una casilla tocable es un solo elemento con su número y la acción de tocar, y tocarla ahí llega a la casilla; una que no responde no se ofrece (2 casos; sin el arreglo el número no tenía la acción) |
| `ui/widgets/celda/aro_solo_en_iniciales_test.dart` | Solo las casillas iniciales llevan el aro tenue de 2 px, y no es negro |
| `ui/widgets/celda/numero_legible_sobre_cada_color_test.dart` | `tintaSobre`: el número va en tinta sobre los 7 colores de zona y en cartón sobre un fondo oscuro |
| `ui/widgets/tablero/sin_coordenadas_test.dart` | El tablero no muestra las letras A–G ni los números 1–7 |
| `ui/widgets/dado/puntos_segun_el_valor_test.dart` | Del 1 al 6, el dado tiene tantos puntos como su valor y se anuncia como "Dado: N" (6 casos) |
| `ui/pantallas/preparacion/seleccion_salta_a_la_siguiente_test.dart` | Al poner un número, la selección salta a la siguiente casilla vacía |
| `ui/pantallas/preparacion/tocar_casilla_inicial_la_selecciona_test.dart` | Tocar una casilla inicial la selecciona |
| `ui/pantallas/preparacion/solo_iniciales_tocables_test.dart` | En cada mapa, solo se pueden tocar sus 6 casillas iniciales (4 casos) |
| `ui/pantallas/preparacion/fichas_segun_el_rango_test.dart` | En el Nivel 4, con E1 seleccionada solo se pueden tocar el 4, el 5 y el 6; con B7, del 1 al 3; con C3, todas |
| `ui/pantallas/preparacion/aleatorio_en_el_nivel_4_test.dart` | En el Nivel 4, Aleatorio en la pantalla respeta los rangos naranjas |
| `ui/pantallas/preparacion/aleatorio_e_inicio_test.dart` | Aleatorio y luego Inicio arranca la partida con los 6 números |
| `ui/pantallas/partida/indicaciones_test.dart` | La indicación acompaña cada paso del turno |
| `ui/pantallas/partida/pasar_turno_reemplaza_tirar_test.dart` | Sin jugada, "Pasar turno" ocupa el lugar de "Tirar dados" |
| `ui/pantallas/partida/explicacion_se_borra_al_cambiar_de_dado_test.dart` | Al cambiar de dado ancla, la explicación anterior desaparece |
| `ui/pantallas/partida/casilla_ocupada_no_responde_test.dart` | Tocar una casilla ocupada no hace nada |
| `ui/pantallas/partida/tras_colocar_nada_iluminado_test.dart` | Al anotar se apaga toda la iluminación del turno |
| `ui/pantallas/partida/solo_el_numero_exacto_se_resalta_test.dart` | Solo se resalta el número exacto que sacó el dado ancla |
| `ui/pantallas/partida/pantalla_coincide_con_la_validacion_test.dart` | La pantalla ilumina exactamente lo que la validación acepta y rechaza |
| `ui/pantallas/partida/barra_de_progreso_test.dart` | La barra de progreso cuenta las casillas llenas: 6 de 49 al empezar, 7 de 49 tras una jugada |
| `ui/pantallas/pantalla_eleccion_de_mapa_test.dart` | La elección muestra los 4 mapas con su nombre y su miniatura de 49 casillas; las miniaturas son los mapas de verdad, con sus iniciales; tocar "Nivel 3" abre su preparación (3 casos), y el límite de intentos llega como "demasiados intentos" con sus segundos (4 casos en total) |
| `ui/pantallas/eleccion/flecha_atras_vuelve_a_elegir_test.dart` | Desde la preparación, la flecha de atrás vuelve a elegir el mapa |
| `ui/pantallas/partida/jugar_otra_vez_mismo_mapa_test.dart` | Al terminar el Nivel 4, "Jugar otra vez" prepara el Nivel 4 |
| `ui/pantallas/partida/explicacion_zona_naranja_test.dart` | Un 2 en D1, en la fila naranja "4-6", se explica como "Zona naranja — Solo del 4 al 6. Ya tiene: 4" |
| `ui/pantallas/partida/explicacion_zona_vacia_sin_ya_tiene_test.dart` | En un tablero armado a mano con la zona naranja vacía, el mensaje no dice "Ya tiene" |
| `ui/pantallas/partida/salir_pide_confirmacion_test.dart` | A mitad de partida, la flecha de atrás pregunta: "Seguir jugando" se queda y "Salir" vuelve a elegir el mapa |
| `ui/pantallas/partida/salir_al_terminar_sin_preguntar_test.dart` | Con la partida terminada, la flecha de atrás sale sin preguntar |
| `ui/pantallas/partida/fin_de_partida_y_jugar_otra_vez_test.dart` | Con el tablero lleno sale "¡Tablero completo!", y "Jugar otra vez" vuelve a la preparación |
| `main/arranca_en_eleccion_de_mapa_test.dart` | La app arranca en la pantalla para elegir el mapa (hasta el 2026-10-24, `arranca_en_preparacion_test`) |
| `ui/widgets/tablero/se_adapta_al_ancho_test.dart` | Las fichas miden 48 si caben y se achican si no: 42 con 336 px, 36 con 296 px |
| `ui/pantallas/reglas/boton_de_reglas_en_la_partida_test.dart` | En la partida, "Reglas" abre las reglas de cada color del mapa, y al cerrarlas la partida sigue igual |
| `ui/pantallas/reglas/boton_de_reglas_en_preparacion_y_en_linea_test.dart` | La preparación también tiene "Reglas"; en línea aparece en la partida, con el mapa de la sala, y no en el lobby (2 casos) |
| `ui/pantallas/reglas/cada_mapa_muestra_sus_colores_test.dart` | En cada mapa, cada color de zona sale una sola vez; en el Nivel 4, las dos naranjas con su rango; en línea, también cómo se ganan los puntos (6 casos) |
| `ui/pantallas/reglas/la_hoja_de_reglas_es_de_carton_test.dart` | La hoja de reglas es de cartón y no del verde de la mesa, para que la letra oscura se lea |
| `ui/pantallas/reglas/la_meta_en_las_reglas_test.dart` | En línea, la hoja de reglas dice la meta, también abierta desde la partida con la meta de la sala (2 casos) |
| `multijugador/rendirse_segun_lo_que_se_veia_test.dart` | Rendirse lleva el estado que se veía: salir del lobby con la partida ya empezada no rinde a nadie, y un "sí" con la partida terminada no manda nada; rendirse en la partida sale aunque los demás sigan, y también si el servidor lo rechaza; dos seguidos mandan uno (5 casos) |
| `ui/pantallas/multijugador/rendirse/rendirse_vuelve_a_elegir_mapa_test.dart` | Con 3 jugadores y sin ser anfitrión, rendirse vuelve a "Elige un mapa" (antes quedaba atrapado); con 2 también, sin el resultado; "Rendirme" no se manda dos veces; sin conexión y con la hoja de reglas abierta, igual vuelve (4 casos) |
| `ui/pantallas/multijugador/rendirse/la_flecha_y_el_lobby_test.dart` | La flecha pregunta lo mismo que "Rendirme", en la partida y en el reparto; quien se desconectó sale sin pregunta, con la flecha o con "Salir"; el anfitrión confirma al cerrar la sala (botón y flecha); el invitado sale de un toque (5 casos) |
| `multijugador/la_jugada_lleva_su_ronda_test.dart` | La jugada y "Pasar" tocados en la ronda 1 salen como de la ronda 1, aunque antes llegue una pregunta con la 2 (2 casos; sin el arreglo salían como de la 2) |
| `multijugador/mapa_o_casilla_desconocidos_test.dart` | Un mapa que la app no tiene, una casilla fuera del tablero o una jugada legal en una casilla que no existe se avisan como respuesta rara al leer la sala; una sala de verdad se lee bien (4 casos) |
| `ui/pantallas/multijugador/botones/mientras_va_un_pedido_test.dart` | Mientras va el pedido, las casillas, "Pasar turno" e "Inicio" del reparto en línea no responden: un doble toque manda un pedido (3 casos) |
| `ui/pantallas/multijugador/botones/detalles_de_los_botones_test.dart` | Un error de la sala se va al cambiar la ronda; "Crear sala" no pone el círculo en "Unirme"; copiar el código muestra una palomita y vuelve; un dado sin jugadas se ve apagado; el mapa ya elegido no manda nada; "Jugadores (n/6)" cuenta solo a los que siguen (6 casos) |
| `ui/animacion/el_iris_no_deja_tocar_a_ciegas_test.dart` | Al empezar en línea, un dado tocado con el iris tapando no se elige; abierto, sí |
| `cuenta/sesion_sin_pedidos_repetidos_test.dart` | Dos "Entrar" o dos "Crear cuenta" seguidos mandan uno; con el tiempo agotado, crear la cuenta o entrar no se repiten en otro servidor de la red; sin conexión, sí (5 casos; sin el arreglo se repetían) |
| `cuenta/sin_ruedita_eterna_test.dart` | Si el almacén no puede leer al abrir, pide entrar; si no puede guardar al entrar, avisa y "Entrar" vuelve; si "quién soy" contesta con otra forma, sigue con la sesión guardada (3 casos; antes quedaba esperando) |
| `cuenta/una_pagina_de_otro_programa_no_es_el_servidor_test.dart` | Un 400 en HTML no es el servidor; el 401 y el 429 en JSON de Brilliant sí (3 casos) |
| `ui/pantallas/cuenta/botones/botones_de_cuenta_test.dart` | Sin servidor, Enter no entra ni crea la cuenta; borrando la cuenta, el diálogo no se cierra y el error de la contraseña se ve; creando la cuenta, atrás no sale; si se creó y no se pudo entrar, vuelve a "Iniciar sesión" con el aviso y el usuario; deshabilitado, el indicador no dice "Toca…" (6 casos) |
| `cuenta/mensajes_de_cuenta_test.dart` | Cada mensaje de cuenta, corto: tiempo agotado; sin conexión (o con varios servidores) no se repite en un recuadro; la sesión cerrada siempre igual; cerrar sesión sin aviso (con o sin servidor); "Cuenta borrada."; "Cuenta creada. Ya puedes entrar."; demasiados intentos en s o min; un rechazo raro dice "El servidor tuvo un problema" (10 casos) |
| `multijugador/mensajes_de_sala_test.dart` | Lo que la pantalla ya muestra no se dice; una jugada rechazada dice por qué, corto; "Sin conexión. Intenta de nuevo."; un rechazo sin código (el de DRF) no se muestra tal cual; "La app no es compatible con este servidor" (5 casos) |
| `ui/pantallas/mensajes/un_mensaje_por_situacion_test.dart` | Sin servidor lo dice solo el indicador (y en la web, qué hacer); con varios, "Elige un servidor:"; el código vacío bajo el campo; "Se perdió la conexión."; "La sala ya no existe."; un motivo de fin desconocido no se muestra como código (7 casos) |
| `multijugador/respuesta_rara_test.dart` | Una sala con un campo de otro tipo, algo que no es JSON o un rechazo con el código de otro tipo se avisan como "respuesta rara"; y la sala no queda trabada: avisa y se puede volver a tocar (4 casos; sin el arreglo, la del bloc se quedaba esperando) |
| `multijugador/el_tablero_chico_se_lee_test.dart` | De cada jugador llegan sus casillas ocupadas y la de la última ronda; con un servidor viejo, ninguna (2 casos) |
| `multijugador/la_meta_se_lee_test.dart` | La sala trae la meta; con un servidor viejo que no la manda, queda en `null` (2 casos) |
| `ui/widgets/confirmacion/salir_en_rojo_y_arriba_test.dart` | "Salir" de la partida es rojo con letra clara y, en 320 px, va arriba de "Seguir jugando" y centrado. Al escribirla salió que "Tirar dados" se desbordaba 9 px en 320 px |
| `ui/pantallas/multijugador/resultado/el_cartel_del_resultado_test.dart` | El cartel del resultado es amarillo si ganaste, de cartón con el trofeo si ganó otro, y con una bandera si nadie ganó (3 casos) |
| `ui/pantallas/multijugador/partida/etiquetas_bajo_el_nombre_test.dart` | La línea bajo el nombre: "Tú", si se fue y los primeros puestos, en orden y con mayúscula al empezar, o nada (4 casos) |

### Tamaños de pantalla

Cada uno se repite en 5 tamaños, de `tamanosDePantalla` (en
`ayudantes_pantallas.dart`): celular chico 320×568, celular 360×640, celular grande
412×915, tablet 768×1024 y escritorio 1280×800, en píxeles lógicos.

| Archivo | Qué prueba |
|---|---|
| `ui/pantallas/tamanos/eleccion_sin_desbordes_test.dart` | La elección de mapa se abre sin desbordarse y las 4 tarjetas caben a lo ancho |
| `ui/pantallas/tamanos/preparacion_sin_desbordes_test.dart` | La preparación se abre sin desbordarse |
| `ui/pantallas/tamanos/partida_sin_desbordes_test.dart` | La partida no se desborda ni en su estado más alto: con dados, dado ancla y explicación |
| `ui/pantallas/tamanos/tablero_entero_a_lo_ancho_test.dart` | Las 49 casillas caben a lo ancho de la pantalla, en los 4 mapas (20 casos) |
| `ui/pantallas/tamanos/turno_jugable_en_cada_tamano_test.dart` | Se puede jugar un turno entero, haciendo scroll si los botones quedan abajo |
| `ui/pantallas/tamanos/a_mitad_de_animacion_test.dart` | Solo en celular chico y escritorio: cada 50 ms de cada animación, nada se desborda, jugando solo (la tirada, las casillas que se encienden, el polvo y el iris del final) y en línea (el iris al empezar, los dados de la ronda nueva con el tiempo temblando y el iris del resultado) (4 casos) |

Se comprobó que detectan el problema de verdad: con el tablero fijo de 48 px, los 8 casos
de celular fallan ("A RenderFlex overflowed by 32 pixels" a 360 de ancho y por 72 a 320),
y con el tablero adaptable pasan todos. Ver [[Versión Android]].

Tres de estos archivos se llamaban antes `ancla_recien_anotada_test.dart`,
`jugar_junto_al_ancla_nueva_test.dart` y `lejos_del_ancla_gana_test.dart`. Se renombraron el
2026-10-09, cuando el ancla pasó a ser solo un dado.

Otros cuatro cambiaron con el rediseño del 2026-10-18, porque probaban cosas que ya no
se ven. Ver [[Interfaz del tablero]].

| Antes | Ahora | Por qué |
|---|---|---|
| `celda/borde_grueso_solo_iniciales_test` | `celda/aro_solo_en_iniciales_test` | Ya no hay cuadrícula negra: las iniciales llevan un aro tenue de su color |
| `celda/numero_negro_en_seleccionada_test` | `celda/numero_legible_sobre_cada_color_test` | El color del número depende del fondo |
| `tablero/etiquetas_de_notacion_test` | `tablero/sin_coordenadas_test` | Al jugador ya no se le muestran coordenadas |
| `preparacion/chip_selecciona_casilla_test` | `preparacion/tocar_casilla_inicial_la_selecciona_test` | Se quitaron las chips del resumen |

También se actualizaron a propósito los tests que leían textos o formas que cambiaron:
los mensajes sin "C2 ·", los dados como `DadoWidget(valor)`, las acciones de la
preparación como botones de texto, y `celda_widget_test`, que ahora prueba la ficha
redondeada, el orden de iluminación y el aro blanco con brillo de las encendidas. Como la
casilla anima su color, esos tests esperan a que termine la transición
(`pumpAndSettle`) antes de mirarlo.

## Los dados en las pruebas

`PartidaBloc` y `PantallaPartida` reciben `tirarDado`, una función que devuelve la cara
del dado. En las pruebas se le pasa una secuencia fija (`dadoConCaras([4, 3])`) para saber
exactamente qué sale, y así probar casos como "no hay jugada" sin depender de la suerte.
Lo mismo con `PreparacionBloc`, que recibe un `Random` con semilla para el botón
Aleatorio. Ver [[Turnos y jugadas]].

El dado de verdad (sin `tirarDado`) también tiene su prueba: `dado_por_defecto_test`
comprueba que saque caras del 1 al 6 y que salgan todas.

## Partidas completas simuladas

`test/juego/partida_completa_test.dart` juega **10 partidas enteras en cada uno de los 4
mapas** con el `PartidaBloc`, cada una con una semilla fija (1 a 10), así que si alguna
falla se puede repetir exactamente igual. En cada partida:

1. La preparación es una permutación al azar del 1 al 6 en la que cada número cabe en su
   casilla (en el Nivel 4, E1 lleva del 4 al 6 y B7 del 1 al 3).
2. Un jugador automático tira, elige como ancla el dado que tenga jugada, anota en la
   primera casilla válida, y pasa el turno cuando no hay jugada.
3. Al final se comprueba que la partida **terminó** (antes de 2000 turnos, para detectar
   un ciclo infinito de pasar turno), que **cada jugada fue aceptada** y que **ninguna
   zona rompe su regla de color**.

Las 40 corren en unos 3 segundos. Con el Nivel 1, las semillas dan exactamente las mismas
partidas que antes de que hubiera mapas.

> [!info] Lo que mostraron: la partida siempre llena el tablero
> Las 10 partidas del Nivel 1 terminaron con **49 de 49 casillas**, en 58 a 104 turnos, y
> lo mismo pasa en los otros tres mapas (ver [[Mapas]]). No es casualidad: con las reglas actuales ninguna zona se queda sin salida (a la roja siempre
> le falta un número de la corrida, la morada ya eligió sus dos números, la azul repite
> el suyo) y toda casilla vacía tarde o temprano queda junto a una llena. Por eso contar
> casillas llenas no distinguiría a nadie. Ver [[Puntuación]].

## Camino feliz: una partida entera

`test/juego/camino_feliz/partida_entera_test.dart` es el **happy path** del juego: una
partida en la que todo sale bien, de punta a punta, sin pantalla, **en cada uno de los 4
mapas**. Es el único unit test que encadena los dos blocs:

1. **Preparación.** `PreparacionBloc` reparte el `repartoDePrueba` del mapa en sus
   casillas iniciales, en orden, y se confirma: los números de la Partida 1 (4, 1, 2,
   5, 3, 6), salvo en el Nivel 4, donde se cambian de lugar el 3 y el 6 para que B7, en
   la zona "1-3", lleve un 3.
2. **Paso a la partida.** El tablero se arma igual que al oprimir Inicio:
   `Tablero.desdeMapa(mapa).conValores(preparacion.state.valores)`.
3. **Partida.** `PartidaBloc` con dados **sin azar** que recorren las 36 combinaciones de
   dos dados en orden, (1,1), (1,2), …, (6,6), y vuelven a empezar
   (`dadosConTodasLasCombinaciones()`). Como el dado ancla puede ser cualquiera de los
   dos, toda jugada que haga falta sale a más tardar en 36 turnos, así que la partida
   siempre avanza. El jugador automático es `jugarHastaElFinal()`.
4. **Final.** Termina con **las 49 casillas llenas**, los 6 iniciales en su lugar, y
   cada zona cumpliendo las reglas de las tarjetas:
   - las rojas y la amarilla, sin repetir;
   - cada azul y cada gris, con un solo número;
   - cada morada, con dos números como máximo;
   - cada naranja, solo con números de su rango.

Como no hay azar, cada mapa juega siempre la misma partida, con 43 números anotados:

| Mapa | Turnos | Pasados |
|---|---|---|
| Nivel 1 | 73 | 30 |
| Nivel 2 | 73 | 30 |
| Nivel 3 | 51 | 8 |
| Nivel 4 | 52 | 9 |

> [!tip] Las reglas del final se revisan a mano
> El final no usa las clases de reglas del código para juzgarse: revisa cada color con su
> regla escrita directo en el test. Se comprobó rompiendo el código a propósito. Si la
> regla de "todos diferentes" dejara pasar repetidos, este test falla ("la zona #1
> (amarillo) con [1, 2, 3, 1, 2]: no puede repetir"); una verificación que usara la
> misma regla rota no lo notaría. Si la preparación entregara mal los números, también
> falla. Y si la regla naranja aceptara cualquier número, falla el Nivel 4 ("la zona #7
> (naranja) con [5, 6, 6, 1, 1, 5, 6]: solo números de {4, 5, 6}").

### El mismo camino, tocando la pantalla

`test/ui/camino_feliz/partida_entera_por_la_pantalla_test.dart` es el happy path como
**widget test**, uno por mapa: juega la partida tocando la app como una persona, sin
mandarle nada a los blocs.

1. Abre la app entera (`BrilliantApp`, con `abrirApp()`), con los mismos dados sin azar,
   y toca la tarjeta del mapa.
2. En la preparación toca cada casilla con aro y su número (el `repartoDePrueba`), y
   comprueba que cada número aparece en el tablero y que Inicio se habilita.
3. Toca **Inicio** y juega turno por turno. Toca **Tirar dados**. Si aparece **Pasar
   turno**, lo toca. Si no, toca el primer dado como ancla y, si no se enciende ninguna
   casilla, el segundo. Después toca la primera casilla encendida y comprueba que ahí
   quedó el número del otro dado, que el turno avanza y que la barra cuenta una casilla
   más.
4. Al final ve "¡Tablero completo!", "49 de 49 casillas" y en cuántos turnos se jugó,
   los 6 iniciales en su lugar, y ninguna zona rompiendo su regla.
5. Toca **Jugar otra vez** y vuelve a una preparación vacía **del mismo mapa**.

Por la pantalla, cada mapa dura distinto que en el unit test:

| Mapa | Por la pantalla | En el unit test |
|---|---|---|
| Nivel 1 | 56 turnos (13 pasados) | 73 |
| Nivel 2 | 55 turnos (12 pasados) | 73 |
| Nivel 3 | 49 turnos (6 pasados) | 51 |
| Nivel 4 | 55 turnos (12 pasados) | 52 |

Es porque eligen otra casilla: este toma la primera encendida en el orden en que se lee
el tablero, y el jugador del unit test la primera de `tablero.celdas`, que va zona por
zona. Son partidas distintas, y todas llenan el tablero. Cada mapa corre en unos 9
segundos, así que la suite entera tarda unos 50.

Para que los dados lleguen fijos desde el arranque, `BrilliantApp`,
`PantallaEleccionDeMapa` y `PantallaPreparacion` reciben un `tirarDado` opcional que
pasan a la partida, igual que `PantallaPartida`. En la app no se pasa, y los dados salen al azar.

> [!tip] Se comprobó que detecta errores de la pantalla
> Si la pantalla encendiera también las casillas que rompen la regla de su zona, el test
> falla en el turno 4 ("en E2 tenía que quedar el 4"): toca una casilla encendida y el
> bloc no la acepta. El unit test no lo notaría, porque no mira la pantalla.

## Las cuentas

Los tests de la app no hablan con el servidor de verdad: usan `ServidorFalso`
(`test/cuenta/ayudantes_cuenta.dart`), un servidor en memoria que contesta como el de
verdad, con las mismas rutas, los mismos códigos y los mismos mensajes en español. Los
tests que abren la app entera (`abrirApp`) entran con una sesión de la cuenta "ana" ya
guardada, y llegan al inicio en línea (el multijugador). Los de Jugar solo abren con
`sinConexion: true`: "ana" entró sin conexión y la app arranca en "Elige un mapa"
(desde el 2026-11-20, ver [[Modos de juego]]).

Para que la app revise el servidor en medio de una prueba está `revisarElServidor`: el
`Future` de `revisar()` no se espera directo, porque los relojes de la prueba solo corren
con `pump` y la prueba se quedaba colgada para siempre (se encontró al escribirlas).

| Archivo | Qué prueba |
|---|---|
| `cuenta/reglas_de_cuenta_test.dart` | La misma tabla que el servidor: se aceptan de 3 a 20 letras sin acento, números, `.`, `_` y `-`; se rechazan otros largos, espacios, acentos, ñ, cirílico, `@`, `+`, emojis, `<script>`, `' OR 1=1 --`, tabs, saltos de línea y el carácter nulo; se cuentan caracteres y no unidades de UTF-16. La contraseña: de 8 a 128, con espacios, ñ, acentos y emojis (26 casos) |
| `cuenta/cliente_cuentas_test.dart` | La ruta, el método, el cuerpo y el header `Authorization` de cada pedido; 400 → `ErrorDeCuenta` por campo y general; 429; 409 (la cuenta activa en otro aparato); los mensajes de knox en `error`; 401 → `SesionVencida`; 500; sin red → `SinConexion`; cambiar la dirección; probar la conexión, también en otra dirección sin cambiar la suya (16 casos) |
| `cuenta/sesion_bloc_test.dart` | Al abrir: sin sesión, con una que sirve, con una vencida y sin conexión. Entrar bien, mal y sin conexión. Crear la cuenta, y con un usuario repetido. Cerrar sesión, también sin conexión. Borrar con la contraseña mala y con la buena. Descartar los avisos. Con el servidor: usa la dirección elegida al abrir; no busca mientras contesta, y el servidor queda disponible (también con una contraseña mala); si no contesta, al entrar, al crear la cuenta y al abrir con la sesión guardada lo encuentra y se cambia; ninguno da el error de siempre y "Sin servidor"; con varios pide elegir. La sesión en otro aparato: entrar con la cuenta activa allá da el error y no guarda nada; si allá no se usa hace más de 5 minutos, entra y la vieja se cierra; el latido pregunta con el token, vuelve a "Iniciar sesión" si el servidor la cerró, no cierra nada sin conexión y sin sesión no hace nada (28 casos) |
| `cuenta/servidor_cubit_test.dart` | Revisar: disponible sin buscar; primero la dirección elegida; si no contesta, buscar y cambiarse al único (con su nombre); ninguno o varios, no disponible; sin buscador, como en la web; volver a revisar solo hasta que se enciende, sin pasar por "Buscando…" si ya estaba sin servidor, y nada con los reintentos apagados (sin conexión); dos revisiones seguidas son una. Elegir: una dirección, uno de la red con su nombre, una que no contesta, restablecer. Para la sesión: `buscarOtro`, no volver a buscar si ya se cambió, `contesto()`. Buscar: uno con varias IPs aparece una vez, los que no contestan no aparecen (18 casos) |
| `cuenta/direccion_del_servidor_test.dart` | Leer lo que escribe el jugador: una IP, `ip:puerto` o una URL `https`; rechazar `http`, vacíos y espacios; mostrarla corta (8 casos) |
| `cuenta/contra_el_servidor_test.dart` | Con el servidor levantado y `--dart-define=CON_SERVIDOR=true`: el recorrido completo por HTTPS; que un cliente sin la autoridad local no se conecta; las reglas: los mismos mensajes que la app, sin distinguir mayúsculas, la contraseña con espacios y una sola sesión activa; y el límite de intentos llega como "demasiados intentos" con sus segundos (4 casos) |
| `multijugador/contra_el_servidor_test.dart` | Con el servidor levantado y `--dart-define=CON_SERVIDOR=true`: jugadores que son clientes distintos juegan de verdad. 2 partidas seguidas de 2 jugadores en cada uno de los 4 mapas; 3 jugadores y uno se rinde a mitad; uno deja de preguntar 10 s y gana el otro; el anfitrión se va del lobby; no estar en dos salas, código que no existe, sala empezada, jugadas inventadas o fuera de ronda; una partida de 6 jugadores; dos partidas a la vez; se va el anfitrión a media partida; dos de cuatro se desconectan a la vez; un corte de 6 s no saca a nadie; quien se fue vuelve y puede crear otra sala (14 casos) |
| `ui/pantallas/cuenta/entrar/…` | Los campos vacíos no se mandan; el error del servidor se muestra y se va al escribir; sin conexión avisa; entrar lleva a elegir el mapa; el enlace lleva a crear cuenta; se entra a "ana" escribiendo "ANA"; con la cuenta activa en otro aparato lo dice y no entra |
| `ui/pantallas/cuenta/crear_cuenta/…` | Revisa lo básico antes de mandar; el usuario repetido va en su campo, también con otras mayúsculas; los caracteres raros y el largo del usuario avisan sin mandar nada (y no deja escribir más de 20); una contraseña de más de 128 avisa; la contraseña se manda tal cual, con sus espacios, y el usuario recortado; crear la cuenta entra sola |
| `ui/pantallas/cuenta/sesion/…` | Cada 2 minutos, con la app abierta, avisa al servidor con el token; en segundo plano no avisa, y al volver avisa enseguida; si el servidor cerró la sesión, vuelve a "Iniciar sesión" con el aviso |
| `ui/pantallas/cuenta/mi_cuenta/…` | Muestra el usuario; cerrar sesión vuelve a entrar; borrar pide la contraseña y se puede cancelar; con la mala no borra; con la buena borra y vuelve a entrar |
| `ui/camino_feliz/cuentas_de_punta_a_punta_test.dart` | Crear la cuenta (al inicio en línea), pasar a sin conexión y jugar un turno, "Iniciar sesión" y volver a entrar, cerrar sesión, reabrir la app (sigue la sesión), borrar la cuenta y que ya no se pueda entrar |
| `ui/pantallas/cuenta/servidor/…` | El indicador: "Servidor disponible" con su punto verde, "Sin servidor" con el servidor apagado; vuelve a buscar al cambiar la red, al volver a la app y solo cada tanto hasta que se enciende. Cambiar la dirección a mano cuando la PC cambia de red, que se recuerde, una dirección inválida, restablecer; los servidores de la red aparecen ("Buscando servidores…" mientras busca, "Disponible" en cada uno) y basta con tocar uno; si no hay ninguno lo dice y se puede buscar de nuevo; entrar sin escribir la dirección nueva. `sin_datos_internos_test`: mientras se busca, sin encontrar nada, con uno encontrado, en la web y en los avisos de "no se pudo conectar" y "tardó demasiado", ningún texto a la vista nombra iniciar.bat ni la PC, ni muestra una dirección o el puerto (4 casos). Como la dirección ya no se ve, las pruebas la leen del estado con `servidorEnUso()` |
| `cuenta/buscador_por_barrido_test.dart` | Buscar el servidor probando direcciones: las 253 de la red del aparato y no la propia, en orden; no recorre la red de los datos móviles; sin red no prueba nada; dos redes como mucho; no más de 48 a la vez. Y el buscador combinado: junta los resultados, y si uno falla cuentan los demás |
| `cuenta/sesion/…`, `cuenta/almacen/…` | Entrar con un 401 o con un "sí" sin token no deja "Entrar" esperando; dos cierres de sesión sin servidor se recuerdan y se cierran los dos; el almacén seguro guarda la lista y no pierde la sesión por cerrar de la versión anterior |
| `ui/pantallas/cuenta/servidores/…` | Con varios servidores en la red, la lista aparece en "Iniciar sesión" y en "Crear cuenta", los botones esperan y tocar uno los habilita; "Buscar de nuevo" se queda con el único que sigue |
| `ui/pantallas/cuenta/usuario_recordado/…` | Aparece el último usuario y el cursor queda en la contraseña; la primera vez está vacío; entrar bien lo guarda y entrar mal no; crear la cuenta también; al cerrar sesión queda escrito pero la contraseña no; al borrar la cuenta se olvida; un usuario viejo no impide entrar con otro |
| `ui/pantallas/cuenta/mensajes/…` | "Demasiados intentos… espera N segundos" al entrar y al crear la cuenta; "tardó demasiado" si el servidor no contesta a tiempo, distinto de "no se pudo conectar" si no hay con quién hablar; usuario inexistente y contraseña mala dan el mismo mensaje |
| `ui/pantallas/cuenta/entrar/sin_servidor_no_deja_entrar_test.dart` | Sin servidor no se puede entrar con la cuenta (la cara es la de sin conexión) y, cuando el servidor aparece, la cara pasa sola a la de la cuenta y se entra |
| `ui/pantallas/cuenta/modos/…` | Los dos modos (2026-11-20): la cara según el servidor, y la del último modo mientras busca; no salta con la contraseña escrita, no pierde lo escrito ni el foco, lo elegido con un enlace se respeta y "Buscando…" nunca la cambia; entrar sin conexión con el nombre (también con Enter), con las reglas del usuario y sin pedirle nada al servidor; reabrir entra directo; pasar a sin conexión desde "Mi cuenta" cierra la sesión (pendiente si no hay servidor); el enlace del inicio en línea sin servidor; "Tu nombre" cambia el nombre e "Iniciar sesión" vuelve |
| `cuenta/sesion_sin_conexion_test.dart` | El `SesionBloc` sin conexión: entra, guarda el nombre y el modo, sin pedidos al servidor; un nombre inválido no entra; al abrir entra directo; entrar con la cuenta deja de estar sin conexión; pasar a sin conexión cierra la sesión; cambiar el nombre; "Iniciar sesión" lo olvida |
| `ui/pantallas/tamanos/lista_de_servidores_sin_desbordes_test.dart` | La lista con 6 servidores de nombres largos, en "Iniciar sesión" y "Crear cuenta", en los 5 tamaños |
| `ui/pantallas/tamanos/cuentas_sin_desbordes_test.dart` | Las pantallas de cuenta (con los errores más largos de crear cuenta), el diálogo del servidor (con dos servidores encontrados, uno de nombre largo) y el de borrar, en los 5 tamaños (10 casos) |

Encontraron tres cosas:

- **Que bloc atiende los eventos al mismo tiempo.** Cerrar sesión se cruzaba con la
  revisión de la sesión guardada. Ahora el `SesionBloc` los atiende de a uno.
- **Dos desbordes en los celulares chicos.** El texto de los botones de "Mi cuenta" se
  desbordaba, y ahora se acorta. El diálogo de borrar no cabía de alto, y ahora se
  desplaza.
- **"Buscar de nuevo" no hacía nada.** `setState(() => _busqueda = buscar())` devuelve el
  `Future` de la asignación, y `setState` no acepta eso: lanza un error y no redibuja.
  Ahora va con llaves.

Al poner el indicador, la app le pregunta al servidor al abrirse. Dos tests que pedían
"ningún pedido al servidor" con los campos vacíos ahora piden "ningún POST": revisar no
manda nada.

Se comprobó que detectan errores:

- si el cliente no mandara el token, fallan 12 tests entre el cliente, el bloc y las
  pantallas;
- si el bloc no buscara el servidor cuando no contesta, fallan 6;
- si probar una dirección encontrada fuera siempre a la de siempre, fallan 9;
- sin escuchar los cambios de red, sin revisar al volver a la app, o sin volver a revisar
  solo, falla cada vez el test de eso;
- sin revisar los caracteres del usuario, sin el latido, sin mostrar los mensajes de knox
  o recortando la contraseña, fallan los tests de eso.

Ver [[Cuentas en la app]].

## El multijugador

Contra bots tiene sus pruebas en `test/multijugador/bots/` y `test/ui/pantallas/contra_bots/`:
las dificultades con partidas simuladas entre bots, el conductor con un reloj falso
(`fake_async`) y una partida entera jugada por la pantalla. Ver [[Contra bots#Pruebas]].

"En esta WiFi" tiene las suyas en `test/multijugador/lan/` y
`test/ui/pantallas/en_esta_wifi/`: una `SalaLan` de verdad en `localhost`, por HTTP (con una
partida entera de 3), y la pantalla con un cliente HTTP falso que lleva cada pedido directo
al manejador de la sala, sin red. Ver [[Multijugador en LAN#Pruebas]].

Los tests de la app no hablan con el servidor de verdad: usan `SalasFalsas`
(`test/multijugador/ayudantes_salas.dart`), que contesta la sala que el test le pone, cuenta
los pedidos y puede fallar a propósito (sin conexión, o con un error del servidor). Con
`abrirSalaSola` se controla la hora, para probar los avisos de conexión y la cuenta
regresiva sin esperar.

| Carpeta (`test/ui/pantallas/multijugador/`) | Qué prueba |
|---|---|
| `lobby/` | La meta de puntos, que baja cuando entran más; crear la sala muestra el código; unirse con el código (en mayúsculas, sin símbolos), código vacío, que no existe o sala llena; "Empezar" solo con 2 o más y solo el anfitrión; el mapa se elige con las tarjetas con tablero, la elegida con borde, y quien no es anfitrión ve solo la elegida; si el anfitrión cierra la sala los demás lo ven (sin un resultado falso), y salir del lobby, o la flecha de atrás, vuelve directo |
| `preparacion/` | La preparación de siempre manda los 6 números; "Inicio" no manda nada si faltan; esperar a los demás viendo quién terminó; pasar sola a la partida; un reparto rechazado, o que no llegó por falta de conexión, se corrige y se vuelve a mandar |
| `partida/` | El tablero chico de cada jugador: sus casillas ocupadas, la de la última ronda con el aro amarillo (y sin última, sin aro), apagado el de quien se fue, nunca un número, y vacías bastante más claras que las ocupadas en los 7 colores; la nota del marcador con la meta y la pista de puntos de cada uno (llena hasta la meta, sin pasarse), y sin meta como antes; elegir el ancla y anotar; un doble toque no muestra error; pasar; cambiar de ronda olvida el ancla; la cuenta regresiva baja cada segundo aunque el servidor conteste 304, también sin conexión; tocar una casilla que no vale explica por qué (la regla de la zona o "no está junto a ningún…") sin mandar nada, y se va sola; el marcador ordena por puntos y primeros, los empatados comparten puesto, mi fila resaltada, un punto de color por zona llena, y se reordena cuando suben los puntos |
| `tiempos/` | La cuenta de la ronda se queda en "0 s" y vuelve a 60 en la ronda nueva; la del reparto y la de "esperando a los demás" bajan cada segundo; al terminar deja de preguntar; si el servidor tarda, las preguntas no se amontonan |
| `desconexion/` | "Reconectando…" a los 3 s y "se perdió la conexión" a los 10; se sigue viendo el tablero; el aviso se va al volver; la sala que desapareció; rendirse con confirmación; el otro se desconecta; el anfitrión se va |
| `privacidad/` | Se dibuja un solo tablero grande (el mío) y solo mis números; de los demás, nombre, estado, puntos, si jugaron y su tablero chico, sin números |
| `resultado/` | El tablero chico de cada uno, como terminó; el panel de zonas (qué sigue dando puntos y qué se agotó); el ranking, el motivo y quién ganó; el cartel según quién ganó; el fin por la meta, con sus puntos y la pista de cada uno; "Salir" vuelve a elegir mapa |
| `../tamanos/multijugador_sin_desbordes_test.dart` | Lobby con 6 jugadores de nombres largos, preparación, partida con panel de zonas y resultado, en los 5 tamaños |

`multijugador/contra_el_servidor_test.dart` juega de verdad, con el servidor levantado y
`--dart-define=CON_SERVIDOR=true`: cada jugador es un cliente distinto con su sesión y,
para jugar, anota en la primera casilla legal o pasa. Revisa también la meta (26 con 2,
20 con 6), que, si la partida terminó por la meta, ganó alguien que llegó, y que al
terminar se ven todas las casillas del otro (las de su tablero), solo por su nombre. 14 casos: 2 partidas seguidas en
cada mapa, 6 jugadores, dos partidas a la vez, rendirse a mitad, el anfitrión que se va
en el lobby y a media partida, uno o dos que dejan de preguntar, un corte de 6 s que no
saca a nadie, quien vuelve y crea otra sala, y los errores de sala. Tarda unos 3 minutos,
y si el servidor limita los inicios de sesión, espera el minuto.

Encontraron: el código de la sala y el resultado no cabían en 320 px; la preparación
quedaba bloqueada si el servidor rechazaba el reparto; la cuenta regresiva se congelaba.
Ver [[Revisión de lógica]].

## El servidor

El servidor tiene sus propios tests, en Python, con pytest: **1113** (2026-11-20), que no
entran en la cuenta de la app.

- `cuentas/tests/` (88, más 1 que se salta a propósito): ver [[Servidor de cuentas]]; también `GET /servidor/`.
- `juego/tests/` (708, con la meta alcanzable en cada mapa): las reglas en Python; `test_paridad.py` exige que den lo mismo que
  la app en todos los casos de `casos_de_jugadas.json` y en los 4 mapas.
- `salas/tests/` (306; `test_paridad_con_la_app.py` repite las partidas guionadas del
  motor de salas de la app y exige ver lo mismo en cada paso, y la tabla de puntos): lobby, preparación, rondas, puntos (quien se fue no toma
  puestos), salas abandonadas que se limpian, invariantes en cada ronda de las partidas
  simuladas (privacidad, meta, puntos de quien se fue, la caché del 304), lo que se ve del tablero de
  los demás (`test_tableros_ajenos.py`: casillas sin números, la de la ronda en curso
  oculta hasta que termina, la última, nada en la preparación), la meta (`test_meta.py`: según
  cuántos empiezan, fija aunque alguien se vaya, termina al cerrar la ronda en que alguien
  llega, desempates, quien se fue no cuenta), desconexiones, privacidad (las
  respuestas no traen ningún número del tablero de otro), la API y partidas simuladas
  enteras con dados al azar. `test_tiempos.py` prueba los relojes en sus bordes: a los
  59,9 s la ronda sigue y a los 60 pasa a quien no jugó; cada ronda arranca con 60 s; la
  preparación dura 60 s justos; 10 s sin preguntar no saca a nadie y 10,1 sí. El reloj y
  los dados los decide el test.


## Verificación en la app real

Además de los tests, cada cambio visual se revisa en la app compilada para web, con
Edge sin ventana, sacando capturas. Ver [[Cómo trabajar en el proyecto]].
