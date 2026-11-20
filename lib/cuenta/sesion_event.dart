/// Lo que la app le pide al [SesionBloc].
sealed class SesionEvent {
  const SesionEvent();
}

/// Al abrir la app: si hay una sesión guardada, revisa con el servidor que
/// todavía sirva.
final class SesionRevisada extends SesionEvent {
  const SesionRevisada();
}

/// Iniciar sesión con usuario y contraseña.
final class EntradaPedida extends SesionEvent {
  final String usuario;
  final String contrasena;

  const EntradaPedida({required this.usuario, required this.contrasena});
}

/// Crear una cuenta, y con ella iniciar sesión.
final class CuentaPedida extends SesionEvent {
  final String usuario;
  final String contrasena;
  final String repetida;

  const CuentaPedida({required this.usuario, required this.contrasena, required this.repetida});
}

/// Cerrar la sesión. Sin conexión, deja el nombre y vuelve a "Entrar".
final class SalidaPedida extends SesionEvent {
  const SalidaPedida();
}

/// Entrar sin conexión, solo con un [nombre]: con las mismas reglas que el usuario de una
/// cuenta, sin contraseña ni servidor.
final class EntradaSinConexion extends SesionEvent {
  final String nombre;

  const EntradaSinConexion(this.nombre);
}

/// Con la sesión de la cuenta abierta, pasar a jugar sin conexión: se cierra la sesión de
/// la cuenta y se entra sin conexión con el mismo nombre.
final class PasoASinConexion extends SesionEvent {
  const PasoASinConexion();
}

/// Sin conexión, cambiar el nombre con que se juega.
final class NombreCambiado extends SesionEvent {
  final String nombre;

  const NombreCambiado(this.nombre);
}

/// Borrar la cuenta, confirmando con la contraseña actual.
final class BorradoPedido extends SesionEvent {
  final String contrasena;

  const BorradoPedido({required this.contrasena});
}

/// Olvidar el error y el aviso del último pedido, al pasar de una pantalla
/// de cuenta a otra.
final class AvisosDescartados extends SesionEvent {
  const AvisosDescartados();
}

/// La app sigue abierta: con sesión, se le avisa al servidor. Una cuenta tiene
/// una sola sesión activa, y "activa" es usada hace poco: este aviso, que la
/// app manda cada 2 minutos mientras está en primer plano, la mantiene así.
final class SesionLatido extends SesionEvent {
  const SesionLatido();
}

/// El servidor dijo que el token ya no vale mientras se usaba para otra cosa (las
/// salas del multijugador): la sesión se cierra, como cuando el latido lo descubre.
final class SesionTerminada extends SesionEvent {
  const SesionTerminada();
}
