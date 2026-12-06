import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/errores/errores.dart';
import '../../../core/navegacion/rutas.dart';
import '../../../core/supabase/sesion.dart';
import '../../../design_system/ojo/ojo.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../hoy/data/hoy_repo.dart';
import '../../portal/data/portal_repo.dart';

/// Mensajes de la intro de la web (INTRO_MSG de main.js), por avance de la barra.
const mensajesEntrada = [(0.0, 'Levantando la tapa'), (0.25, 'Abriendo el ojo'), (0.5, 'Revisando el barrio'), (0.88, 'Listo, bajemos')];

String mensajeEntrada(double p) => mensajesEntrada.lastWhere((m) => p >= m.$1).$2;

/// Hasta dónde puede llegar la barra según lo que de verdad ya cargó:
/// 35 % sin saber si hay sesión · 70 % sin perfil · 90 % sin los primeros datos · 100 % listo.
double topeEntrada({required bool sesionLista, required bool haySesion, required bool perfilListo, required bool datosListos}) {
  if (!sesionLista) return .35;
  if (!haySesion) return 1;
  if (!perfilListo) return .7;
  if (!datosListos) return .9;
  return 1;
}

/// Entrada (splash), pedida por Wilmer el 2026-11-30: el ojo sobre la textura de la intro web
/// (noche, grano de imprenta y polvo que «hierve») y una barra de carga con los mensajes de la web.
/// La barra avanza con el tiempo (mínimo ~2 s) pero no pasa del tope de lo que ya cargó.
class EntradaPage extends ConsumerStatefulWidget {
  const EntradaPage({super.key});
  @override
  ConsumerState<EntradaPage> createState() => _EntradaPageState();
}

class _EntradaPageState extends ConsumerState<EntradaPage> with SingleTickerProviderStateMixin {
  static const _duracion = 2.0; // segundos de la barra si todo carga al instante
  late final Ticker _ticker = createTicker(_tick);
  Duration _t = Duration.zero;
  double _avance = 0;
  int _semilla = 0;
  bool _avisado = false;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  bool get _quieto => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _tick(Duration t) {
    final seg = t.inMicroseconds / 1e6;
    final tope = _tope();
    final porTiempo = math.min(1.0, seg / _duracion);
    final nuevo = math.max(_avance, math.min(porTiempo, tope));
    final semilla = _quieto ? 0 : (seg * 11).floor(); // el polvo «hierve» 11 veces por segundo, como la web
    if (nuevo != _avance || semilla != _semilla || (seg * 2).floor() != (_t.inMicroseconds / 5e5).floor()) {
      setState(() {
        _avance = nuevo;
        _semilla = semilla;
        _t = t;
      });
    }
    if (_avance >= 1 && !_avisado) {
      _avisado = true;
      ref.read(entradaListaProvider.notifier).listo();
    }
  }

