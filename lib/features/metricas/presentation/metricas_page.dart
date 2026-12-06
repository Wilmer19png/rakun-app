import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/sync/datos.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/domain/js.dart';
import '../data/metricas_repo.dart';
import '../domain/campanas.dart';
import '../domain/metas.dart';
import 'campanas_tab.dart';
import 'clientes_meta_tab.dart';
import 'glosario.dart';

const _paginas = {
  'index.html': 'Inicio',
  'marca.html': 'Redes',
  'produccion.html': 'Producción',
  'web.html': 'Web y apps',
  'libreria.html': 'Librería de formatos',
  'trabajo.html': 'Todos los proyectos',
  'cotizacion.html': 'Cotización (cliente)',
};
const _botones = {'inicio': 'Portada', 'planes': 'Planes', 'extras': 'Carta del club', 'libreria': 'Librería', 'contacto': 'Contacto'};

/// pageName de la web.
String nombrePagina(Object? p) {
  final s = '${p ?? ''}';
  if (_paginas.containsKey(s)) return _paginas[s]!;
  if (s.startsWith('proyecto.html?p=')) return 'Proyecto · ${s.substring(16).replaceAll('-', ' ')}';
  return s.isEmpty ? '—' : s;
}

(String, Color) _eleccion(Object? label) => switch ('$label') {
  'Redes' => ('Redes', RkColors.amarillo),
  'Produccion' => ('Producción', RkColors.azul),
  'Web' => ('Web y apps', RkColors.rosa),
  'SoloMirar' => ('Solo mirar', RkColors.lila),
  _ => ('$label', RkColors.navy),
};

String _num(Object? n) => esCO(n0(n));

/// 11 · Métricas (viewMetrics): RAKÜN (la página y las ventas), Clientes (sus cuentas de Meta) y Campañas
/// (por campaña, con su seguimiento). La «?» abre el glosario.
class MetricasPage extends ConsumerStatefulWidget {
  const MetricasPage({super.key});

  @override
  ConsumerState<MetricasPage> createState() => _MetricasPageState();
}

class _MetricasPageState extends ConsumerState<MetricasPage> {
  int _tab = 0; // 0 RAKÜN · 1 Clientes · 2 Campañas

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(metricasProvider);
    final dias = ref.watch(diasMetricasProvider);
    final d = async.value;

    final barra = RkBarraGrande(
      titulo: 'Métricas',
      indice: '11',
      atras: Navigator.canPop(context),
      acciones: [
        IconButton(
          tooltip: 'Qué significa cada métrica',
          icon: const Icon(Symbols.help_sharp),
          onPressed: () => mostrarGlosario(context, d?.metricas ?? metricasBase()),
        ),
        IconButton(
          tooltip: 'Actualizar',
          icon: const Icon(Symbols.refresh_sharp),
          onPressed: () {
            ref.invalidate(metricasProvider);
            ref.invalidate(cuentasClientesProvider);
          },
        ),
      ],
    );

    Widget pestanas() => Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.linea)),
      ),
      child: Row(
        children: [
          for (final (i, t) in const [(0, 'RAKÜN'), (1, 'Clientes'), (2, 'Campañas')])
            Expanded(
              child: Semantics(
                selected: i == _tab,
                button: true,
                child: InkWell(
                  onTap: () => setState(() => _tab = i),
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: i == _tab ? RkColors.rosa : Colors.transparent, width: 3)),
                    ),
                    child: Text(t, style: RkType.bodyMedio.copyWith(color: i == _tab ? c.texto : c.texto2)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    Widget periodo() => SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6),
        children: [
          for (final (x, n) in const [(7, '7 días'), (30, '30 días'), (365, 'Este año')])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text(n), selected: dias == x, onSelected: (_) => ref.read(diasMetricasProvider.notifier).poner(x)),
            ),
        ],
      ),
    );

    Widget cuerpo;
    if (_tab == 1) {
      cuerpo = const ClientesMetaTab();
    } else if (d == null) {
      cuerpo = async.hasError
          ? (async.error is SinPermiso
                ? RkSinPermiso(onIrAHoy: () => context.go('/hoy'))
                : RkError(mensaje: _faltaFase(async.error), onReintentar: () => ref.invalidate(metricasProvider)))
          : const RkEsqueleto();
    } else {
      cuerpo = _tab == 0 ? _Rakun(d: d, alVerCampanas: () => setState(() => _tab = 2)) : CampanasTab(d: d);
    }

    return RefreshIndicator(
      color: RkColors.rosa,
      onRefresh: () async {
        ref.invalidate(metricasProvider);
        ref.invalidate(cuentasClientesProvider);
        await ref.read(metricasProvider.future).catchError((_) => d!);
      },
      child: CustomScrollView(
        slivers: [
          barra,
          SliverToBoxAdapter(child: pestanas()),
          SliverToBoxAdapter(child: periodo()),
          if (async.isLoading && d != null) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2, color: RkColors.rosa)),
          SliverToBoxAdapter(child: cuerpo),
          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
    );
  }
}

