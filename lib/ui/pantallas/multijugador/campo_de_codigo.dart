import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/ficha_de_letra.dart';

/// El código de una sala que se escribe: seis fichas de cartón que se llenan con las letras
/// (la siguiente por escribir, resaltada), igual que se ven en el lobby. Por debajo hay un
/// campo de texto de verdad, transparente, que recibe el teclado, el pegado y el accesible;
/// el código solo tiene letras y números, y se escribe en mayúsculas.
class CampoDeCodigo extends StatefulWidget {
  final TextEditingController controlador;
  final bool habilitado;
  final VoidCallback onEnviar;
  final VoidCallback onCambio;

  const CampoDeCodigo({
    super.key,
    required this.controlador,
    required this.habilitado,
    required this.onEnviar,
    required this.onCambio,
  });

  static const largo = 6;

  @override
  State<CampoDeCodigo> createState() => _CampoDeCodigoState();
}

class _CampoDeCodigoState extends State<CampoDeCodigo> {
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_redibujar);
    _foco.addListener(_redibujar);
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_redibujar);
    _foco.dispose();
    super.dispose();
  }

  void _redibujar() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final texto = widget.controlador.text;
    return LayoutBuilder(
      builder: (context, restricciones) {
        const separacion = 6.0;
        final ancho = ((restricciones.maxWidth - separacion * (CampoDeCodigo.largo - 1)) / CampoDeCodigo.largo)
            .clamp(28.0, 46.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.habilitado ? _foco.requestFocus : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: Row(
                  key: const ValueKey('fichas-del-codigo'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: separacion,
                  children: [
                    for (var i = 0; i < CampoDeCodigo.largo; i++)
                      FichaDeLetra(
                        i < texto.length ? texto[i] : '',
                        ancho: ancho,
                        resaltada: widget.habilitado && _foco.hasFocus && i == texto.length.clamp(0, CampoDeCodigo.largo - 1),
                      ),
                  ],
                ),
              ),
              // El campo real, encima y transparente: recibe lo que se escribe o se pega.
              Positioned.fill(
                child: TextField(
                  key: const ValueKey('campo-codigo'),
                  controller: widget.controlador,
                  focusNode: _foco,
                  enabled: widget.habilitado,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.go,
                  maxLength: CampoDeCodigo.largo,
                  showCursor: false,
                  style: const TextStyle(color: Colors.transparent),
                  cursorColor: Colors.transparent,
                  inputFormatters: [
                    // El código solo tiene letras y números.
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                    TextInputFormatter.withFunction(
                      (anterior, nuevo) => nuevo.copyWith(text: nuevo.text.toUpperCase()),
                    ),
                  ],
                  onSubmitted: (_) => widget.onEnviar(),
                  onChanged: (_) => widget.onCambio(),
                  decoration: const InputDecoration(
                    labelText: 'Código de la sala',
                    labelStyle: TextStyle(color: Colors.transparent),
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