  double _tope() {
    final sesion = ref.read(sesionProvider);
    final haySesion = sesion.value != null;
    final perfil = ref.read(perfilProvider);
    final yo = perfil.value;
    var datos = false;
    if (yo != null) {
      final d = yo.esCliente ? ref.read(portalProyectosProvider) : ref.read(tareasProvider);
      datos = d.hasValue || d.hasError; // si falla, la sección lo dice; la entrada no se queda trabada
    }
    return topeEntrada(sesionLista: sesion.hasValue || sesion.hasError, haySesion: haySesion, perfilListo: yo != null, datosListos: datos);
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    final haySesion = ref.watch(sesionProvider).value != null;
    // precarga lo primero que se va a ver (así la barra mide algo real)
    final yo = perfil.value;
    if (yo != null) yo.esCliente ? ref.watch(portalProyectosProvider) : ref.watch(tareasProvider);
    final fallo = haySesion && (perfil.hasError || (perfil.hasValue && perfil.value == null));
    final pasos = (_avance * 20).floor() / 20; // la barra avanza a saltos de 5 %, como la web
    final cursor = (_t.inMilliseconds ~/ 500).isEven;

    return Scaffold(
      backgroundColor: RkColors.noche,
      body: Stack(fit: StackFit.expand, children: [
        ExcludeSemantics(child: CustomPaint(painter: _Textura(semilla: _semilla))),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
            child: Column(children: [
              const Spacer(flex: 3),
              const RakunOjo(ancho: 240, abreAlEntrar: true, parpado: RakunOjo.parpadoNoche),
              const SizedBox(height: 28),
              Semantics(
                label: 'RAKÜN Studio',
                excludeSemantics: true,
                child: Column(children: [
                  Text.rich(
                    const TextSpan(children: [TextSpan(text: 'RAK'), TextSpan(text: 'Ü', style: TextStyle(color: RkColors.rosa)), TextSpan(text: 'N')]),
                    style: RkType.display(44, height: .86).copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Text('STUDIO', style: RkType.mono12.copyWith(letterSpacing: 12 * .3, color: RkColors.lila)),
                ]),
              ),
              const Spacer(flex: 2),
              if (fallo) ...[
                Text(
                  perfil.hasError ? textoDeError(perfil.error) : 'No encontramos tu perfil en RAKÜN.',
                  textAlign: TextAlign.center,
                  style: RkType.small.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton(onPressed: () => ref.invalidate(perfilProvider), child: const Text('REINTENTAR')),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => ref.read(cuentaProvider).salir(),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: const Text('SALIR'),
                  ),
                ]),
                const SizedBox(height: 24),
              ],
              // barra de carga (intro__load de la web)
              Semantics(
                liveRegion: true,
                label: 'Cargando, ${(pasos * 100).round()} por ciento',
                excludeSemantics: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        '${mensajeEntrada(_avance).toUpperCase()}${cursor ? '_' : ' '}',
                        style: RkType.mono11.copyWith(letterSpacing: 11 * .14, color: Colors.white),
                      ),
                    ),
                    Text('${(pasos * 100).round().toString().padLeft(3, '0')}%', style: RkType.mono11.copyWith(letterSpacing: 11 * .14, color: RkColors.amarillo)),
                  ]),
                  const SizedBox(height: 10),
                  Container(
                    height: 10,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: .5))),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(widthFactor: pasos, child: const ColoredBox(color: RkColors.amarillo, child: SizedBox.expand())),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Textura de la intro web: grano de imprenta fino (grain-light.svg al 9 %) y polvo lila
/// (el «speck» de intro__dust) que cambia de semilla para «hervir».
class _Textura extends CustomPainter {
  _Textura({required this.semilla});
  final int semilla;

  @override
  void paint(Canvas canvas, Size size) {
    // grano: fijo, muy fino
    final g = math.Random(7);
    final grano = <Offset>[for (var i = 0; i < (size.width * size.height / 26).round(); i++) Offset(g.nextDouble() * size.width, g.nextDouble() * size.height)];
    canvas.drawPoints(ui.PointMode.points, grano, Paint()
      ..color = Colors.white.withValues(alpha: .09)
      ..strokeWidth = 1);
    // polvo: motas irregulares que hierven
    final r = math.Random(1000 + semilla % 6);
    final polvo = Paint()..color = RkColors.lila.withValues(alpha: .28);
    final n = (size.width * size.height / 2600).round();
    for (var i = 0; i < n; i++) {
      final x = r.nextDouble() * size.width, y = r.nextDouble() * size.height;
      final w = .8 + r.nextDouble() * 2.2, h = .8 + r.nextDouble() * 1.6;
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), polvo);
    }
  }

  @override
  bool shouldRepaint(_Textura o) => o.semilla != semilla;
}

/// La onda de la marca (assets/brand/pattern-wave.svg) repetida a lo ancho.
class Onda extends StatelessWidget {
  const Onda({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, c) {
        final ancho = c.maxHeight * 310 / 260;
        final n = (c.maxWidth / ancho).ceil() + 1;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            maxWidth: n * ancho,
            child: Row(children: List.generate(n, (_) => SvgPicture.asset('assets/brand/pattern-wave.svg', width: ancho, height: c.maxHeight, fit: BoxFit.fill))),
          ),
        );
      }),
    );
  }
}
