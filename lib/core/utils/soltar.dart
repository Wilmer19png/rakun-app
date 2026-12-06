import 'package:flutter/foundation.dart';

/// Suelta los controladores de una ventanita (diálogo u hoja) **cuando ya terminó de cerrarse**.
///
/// `await showDialog(...)` vuelve en cuanto se toca LISTO, pero la ventanita sigue dibujándose
/// unos 200 ms mientras se desvanece. Si la casilla se suelta ahí mismo, Flutter falla con
/// «A TextEditingController was used after being disposed» (Wilmer lo vio al elegir «Otra»
/// forma de pago en una cotización). Esperar un segundo cubre la animación de salida.
void soltarAlCerrar(List<ChangeNotifier> controles) {
  Future<void>.delayed(const Duration(seconds: 1), () {
    for (final c in controles) {
      c.dispose();
    }
  });
}
