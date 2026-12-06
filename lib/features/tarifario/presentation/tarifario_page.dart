import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/data/cotizaciones_repo.dart';
import '../../cotizaciones/domain/js.dart';
import '../../cotizaciones/domain/pagos.dart';
import '../../cotizaciones/domain/piezas.dart';
import '../domain/tarifario.dart';

class DatosTarifario {
  const DatosTarifario({required this.grupos, required this.reglas});
  final List<Grupo> grupos;
  final Reglas reglas;
}

/// Lo publicado en 09 (plan_catalog) y los % y piezas (app_settings), como viewTarifario de la web.
final tarifarioProvider = FutureProvider<DatosTarifario>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['plan_catalog'] ?? 0));
  final perfil = await ref.watch(perfilProvider.future);
  if (!puede(perfil, 'tarifario')) throw const SinPermiso();
  final sb = ref.watch(supabaseProvider);
  final r = await Future.wait([
    sb.from('plan_catalog').select('id, content').inFilter('id', ['marca', 'web', 'produccion']),
    sb.from('app_settings').select('id, content').inFilter('id', ['pagos', 'piezas']),
  ]);
  final cat = {for (final f in r[0]) f['id'] as String: f['content']};
  final set = {for (final f in r[1]) f['id'] as String: f['content']};
  return DatosTarifario(
    grupos: productos(marca: cat['marca'], web: cat['web'], produccion: cat['produccion']),
    reglas: Reglas.desde(pagosGuardados: set['pagos'], piezasGuardadas: set['piezas'], marca: cat['marca']),
  );
});

Color _color(String? css) => switch (css) {
      'var(--yellow)' => RkColors.amarillo,
      'var(--blue)' => RkColors.azul,
      'var(--pink)' => RkColors.rosa,
      _ => RkColors.lila,
    };

/// 12 · Tarifario: todo lo que se vende a la mano, con «Tu pago» (lo que se lleva quien mira) y las piezas de cada plan.
class TarifarioPage extends ConsumerStatefulWidget {
  const TarifarioPage({super.key});

  @override
  ConsumerState<TarifarioPage> createState() => _TarifarioPageState();
}

class _TarifarioPageState extends ConsumerState<TarifarioPage> {
  String _tab = 'todo';
  bool _buscando = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(tarifarioProvider);
    final perfil = ref.watch(perfilProvider).value;
    final d = async.value;

    final barra = RkBarraGrande(
      titulo: 'Tarifario',
      indice: '12',
      atras: Navigator.canPop(context),
      acciones: [
        IconButton(
          tooltip: _buscando ? 'Cerrar búsqueda' : 'Buscar',
          icon: Icon(_buscando ? Symbols.close_sharp : Symbols.search_sharp),
          onPressed: () => setState(() => (_buscando = !_buscando, _q = _buscando ? _q : '')),
        ),
        IconButton(tooltip: 'Actualizar', icon: const Icon(Symbols.refresh_sharp), onPressed: () => ref.invalidate(tarifarioProvider)),
      ],
    );
    if (d == null) {
      final cuerpo = async.hasError
          ? (async.error is SinPermiso ? RkSinPermiso(onIrAHoy: () => context.go('/hoy')) : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(tarifarioProvider)))
          : const RkEsqueleto();
      return CustomScrollView(slivers: [barra, SliverToBoxAdapter(child: cuerpo)]);
    }

    final p = partesQueCubre(d.reglas.pagos, yo: perfil?.id ?? '', esAdmin: perfil?.esAdmin == true);
    final rotuloPago = p.admin ? 'Paga al manager' : 'Tu pago';
    final grupos = filtrarProductos(d.grupos, _tab == 'piezas' ? 'todo' : _tab, _q);

    return RefreshIndicator(
      color: RkColors.rosa,
      onRefresh: () => ref.refresh(tarifarioProvider.future),
      child: CustomScrollView(slivers: [
        barra,
        if (_buscando)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
              child: TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(hintText: 'Buscar: «reel», «pauta», «fotos», «videoclip»…', prefixIcon: Icon(Symbols.search_sharp)),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 60,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6), children: [
              for (final (k, n) in pestanasTarifario) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(n), selected: _tab == k, onSelected: (_) => setState(() => _tab = k))),
            ]),
          ),
        ),
        if (_tab == 'piezas')
          SliverToBoxAdapter(child: _Piezas(r: d.reglas))
        else ...[
          if (grupos.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(RkSpace.g), child: Text('Nada con ese nombre.', style: RkType.body.copyWith(color: c.texto2)))),
          for (final g in grupos)
            SliverList.list(children: [
              _Encabezado(g: g),
              for (final it in g.items) _Fila(g: g, it: it, r: d.reglas, mias: p.mias, rotulo: rotuloPago),
            ]),
          SliverToBoxAdapter(child: _ComoSePaga()),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 48)),
      ]),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.g});
  final Grupo g;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 24, RkSpace.g, 8),
      child: Row(children: [
        if (g.color != null) ...[Container(width: 8, height: 8, color: _color(g.color)), const SizedBox(width: 8)],
        Expanded(child: Text(mayus('${g.titulo}${g.tipo == 'plan' ? ' · mensual' : ''}'), style: RkType.mono12.copyWith(color: c.texto2))),
      ]),
    );
  }
}