String _faltaFase(Object? e) {
  final t = textoDeError(e);
  return RegExp('metrics_summary|page_events').hasMatch('$e') ? 'Falta correr supabase/fase9.sql en Supabase.' : t;
}

/* ---------- RAKÜN: la página y las ventas ---------- */
class _Rakun extends StatelessWidget {
  const _Rakun({required this.d, required this.alVerCampanas});
  final DatosMetricas d;
  final VoidCallback alVerCampanas;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final m = d.resumen;
    final wa = d.whatsapp;
    final plata = d.conPlata;
    final visitas = n0(m['visitors']) != 0 ? n0(m['visitors']) : n0(m['views']);
    final tasa = n0(m['views']) != 0 ? n0(m['leads']) / (visitas < 1 ? 1 : visitas) * 100 : 0;
    final enviadas = n0(m['quotes_sent']), ganadas = n0(m['quotes_won']);
    final paginas = mapas(m['pages']);
    final tope = paginas.fold<double>(1, (s, p) => n0(p['n']) > s ? n0(p['n']) : s);
    final picks = mapas(m['picks']);
    final totalPicks = picks.fold<double>(0, (s, p) => s + n0(p['n']));
    // «Por anuncio» (el diseño): los que más gastaron, con su costo por solicitud
    final porAnuncio = ordenEstable(
      d.anuncios.where((a) => a['spend'] != null || n0(a['leads']) > 0),
      (a, b) => (n0(b['spend']) - n0(a['spend'])).sign.toInt(),
    ).take(5).toList();

