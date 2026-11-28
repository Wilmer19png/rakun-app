import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/metricas_repo.dart';
import '../domain/metas.dart';

/// El color de cada estado del semáforo.
Color colorSemaforo(BuildContext context, String s) => switch (s) {
  'ok' => RkColors.of(context).ok,
  'mid' => RkColors.amarillo,
  _ => RkColors.rosa,
};

/// El punto del semáforo con forma (círculo, rombo, triángulo): no depende solo del color (como la web).
class PuntoSemaforo extends StatelessWidget {
  const PuntoSemaforo(this.s, {super.key, this.tam = 12});
  final String? s;
  final double tam;

  @override
  Widget build(BuildContext context) {
    final s = this.s;
    if (s == null) return SizedBox(width: tam);
    final c = RkColors.of(context);
    // en el tema claro, el amarillo lleva borde navy (nunca color pequeño sin contraste)
    return SizedBox(
      width: tam,
      height: tam,
      child: CustomPaint(painter: _Forma(s, colorSemaforo(context, s), borde: c.esClaro && s == 'mid' ? RkColors.navy : null)),
    );
  }
}

/// «● Bien» / «◆ En medio» / «▲ Alerta» / «Sin datos aún».
class ChipSemaforo extends StatelessWidget {
  const ChipSemaforo(this.s, {super.key});
  final String? s;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (s != null) ...[PuntoSemaforo(s, tam: 11), const SizedBox(width: 4)],
        Text(s == null ? 'Sin datos aún' : nombreSemaforo[s]!, style: RkType.mono11.copyWith(color: s == null ? c.texto3 : c.texto2)),
      ],
    );
  }
}

/// El valor con su semáforo («cell» de la web).
class CeldaMetrica extends StatelessWidget {
  const CeldaMetrica({super.key, required this.m, required this.k, required this.v, this.estilo});
  final Map<String, Metrica> m;
  final String k;
  final double? v;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) {
    final s = semaforo(m, k, v);
    return Semantics(
      label: '${m[k]!.nombre} ${valor(m, k, v)}${s != null ? ' · ${nombreSemaforo[s]}' : ''}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PuntoSemaforo(s, tam: 10),
          const SizedBox(width: 4),
          Text(valor(m, k, v), style: estilo ?? RkType.mono12.copyWith(color: RkColors.of(context).texto)),
        ],
      ),
    );
  }
}

/// La «i»: abre qué es la métrica, cómo se calcula, su escala y el veredicto con el valor.
class BotonInfo extends StatelessWidget {
  const BotonInfo({super.key, required this.m, required this.k, this.v});
  final Map<String, Metrica> m;
  final String k;
  final double? v;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Qué es ${m[k]!.nombre} y cuál es el ideal',
    visualDensity: VisualDensity.compact,
    icon: Icon(Symbols.info_sharp, size: 18, color: RkColors.of(context).texto3),
    onPressed: () => mostrarExplicacion(context, m, k, v),
  );
}

Future<void> mostrarExplicacion(BuildContext context, Map<String, Metrica> m, String k, double? v) => mostrarHoja<void>(
  context,
  titulo: m[k]!.nombre,
  cuerpo: _Explicacion(m: m, k: k, v: v),
);

class _Explicacion extends StatelessWidget {
  const _Explicacion({required this.m, required this.k, this.v});
  final Map<String, Metrica> m;
  final String k;
  final double? v;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final x = m[k]!;
    final s = semaforo(m, k, v);
    final r = textoRangos(x);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(x.como, style: RkType.mono12.copyWith(color: c.texto2)),
        const SizedBox(height: 8),
        Text(x.que, style: RkType.body.copyWith(color: c.texto)),
        const SizedBox(height: 16),
        _Escala(x: x, v: v),
        const SizedBox(height: 12),
        Row(
          children: [
            const PuntoSemaforo('ok'),
            const SizedBox(width: 6),
            Text('Bien · ${r.ok}', style: RkType.small.copyWith(color: c.texto)),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const PuntoSemaforo('bad'),
            const SizedBox(width: 6),
            Text('Alerta · ${r.bad}', style: RkType.small.copyWith(color: c.texto)),
          ],
        ),
        if (s != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: colorSemaforo(context, s), width: 4)),
              color: c.s2,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${nombreSemaforo[s]}: ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: x.tips[s]),
                ],
              ),
              style: RkType.body.copyWith(color: c.texto),
            ),
          ),
        ],
      ],
    );
  }
}

/// scaleHTML: la barra bien / en medio / alerta con «Tú · valor».
class _Escala extends StatelessWidget {
  const _Escala({required this.x, this.v});
  final Metrica x;
  final double? v;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final alto = x.dir == Dir.high;
    final max = alto ? x.good * 2 : x.bad * 1.5;
    final segs = alto ? [(x.bad, 'bad'), (x.good - x.bad, 'mid'), (max - x.good, 'ok')] : [(x.good, 'ok'), (x.bad - x.good, 'mid'), (max - x.bad, 'bad')];
    final marcas = alto ? ['0', x.fmt(x.bad), x.fmt(x.good), '${x.fmt(max)}+'] : ['0', x.fmt(x.good), x.fmt(x.bad), '${x.fmt(max)}+'];
    final at = v == null ? null : (v! / max).clamp(.02, .98);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (at != null)
            LayoutBuilder(
              builder: (_, b) => Padding(
                padding: EdgeInsets.only(left: (b.maxWidth * at - 30).clamp(0, b.maxWidth - 90)),
                child: Text('Tú · ${x.fmt(v!)}', style: RkType.mono11.copyWith(color: c.texto)),
              ),
            ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (_, b) => Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  children: [
                    for (final (w, s) in segs)
                      Expanded(
                        flex: (w * 1000).round().clamp(1, 1 << 30),
                        child: Container(height: 10, color: colorSemaforo(context, s)),
                      ),
                  ],
                ),
                if (at != null)
                  Positioned(
                    left: b.maxWidth * at - 1,
                    top: -4,
                    child: Container(width: 3, height: 18, color: c.texto),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final t in marcas) Text(t, style: RkType.mono11.copyWith(color: c.texto3))],
          ),
        ],
      ),
    );
  }
}

