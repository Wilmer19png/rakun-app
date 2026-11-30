// Genera el ícono de la app (Wilmer, 2026-11-30: «negro y que solo se vea el ojo») con el MISMO
// ojo de la app (lib/design_system/ojo/ojo.dart), quieto y abierto, sobre la noche de la marca.
//   flutter test tool/icono/generar_icono_test.dart
//   dart run flutter_launcher_icons
// Escribe assets/icono/icono.png (ícono clásico) y assets/icono/icono-frente.png (frente del ícono
// adaptativo, con fondo transparente: el fondo noche lo pone pubspec.yaml).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:app/design_system/ojo/ojo.dart';
import 'package:app/design_system/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> generar(WidgetTester tester, String ruta, {required Color? fondo, required double anchoOjo}) async {
    const lado = 1024.0;
    tester.view.physicalSize = const Size(lado, lado);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final llave = GlobalKey();
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(lado, lado), disableAnimations: true),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: llave,
          child: Container(
            width: lado,
            height: lado,
            color: fondo,
            alignment: Alignment.center,
            child: RakunOjo(ancho: anchoOjo, explora: false, parpadea: false, parpado: RakunOjo.parpadoNoche),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final caja = llave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await caja.toImage(pixelRatio: 1);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(ruta).writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
  }

  // clásico: fondo noche a sangre, el ojo grande
  testWidgets('icono.png', (t) => generar(t, 'assets/icono/icono.png', fondo: RkColors.noche, anchoOjo: 760));
  // adaptativo: el ojo dentro de la zona segura (círculo central del 66 %)
  testWidgets('icono-frente.png', (t) => generar(t, 'assets/icono/icono-frente.png', fondo: null, anchoOjo: 600)); // con inset 0: las puntas del ojo quedan dentro del círculo
}
