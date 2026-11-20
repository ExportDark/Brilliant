/// Los dos modos de la app.
///
/// - **Sin conexión**: se entra solo con un nombre, sin contraseña ni servidor. Se juega
///   solo, contra bots y con otros celulares de la misma WiFi. Las reglas corren en el
///   celular y **nada queda registrado**.
/// - **En línea**: se entra con la cuenta, en un servidor. Se juega en las salas del
///   servidor, que tira los dados y valida todo: es lo único que a futuro podrá contar para
///   el ELO, el historial y la clasificación, porque lo que corre en el celular no se puede
///   comprobar.
enum ModoDeJuego {
  sinConexion,
  enLinea;

  /// Cómo se guarda en el aparato.
  String get clave => name;

  /// El modo guardado con [clave], o `null` si no es ninguno.
  static ModoDeJuego? desdeClave(String? clave) {
    for (final modo in values) {
      if (modo.clave == clave) return modo;
    }
    return null;
  }
}