/// El glosario: qué significa cada métrica; el admin cambia los rangos (app_settings 'metas').
Future<void> mostrarGlosario(BuildContext context, Map<String, Metrica> m) =>
    mostrarHoja<void>(context, titulo: 'Qué significa cada métrica', cuerpo: _Glosario(m));

class _Glosario extends ConsumerStatefulWidget {
  const _Glosario(this.m);
  final Map<String, Metrica> m;

  @override
  ConsumerState<_Glosario> createState() => _GlosarioState();
}

class _GlosarioState extends ConsumerState<_Glosario> {
  final _ctl = <String, TextEditingController>{};
  String? _msg;
  bool _guardando = false;

  TextEditingController _c(String k, String f, double v) =>
      _ctl.putIfAbsent('$k|$f', () => TextEditingController(text: '${limpioNum(v)}'.replaceAll('.', ',')));

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final out = <String, Map<String, double>>{};
    for (final e in _ctl.entries) {
      final [k, f] = e.key.split('|');
      final v = double.tryParse(e.value.text.trim().replaceAll(',', '.'));
      if (e.value.text.trim().isNotEmpty && v != null && v.isFinite) (out[k] ??= {})[f] = v;
    }
    setState(() => (_guardando = true, _msg = 'Guardando…'));
    try {
      await ref.read(metricasRepoProvider).guardarRangos(out, ref.read(perfilProvider).value!.id);
      ref.invalidate(metricasProvider);
      setState(() => _msg = '✓ Rangos guardados');
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final admin = ref.watch(perfilProvider).value?.esAdmin == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Lo que mide, cómo se calcula y cuál es el ideal para RAKÜN.', style: RkType.body.copyWith(color: c.texto2)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          children: [
            for (final s in ['ok', 'mid', 'bad']) ChipSemaforo(s),
          ],
        ),
        for (final e in widget.m.entries) ...[
          const Divider(height: 32),
          Text(e.value.largo, style: RkType.bodyMedio.copyWith(color: c.texto)),
          const SizedBox(height: 4),
          Text(e.value.que, style: RkType.small.copyWith(color: c.texto2)),
          Text(e.value.como, style: RkType.mono11.copyWith(color: c.texto3)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PuntoSemaforo('ok', tam: 10),
                  const SizedBox(width: 4),
                  Text('Bien ${textoRangos(e.value).ok}', style: RkType.small.copyWith(color: c.texto)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PuntoSemaforo('bad', tam: 10),
                  const SizedBox(width: 4),
                  Text('Alerta ${textoRangos(e.value).bad}', style: RkType.small.copyWith(color: c.texto)),
                ],
              ),
            ],
          ),
          if (admin) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _c(e.key, 'good', e.value.good),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: e.value.dir == Dir.high ? 'Bien desde' : 'Bien hasta'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _c(e.key, 'bad', e.value.bad),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: e.value.dir == Dir.high ? 'Alerta por debajo de' : 'Alerta por encima de'),
                  ),
                ),
              ],
            ),
          ],
        ],
        for (final (n, t) in extrasGlosario) ...[
          const Divider(height: 32),
          Text(n, style: RkType.bodyMedio.copyWith(color: c.texto)),
          Text(t, style: RkType.small.copyWith(color: c.texto2)),
        ],
        if (admin) ...[
          const SizedBox(height: 16),
          if (_msg != null) Text(_msg!, style: RkType.mono11.copyWith(color: c.texto3)),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _guardando ? null : _guardar, icon: const Icon(Symbols.save_sharp, size: 20), label: const Text('GUARDAR RANGOS')),
        ],
      ],
    );
  }
}

num limpioNum(double v) => v == v.truncateToDouble() ? v.toInt() : v;

/// «$1,2 M» para cifras grandes (big de la web).
String grandeCO(num n) => n >= 1e6 ? '\$${esCO(n / 1e6, dec: 1)} M' : pesos(n);

/// Círculo (bien), rombo (en medio) o triángulo (alerta).
class _Forma extends CustomPainter {
  _Forma(this.s, this.color, {this.borde});
  final String s;
  final Color color;
  final Color? borde;

  @override
  void paint(Canvas canvas, Size z) {
    final w = z.width, h = z.height;
    final p = switch (s) {
      'ok' => Path()..addOval(Rect.fromLTWH(w * .08, h * .08, w * .84, h * .84)),
      'mid' => Path()
        ..moveTo(w / 2, 0)
        ..lineTo(w, h / 2)
        ..lineTo(w / 2, h)
        ..lineTo(0, h / 2)
        ..close(),
      _ => Path()
        ..moveTo(w / 2, h * .06)
        ..lineTo(w, h * .94)
        ..lineTo(0, h * .94)
        ..close(),
    };
    canvas.drawPath(p, Paint()..color = color);
    if (borde != null) canvas.drawPath(p, Paint()..color = borde!..style = PaintingStyle.stroke..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_Forma o) => o.s != s || o.color != color || o.borde != borde;
}