class _Fila extends ConsumerWidget {
  const _Fila({required this.g, required this.it, required this.r, required this.mias, required this.rotulo});
  final Grupo g;
  final Map<String, dynamic> it;
  final Reglas r;
  final List<String> mias;
  final String rotulo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final plan = g.tipo == 'plan';
    String? pago;
    if (mias.isNotEmpty) {
      if (plan) {
        double s(bool grab) => pagoDePlan(r, mias, '${it['catKey']}', '${it['name']}', grab).fold(0.0, (t, x) => t + x.$2);
        final a = s(false), b = s(true);
        pago = a == 0 && b == 0 ? null : '$rotulo ${pesos(a)} – ${pesos(b)} / mes';
      } else {
        final x = pagoDeItem(r, mias, it);
        pago = x == null ? null : '$rotulo ${pesos(x.total)} una vez';
      }
    }
    return RkFila(
      titulo: '${it['name']}${it['hot'] == true ? ' ★' : ''}',
      onTap: () => mostrarHoja<void>(context, titulo: '${it['name']}', cuerpo: _Detalle(g: g, it: it, r: r, mias: mias, rotulo: rotulo)),
      subtitulo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (jsVerdad(it['detail'])) Text('${it['detail']}', maxLines: 2, overflow: TextOverflow.ellipsis),
        if (!plan && jsVerdad(it['unit'])) Text('${it['unit']}'.toLowerCase(), style: RkType.mono11.copyWith(color: c.texto3)),
        if (pago != null) Text(pago, style: RkType.small.copyWith(color: c.texto, fontWeight: FontWeight.w500)),
      ]),
      final_: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: plan
            ? Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(pesos(n0(it['ed'])), style: RkType.mono12.copyWith(color: c.texto)),
                Text('con grab. ${pesos(n0(it['rec']))}', style: RkType.mono11.copyWith(color: c.texto3)),
              ])
            : Text(n0(it['price']) != 0 ? pesos(n0(it['price'])) : 'a cotizar', style: RkType.mono12.copyWith(color: n0(it['price']) != 0 ? c.texto : c.texto3)),
      ),
    );
  }
}

/// El producto elegido: precios, «Tu pago» por partes y para mandarlo o armar una cotización.
class _Detalle extends ConsumerWidget {
  const _Detalle({required this.g, required this.it, required this.r, required this.mias, required this.rotulo});
  final Grupo g;
  final Map<String, dynamic> it;
  final Reglas r;
  final List<String> mias;
  final String rotulo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final plan = g.tipo == 'plan';
    final resumen = resumenProducto(g, it, pesos);
    Widget fila(String a, String b, {bool fuerte = false}) => Container(
          constraints: const BoxConstraints(minHeight: 40),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [Expanded(child: Text(a, style: (fuerte ? RkType.bodyMedio : RkType.small).copyWith(color: c.texto))), Text(b, style: RkType.mono12.copyWith(color: c.texto))]),
        );
    final cotizar = puedeCotizar(ref.watch(perfilProvider).value);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(jsVerdad(it['detail']) ? '${it['detail']}' : g.titulo, style: RkType.body.copyWith(color: c.texto2)),
      const SizedBox(height: 12),
      if (plan) ...[
        fila('Solo edición', '${pesos(n0(it['ed']))} / mes', fuerte: true),
        fila('Con grabación', '${pesos(n0(it['rec']))} / mes', fuerte: true),
        if (jsVerdad(it['ads'])) fila('Pauta aparte desde', '${pesos(n0(it['ads']))} / mes'),
      ] else
        fila('${it['unit'] ?? ''}'.toLowerCase(), n0(it['price']) != 0 ? pesos(n0(it['price'])) : 'a cotizar', fuerte: true),
      if (mias.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
        if (plan)
          for (final grab in [false, true]) ...[
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(grab ? 'Con grabación' : 'Solo edición', style: RkType.small.copyWith(color: c.texto2))),
            ...() {
              final partes = pagoDePlan(r, mias, '${it['catKey']}', '${it['name']}', grab);
              return partes.isEmpty ? [fila('—', '')] : [for (final (k, v) in partes) fila(k, '${pesos(v)} / mes')];
            }(),
          ]
        else
          ...() {
            final x = pagoDeItem(r, mias, it);
            return x == null ? [fila('—', '')] : [for (final (k, v, pc) in x.partes) fila('$k · ${limpio(pc)} %', '${pesos(v)} una vez')];
          }(),
      ],
      const SizedBox(height: 16),
      if (cotizar)
        FilledButton(
          onPressed: () {
            final mundo = g.tipo == 'web' ? 'web' : g.tipo == 'produccion' ? 'produccion' : 'marca';
            Navigator.pop(context);
            context.push('/cotizaciones/nueva?${Uri(queryParameters: {'titulo': '${it['name']}', 'mundo': mundo}).query}');
          },
          child: const Text('ARMAR COTIZACIÓN'),
        ),
      const SizedBox(height: 8),
      RkAcciones([
        RkAccion('WhatsApp', Symbols.chat_sharp, () => launchUrl(Uri.https('wa.me', '/', {'text': resumen}), mode: LaunchMode.externalApplication), colorIcono: c.ok),
        RkAccion('Copiar', Symbols.content_copy_sharp, () async {
          await Clipboard.setData(ClipboardData(text: resumen));
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✓ Resumen copiado')));
        }),
      ]),
    ]);
  }
}

