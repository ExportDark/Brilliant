import 'package:flutter_bloc/flutter_bloc.dart';

import 'cliente_amigos.dart';
import 'modelos.dart';

/// Lo que dicen los avisos de amigos: las invitaciones vigentes, cuántas solicitudes esperan y,
/// si hay una invitación que todavía no se mostró, cuál ([porMostrar]).
class AvisosState {
  final List<InvitacionRecibida> invitaciones;
  final int solicitudes;
  final InvitacionRecibida? porMostrar;

  const AvisosState({
    this.invitaciones = const [],
    this.solicitudes = 0,
    this.porMostrar,
  });

  /// El número que lleva la barra de abajo en Amigos.
  int get total => solicitudes + invitaciones.length;
}

/// Pregunta al servidor por los avisos de amigos (quien lo usa lo llama cada pocos segundos, solo
/// mientras se está en el inicio) y entrega cada invitación nueva **una sola vez**.
class AvisosCubit extends Cubit<AvisosState> {
  final ClienteAmigos _cliente;

  /// Las invitaciones que ya se mostraron (mientras sigan vigentes).
  final _mostradas = <InvitacionRecibida>{};

  AvisosCubit(this._cliente) : super(const AvisosState());

  /// Vuelve a preguntar. Si falla, no pasa nada: se vuelve a intentar en el próximo aviso.
  Future<void> revisar() async {
    final AvisosDeAmigos avisos;
    try {
      avisos = await _cliente.avisos();
    } on Object {
      return;
    }
    if (isClosed) return;
    _mostradas.removeWhere((i) => !avisos.invitaciones.contains(i));
    final nueva = avisos.invitaciones
        .where((i) => !_mostradas.contains(i))
        .firstOrNull;
    emit(
      AvisosState(
        invitaciones: avisos.invitaciones,
        solicitudes: avisos.solicitudes,
        porMostrar: nueva,
      ),
    );
  }

  /// Anota que [invitacion] ya se mostró: no se vuelve a mostrar.
  void marcarMostrada(InvitacionRecibida invitacion) {
    _mostradas.add(invitacion);
    emit(
      AvisosState(
        invitaciones: state.invitaciones,
        solicitudes: state.solicitudes,
      ),
    );
  }

  /// Rechaza la invitación (se la avisa al servidor y desaparece de la cuenta).
  Future<void> rechazar(InvitacionRecibida invitacion) async {
    _mostradas.add(invitacion);
    emit(
      AvisosState(
        invitaciones: [
          for (final i in state.invitaciones)
            if (i != invitacion) i,
        ],
        solicitudes: state.solicitudes,
      ),
    );
    try {
      await _cliente.rechazarInvitacion(invitacion.de);
    } on Object {
      // Si no llegó, vence sola en un par de minutos.
    }
  }

  /// La invitación se aceptó (el jugador entró a la sala): deja de contar como aviso.
  void aceptada(InvitacionRecibida invitacion) {
    emit(
      AvisosState(
        invitaciones: [
          for (final i in state.invitaciones)
            if (i != invitacion) i,
        ],
        solicitudes: state.solicitudes,
      ),
    );
  }
}