    Widget kpi(String rotulo, String valor, String pie, {bool oscuro = false}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oscuro ? c.s2 : null,
        border: Border.all(color: c.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(valor, style: RkType.cifraGrande.copyWith(color: c.texto)),
          ),
          Text(
            pie,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: RkType.small.copyWith(color: c.texto2),
          ),
        ],
      ),
    );
    Widget ref(String a, String b, {String? sub}) => Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.linea)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: a),
                  if (sub != null && sub.isNotEmpty)
                    TextSpan(
                      text: '  $sub',
                      style: RkType.mono11.copyWith(color: c.texto3),
                    ),
                ],
              ),
              style: RkType.small.copyWith(color: c.texto),
            ),
          ),
          const SizedBox(width: 8),
          Text(b, style: RkType.mono12.copyWith(color: c.texto)),
        ],
      ),
    );
    Widget vacio(String t) => Padding(
      padding: const EdgeInsets.all(RkSpace.g),
      child: Text(t, style: RkType.body.copyWith(color: c.texto2)),
    );
    Widget sub(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 6),
      child: Text(mayus(t), style: RkType.mono11.copyWith(color: c.texto3)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 12),
          child: GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.45,
            children: [
              kpi('Visitas', _num(m['views']), '${_num(m['visitors'])} personas'),
              kpi('Solicitudes', _num(m['leads']), '${esCO(tasa, dec: 1)} % de las personas'),
              kpi(
                'WhatsApp',
                wa != null ? _num(wa['total']) : '—',
                wa != null ? '${_num(wa['people'])} personas · ${_num(wa['from_ads'])} de anuncios' : 'falta la fase 16',
              ),
              kpi('Cotizaciones', esCO(enviadas), '${esCO(ganadas)} aceptadas${enviadas != 0 ? ' · ${jsRound(ganadas / enviadas * 100).toInt()} %' : ''}'),
              kpi('Vendido', plata ? grandeCO(n0(m['sold_total'])) : '—', plata ? 'con anticipo o pagadas' : 'solo quien ve plata'),
              kpi('Cobrado', plata ? grandeCO(n0(m['paid'])) : '—', plata ? 'pagos registrados' : 'solo quien ve plata', oscuro: true),
            ],
          ),
        ),
        if (porAnuncio.isNotEmpty) ...[
          RkGrupo('Por anuncio', accion: 'CAMPAÑAS', onAccion: alVerCampanas, icono: Symbols.campaign_sharp, color: RkColors.rosa),
          for (final a in porAnuncio)
            RkFila(
              titulo: esIdMeta(a['ad']) ? 'Anuncio ID ${a['ad']}' : (jsVerdad(a['ad']) ? '${a['ad']}' : '${a['campaign'] ?? '—'}'),
              onTap: alVerCampanas,
              subtitulo: Text(
                '${_num(a['leads'])} ${n0(a['leads']) == 1 ? 'solicitud' : 'solicitudes'} · ${a['spend'] != null ? 'gasto ${pesos(n0(a['spend']))}' : 'sin gasto de Meta'}',
              ),
              final_: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(valor(d.metricas, 'cpl', calcular(a)['cpl']), style: RkType.mono12.copyWith(color: c.texto)),
                    const SizedBox(height: 4),
                    ChipSemaforo(semaforo(d.metricas, 'cpl', calcular(a)['cpl'])),
                  ],
                ),
              ),
            ),
        ],
        RkGrupo('Páginas más vistas', icono: Symbols.web_sharp, color: RkColors.azul),
        if (paginas.isEmpty) vacio('Aún no hay visitas en este periodo.'),
        for (final p in paginas)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(nombrePagina(p['path']), style: RkType.small.copyWith(color: c.texto)),
                    ),
                    Text(_num(p['n']), style: RkType.mono12.copyWith(color: c.texto)),
                  ],
                ),
                const SizedBox(height: 4),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (n0(p['n']) / tope).clamp(.02, 1),
                  child: Container(height: 6, color: RkColors.rosa),
                ),
              ],
            ),
          ),
        RkGrupo('¿Qué buscas? · qué eligen al entrar', icono: Symbols.search_sharp, color: RkColors.amarillo),
        if (totalPicks == 0)
          vacio('Aún nadie ha elegido en este periodo.')
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 8),
            child: Row(
              children: [
                for (final p in picks)
                  Expanded(
                    flex: n0(p['n']).toInt().clamp(1, 1 << 30),
                    child: Container(height: 14, color: _eleccion(p['label']).$2),
                  ),
              ],
            ),
          ),
          for (final p in picks) ref(_eleccion(p['label']).$1, '${jsRound(n0(p['n']) / totalPicks * 100).toInt()} %', sub: _num(p['n'])),
        ],
        sub('El embudo'),
        for (final (n, v) in [('Personas', m['visitors']), ('Solicitudes', m['leads']), ('Cotizadas', m['quotes_sent']), ('Aceptadas', m['quotes_won'])])
          ref(n, _num(v)),
        if (mapas(m['refs']).isNotEmpty) ...[sub('De dónde llegan'), for (final r in mapas(m['refs'])) ref('${r['ref']}', _num(r['n']))],
        RkGrupo('WhatsApp · quién nos escribe', icono: Symbols.chat_sharp, color: RkColors.lila),
        if (wa == null)
          vacio('Falta correr supabase/fase16.sql en Supabase para contar los clics en WhatsApp.')
        else if (n0(wa['total']) == 0)
          vacio('Nadie ha abierto WhatsApp desde la página en este periodo.')
        else ...[
          sub('Desde qué página'),
          for (final x in mapas(wa['pages'])) ref(nombrePagina(x['path']), _num(x['n'])),
          sub('Desde qué botón'),
          for (final x in mapas(wa['buttons'])) ref(_botones['${x['label']}'] ?? '${x['label']}', _num(x['n'])),
          sub('Desde qué anuncio'),
          if (mapas(wa['ads']).isEmpty) vacio('Ninguno desde anuncios.'),
          for (final x in mapas(wa['ads'])) ref(plano(x['ad']).isEmpty ? '—' : plano(x['ad']), _num(x['n']), sub: plano(x['campaign'])),
          sub('Los últimos'),
          for (final x in mapas(wa['recent']))
            ref('${nombrePagina(x['path'])} · ${_botones['${x['label']}'] ?? x['label'] ?? ''}', () {
              final t = DateTime.parse('${x['created_at']}').toLocal();
              return '${fechaCorta(t)} ${horaCorta(t)}';
            }(), sub: jsVerdad(x['ad']) ? '▸ ${plano(x['ad'])}' : null),
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Text(
              'Cada botón manda un mensaje distinto, así también lo sabes al leer el WhatsApp. Es el clic en el botón: si la persona no envía el mensaje, igual cuenta.',
              style: RkType.small.copyWith(color: c.texto3),
            ),
          ),
        ],
        RkGrupo('Planes más pedidos', icono: Symbols.trending_up_sharp, color: RkColors.azul),
        if (mapas(m['lead_plans']).isEmpty) vacio('Sin solicitudes en este periodo.'),
        for (final p in mapas(m['lead_plans'])) ref('${p['plan'] ?? '—'}', _num(p['n'])),
        RkGrupo('Planes más vendidos', icono: Symbols.workspace_premium_sharp, color: RkColors.amarillo),
        if (!plata)
          vacio('Solo quien ve plata.')
        else if (mapas(m['sold_plans']).isEmpty)
          vacio('Sin ventas de planes en este periodo.')
        else
          for (final p in mapas(m['sold_plans'])) ref('${p['plan']}', grandeCO(n0(p['total'])), sub: '× ${_num(p['n'])}'),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 20, RkSpace.g, 0),
          child: Text('Página: contador propio sin cookies · Gestor: solicitudes, cotizaciones y pagos', style: RkType.mono11.copyWith(color: c.texto3)),
        ),
      ],
    );
  }
}