class _ComoSePaga extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(RkSpace.g, 24, RkSpace.g, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: c.linea2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('CÓMO SE PAGA', style: RkType.mono11.copyWith(color: c.texto3)),
        const SizedBox(height: 6),
        Text(
          'Planes de Redes → el manager cobra cada mes mientras el cliente siga pagando: venta (% del plan), operación (% de la gestión: campañas, publicación, reporte) y una parte de la grabación.',
          style: RkType.small.copyWith(color: c.texto),
        ),
        const SizedBox(height: 6),
        Text('Ventas sueltas → una sola vez: video 8 %, campañas extra 15 % + 32 %, lo demás 5 %. El editor, quien graba y la diseñadora cobran por pieza (09 → Tarifas y pagos).', style: RkType.small.copyWith(color: c.texto)),
      ]),
    );
  }
}

/// «Piezas de cada plan» (piezasViewHTML): de qué está hecho cada plan y si la suma da lo publicado.
class _Piezas extends StatelessWidget {
  const _Piezas({required this.r});
  final Reglas r;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final pz = r.piezas;
    Widget ln(String a, String b, {String? sub}) => Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: a), if (sub != null) TextSpan(text: '  $sub', style: RkType.mono11.copyWith(color: c.texto3))]), style: RkType.small.copyWith(color: c.texto))),
            Text(b, style: RkType.mono12.copyWith(color: c.texto)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
        child: Text(
          'De qué está hecho cada plan, con el precio de cada pieza dentro del plan. En la cotización se pueden cambiar o quitar piezas; lo que se agrega aparte va con el precio de la carta del club. Los precios se cambian en la web (09 · Planes y precios → Piezas, solo admin).',
          style: RkType.small.copyWith(color: c.texto2),
        ),
      ),
      for (final x in chequeosPiezas(pz, r.redes)) ...[
        Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: _color(x.categoria['color'] as String?), width: 3))),
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mayus('${x.categoria['name']}'), style: RkType.mono11.copyWith(color: c.texto3)),
            Text('${x.plan['name']}', style: RkType.bodyMedio.copyWith(color: c.texto)),
            const SizedBox(height: 4),
            !x.definido
                ? const RkEtiqueta('Sin piezas definidas', tono: RkTono.accion)
                : x.cuadra
                    ? const RkEtiqueta('✓ Cuadra con el precio publicado', tono: RkTono.ok)
                    : RkEtiqueta('No cuadra · ${x.suma > x.ed ? 'sobran' : 'faltan'} ${pesos((x.suma - x.ed).abs())}', tono: RkTono.accion),
          ]),
        ),
        for (final p in x.partes)
          ln(
            '${n0(p['q']) > 1 ? '${limpio(n0(p['q']))} × ' : ''}${nombrePieza(pz, '${p['k']}')}',
            n0(p['p']) != 0 ? pesos(n0(p['q']) * n0(p['p'])) : 'incluido',
            sub: n0(p['q']) > 1 && n0(p['p']) != 0 ? '${pesos(n0(p['p']))} c/u' : null,
          ),
        ln('Suma · publicado ${pesos(x.ed)}', pesos(x.suma)),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 4, RkSpace.g, 12),
          child: Text('Con grabación: +${pesos(x.rec - x.ed)} = ${pesos(x.rec)}${jsVerdad(x.plan['recText']) ? ' · ${x.plan['recText']}' : ''}', style: RkType.mono11.copyWith(color: c.texto3)),
        ),
      ],
      RkGrupo('Precio de cada pieza dentro de los planes', icono: Symbols.sell_sharp, color: RkColors.amarillo, numero: 1),
      for (final it in (pz['items'] as Map).values.cast<Map>()) ln('${it['name']}', pesos(n0(it['price'])), sub: 'por ${it['unit']}'),
      RkGrupo('Paquetes de videos', icono: Symbols.video_library_sharp, color: RkColors.azul, numero: 2),
      for (final pk in mapas(pz['packs']))
        ln(
          '${pk['name']}',
          pesos(n0(pk['price'])),
          sub: 'sueltos ${pesos(((pk['has'] as Map).entries).fold<double>(0, (s, e) => s + n0(e.value) * n0(((pz['items'] as Map)[e.key] as Map?)?['price'])))}',
        ),
    ]);
  }
}
