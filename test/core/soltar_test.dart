import 'package:app/core/utils/soltar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// «Otra forma de pago» (cotización): al tocar LISTO con la casilla vacía salía
/// «A TextEditingController was used after being disposed». Esta prueba repite el caso.
void main() {
  Future<void> abrirYCerrar(WidgetTester t, void Function(TextEditingController) soltar) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    })));
    () async {
      final ctl = TextEditingController();
      await showDialog<String>(
        context: ctx,
        builder: (d) => AlertDialog(
          content: TextField(controller: ctl, autofocus: true),
          actions: [FilledButton(onPressed: () => Navigator.pop(d, ctl.text), child: const Text('LISTO'))],
        ),
      );
      soltar(ctl);
    }();
    await t.pumpAndSettle();
    await t.tap(find.text('LISTO'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('soltarAlCerrar no rompe la ventanita al cerrarse', (t) async {
    await abrirYCerrar(t, (c) => soltarAlCerrar([c]));
    expect(t.takeException(), isNull);
  });
}
