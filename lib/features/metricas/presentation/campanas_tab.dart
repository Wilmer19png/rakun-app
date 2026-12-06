import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/domain/js.dart';
import '../data/metricas_repo.dart';
import '../domain/campanas.dart';
import '../domain/metas.dart';
import 'glosario.dart';
import 'seguimiento.dart';

const utmParametros = 'utm_source=meta&utm_medium=pauta&utm_campaign={{campaign.name}}&utm_content={{ad.name}}';
const _estadosLead = {'nueva': 'Nueva', 'contactado': 'Contactado', 'reunion': 'Reunión', 'propuesta': 'Propuesta', 'ganado': 'Ganado', 'perdido': 'Perdido'};

String _num(Object? n) => esCO(n0(n));

/// «Por campaña» (metaAdsHTML + campaignsHTML de la web): los 8 indicadores con su semáforo, las campañas
/// (conjuntos → anuncios → quién llenó el formulario) y el seguimiento de cada una.
class CampanasTab extends ConsumerStatefulWidget {
  const CampanasTab({super.key, required this.d});
  final DatosMetricas d;

  @override
  ConsumerState<CampanasTab> createState() => _CampanasTabState();
}

class _CampanasTabState extends ConsumerState<CampanasTab> {
  final _abiertas = <String>{};
  final _seg = <String>{}; // campañas con la pestaña «Seguimiento» abierta
  final _cerrados = <String>{}; // conjuntos cerrados
  bool _sembrado = false;
  String? _msg;
  bool _sincronizando = false;

  Future<void> _actualizar() async {
    setState(() => (_sincronizando = true, _msg = 'Trayendo los datos de Meta…'));
    final r = await ref.read(metricasRepoProvider).actualizarMeta();
    if (!mounted) return;
    setState(() => (_sincronizando = false, _msg = r));
    if (r.startsWith('✓')) ref.invalidate(metricasProvider);
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final d = widget.d;
    final m = d.metricas;
    final perfil = ref.watch(perfilProvider).value;
    final admin = perfil?.esAdmin == true;
    final prefs = ref.watch(prefsCampanasProvider).value;
    final ads = d.anuncios;
    final orden = prefs?.orden ?? 'recientes';
    final fijadas = prefs?.fijadas('rakun') ?? const <String>[];
    final grupos = ordenarCampanas(agrupar(ads), orden, fijadas);
    if (!_sembrado && grupos.isNotEmpty) {
      _abiertas.add(grupos.first.nombre); // de entrada, la primera campaña abierta
      _sembrado = true;
    }

    // los totales de todos los anuncios
    double suma(String f) => ads.fold(0.0, (s, a) => s + n0(a[f]));
    final conMeta = ads.any((a) => a['spend'] != null);
    final t = <String, dynamic>{
      'spend': conMeta ? suma('spend') : null,
      for (final f in ['reach', 'impressions', 'clicks', 'link_clicks', 'video_3s', 'thruplay', 'visitors', 'leads', 'won', 'sold']) f: suma(f),
    };
    final v = calcular(t);
    final lc = n0(t['link_clicks']) != 0 ? n0(t['link_clicks']) : n0(t['clicks']);
    final tiles = [
      ('cpm', 'Meta', '${_num(t['impressions'])} impresiones'),
      ('hook', 'Meta', 'frenaron el scroll 3 s'),
      ('hold', 'Meta', 'vieron hasta el final'),
      ('ctr', 'Meta', '${esCO(lc)} clics al enlace'),
      ('cpc', 'Meta', 'por cada clic a la web'),
      ('conv', 'Gestor', '${_num(t['leads'])} de ${_num(t['visitors'])} personas'),
      ('cpl', '', conMeta ? 'gasto ${pesos(n0(t['spend']))}' : 'gasto ÷ formularios'),
      ('freq', 'Meta', 'alcance ${_num(t['reach'])}'),
    ];
    final sinc = d.resumen['meta_synced'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sinc != null
                      ? 'Meta actualizado: ${() {
                          final x = DateTime.parse('$sinc').toLocal();
                          return '${fechaCorta(x)} ${horaCorta(x)}';
                        }()}'
                      : 'Meta aún sin conectar',
                  style: RkType.mono11.copyWith(color: c.texto3),
                ),
              ),
              if (admin)
                OutlinedButton.icon(
                  onPressed: _sincronizando ? null : _actualizar,
                  icon: const Icon(Symbols.sync_sharp, size: 18),
                  label: const Text('ACTUALIZAR AHORA'),
                ),
            ],
          ),
        ),
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
            child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2)),
          ),
        if (ads.isEmpty)
          _SinAnuncios()
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final s in ['ok', 'mid', 'bad']) ChipSemaforo(s),
                TextButton.icon(
                  onPressed: () => mostrarGlosario(context, m),
                  icon: const Icon(Symbols.help_sharp, size: 18),
                  label: const Text('¿QUÉ SIGNIFICA?'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
            child: GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: [
                for (final (k, src, pie) in tiles)
                  InkWell(
                    onTap: () => mostrarExplicacion(context, m, k, v[k]),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
                      decoration: BoxDecoration(border: Border.all(color: semaforo(m, k, v[k]) == 'bad' ? RkColors.rosa : c.linea)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  mayus('${m[k]!.nombre}${src.isEmpty ? '' : ' · $src'}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: RkType.mono11.copyWith(color: c.texto3),
                                ),
                              ),
                              Icon(Symbols.info_sharp, size: 16, color: c.texto3),
                            ],
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(valor(m, k, v[k]), style: RkType.cifraGrande.copyWith(color: c.texto)),
                          ),
                          Text(
                            pie,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RkType.small.copyWith(color: c.texto2),
                          ),
                          ChipSemaforo(semaforo(m, k, v[k])),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 4),
              children: [
                Center(
                  child: Text('ORDENAR  ', style: RkType.mono11.copyWith(color: c.texto3)),
                ),
                for (final e in ordenesCampana.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: orden == e.key,
                      onSelected: prefs == null
                          ? null
                          : (_) async {
                              await prefs.ponerOrden(e.key);
                              setState(() {});
                            },
                    ),
                  ),
              ],
            ),
          ),
          for (final g in grupos) _campana(context, g, prefs, fijadas),
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
            child: Text(
              '«Formularios» y «Ventas» salen del gestor, no de Meta · el gancho y la retención solo aplican a videos.',
              style: RkType.small.copyWith(color: c.texto3),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: utmParametros));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✓ Parámetros de URL copiados')));
              },
              icon: const Icon(Symbols.content_copy_sharp, size: 18),
              label: const Text('COPIAR PARÁMETROS DE URL'),
            ),
          ),
          if (d.leads.isNotEmpty) ...[
            RkGrupo('Últimos formularios desde anuncios', icono: Symbols.contact_page_sharp, color: RkColors.azul),
            for (final x in d.leads.take(12)) _FilaLead(x: x, conAnuncio: true),
          ] else if (d.leadsOcultos)
            Padding(
              padding: const EdgeInsets.all(RkSpace.g),
              child: Text(
                'Los nombres de quienes llenaron el formulario solo los ve quien tiene acceso a 01 Solicitudes.',
                style: RkType.small.copyWith(color: c.texto3),
              ),
            ),
        ],
      ],
    );
  }

  Widget _campana(BuildContext context, Campana g, PrefsCampanas? prefs, List<String> fijadas) {
    final c = RkColors.of(context);
    final d = widget.d;
    final m = d.metricas;
    final abierta = _abiertas.contains(g.nombre);
    final seg = _seg.contains(g.nombre) && !g.sinNombre;
    final fu = d.seguimiento.where((f) => (f['campaign'] ?? '') == (g.sinNombre ? '' : g.nombre)).toList();
    final pend = pendientes(fu);
    final atrasadas = fu.where((f) => f['done_at'] == null && f['kind'] != 'regla' && (venceDe(f, g.primero)?.isBefore(reloj()) ?? false)).length;
    final dia = diaDeCampana(g);
    final estado = estadoDeCampana(g);
    final x = calcular(g.t);
    final fijada = fijadas.indexOf(g.nombre);

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.linea)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => abierta ? _abiertas.remove(g.nombre) : _abiertas.add(g.nombre)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(abierta ? Symbols.remove_sharp : Symbols.add_sharp, size: 20, color: c.texto2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.sinNombre ? 'Sin campaña identificada' : '${fijada != -1 ? '★ ' : ''}${g.nombre}',
                          style: RkType.bodyMedio.copyWith(color: c.texto),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (g.sinNombre)
                              Text('Visitas con el ID de Meta o sin parámetros de URL', style: RkType.small.copyWith(color: c.texto2))
                            else ...[
                              RkEtiqueta(estado, tono: estado == 'Activa' ? RkTono.ok : RkTono.apagada),
                              Text(
                                dia != null ? 'Día $dia · arrancó el ${fechaCorta(DateTime.parse(g.primero!))}' : 'aún sin gasto en Meta',
                                style: RkType.small.copyWith(color: c.texto2),
                              ),
                            ],
                            if (pend > 0)
                              Text(
                                '$pend ${pend == 1 ? 'pendiente' : 'pendientes'}${atrasadas > 0 ? ' · $atrasadas ${atrasadas == 1 ? 'atrasada' : 'atrasadas'}' : ''}',
                                style: RkType.small.copyWith(color: atrasadas > 0 ? c.rosaTexto : c.texto, fontWeight: FontWeight.w500),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _Fila8(t: g.t, x: x, m: m),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (abierta) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
              child: Row(
                children: [
                  if (!g.sinNombre)
                    Expanded(
                      child: SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(shape: const RoundedRectangleBorder(), minimumSize: const Size(0, 44)),
                        segments: [
                          ButtonSegment(value: false, label: Text('Anuncios ${g.anuncios.length}')),
                          ButtonSegment(value: true, label: Text('Seguimiento${pend > 0 ? ' $pend' : ''}')),
                        ],
                        selected: {seg},
                        onSelectionChanged: (s) => setState(() => s.first ? _seg.add(g.nombre) : _seg.remove(g.nombre)),
                      ),
                    ),
                  if (!g.sinNombre && prefs != null)
                    IconButton(
                      tooltip: fijada != -1 ? 'Quitar de arriba' : 'Fijar arriba',
                      icon: Icon(fijada != -1 ? Symbols.star_sharp : Symbols.star_outline_sharp, fill: fijada != -1 ? 1 : 0),
                      onPressed: () async {
                        final p = fijadas.where((n) => n != g.nombre).toList();
                        if (fijada == -1) p.add(g.nombre);
                        await prefs.ponerFijadas('rakun', p);
                        setState(() {});
                      },
                    ),
                ],
              ),
            ),
            if (seg)
              SeguimientoCampana(campana: g, tareas: fu, leads: d.leads, metricas: m, faltaFase: d.seguimientoFalta)
            else
              for (final s in g.conjuntos.values) ...[
                InkWell(
                  onTap: () => setState(
                    () =>
                        _cerrados.contains('${g.nombre}|${s.nombre}') ? _cerrados.remove('${g.nombre}|${s.nombre}') : _cerrados.add('${g.nombre}|${s.nombre}'),
                  ),
                  child: Container(
                    color: c.s2,
                    padding: const EdgeInsets.fromLTRB(RkSpace.g + 8, 10, RkSpace.g, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_cerrados.contains('${g.nombre}|${s.nombre}') ? Symbols.add_sharp : Symbols.remove_sharp, size: 16, color: c.texto3),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                s.nombre,
                                style: RkType.small.copyWith(color: c.texto, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        _Fila8(t: s.t, x: calcular(s.t), m: m),
                      ],
                    ),
                  ),
                ),
                if (!_cerrados.contains('${g.nombre}|${s.nombre}'))
                  for (final a in s.anuncios) _Anuncio(a: a, m: m),
              ],
          ],
        ],
      ),
    );
  }
}

/// Las métricas de una fila (gasto, CPM, gancho, CTR, formularios, costo/lead, frecuencia, ventas), en dos renglones.
class _Fila8 extends StatelessWidget {
  const _Fila8({required this.t, required this.x, required this.m});
  final Map t;
  final Map<String, double?> x;
  final Map<String, Metrica> m;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    Widget par(String rotulo, Widget v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$rotulo ', style: RkType.mono11.copyWith(color: c.texto3)),
        v,
      ],
    );
    final txt = RkType.mono11.copyWith(color: c.texto);
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        par('GASTO', Text(t['spend'] != null ? pesos(n0(t['spend'])) : '—', style: txt)),
        par('FORM.', Text('${_num(t['leads'])}${n0(t['whatsapp']) > 0 ? ' +${_num(t['whatsapp'])} WA' : ''}', style: txt)),
        par('C/LEAD', CeldaMetrica(m: m, k: 'cpl', v: x['cpl'], estilo: txt)),
        par('CPM', CeldaMetrica(m: m, k: 'cpm', v: x['cpm'], estilo: txt)),
        par('GANCHO', CeldaMetrica(m: m, k: 'hook', v: x['hook'], estilo: txt)),
        par('CTR', CeldaMetrica(m: m, k: 'ctr', v: x['ctr'], estilo: txt)),
        par('CONV.', CeldaMetrica(m: m, k: 'conv', v: x['conv'], estilo: txt)),
        par('FREC.', CeldaMetrica(m: m, k: 'freq', v: x['freq'], estilo: txt)),
        par('VENTAS', Text(n0(t['won']) > 0 ? '${_num(t['won'])} · ${pesos(n0(t['sold']))}' : '0', style: txt)),
      ],
    );
  }
}

/// Un anuncio (adRowHTML): se abre para ver todas sus métricas y quién llenó el formulario.
class _Anuncio extends StatelessWidget {
  const _Anuncio({required this.a, required this.m});
  final Map<String, dynamic> a;
  final Map<String, Metrica> m;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final lista = (a['list'] as List).cast<Map<String, dynamic>>();
    final esId = esIdMeta(a['ad']);
    final nombre = esId ? 'Anuncio ID ${a['ad']}' : (jsVerdad(a['ad']) ? '${a['ad']}' : '—');
    final sub = esId
        ? 'llegó con el ID · revisa sus parámetros de URL'
        : lista.isNotEmpty
        ? '${lista.length} ${lista.length == 1 ? 'formulario' : 'formularios'}'
        : '${_num(a['visitors'])} llegaron a la web';
    return InkWell(
      onTap: () => mostrarHoja<void>(
        context,
        titulo: nombre,
        cuerpo: _DetalleAnuncio(a: a, m: m),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(RkSpace.g + 8, 10, RkSpace.g, 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.linea)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nombre,
              style: RkType.small.copyWith(color: c.texto, fontWeight: FontWeight.w500),
            ),
            Text(sub, style: RkType.mono11.copyWith(color: esId ? c.rosaTexto : c.texto3)),
            const SizedBox(height: 4),
            _Fila8(t: a, x: calcular(a), m: m),
          ],
        ),
      ),
    );
  }
}

class _DetalleAnuncio extends StatelessWidget {
  const _DetalleAnuncio({required this.a, required this.m});
  final Map<String, dynamic> a;
  final Map<String, Metrica> m;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final x = calcular(a);
    final lista = (a['list'] as List).cast<Map<String, dynamic>>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${a['campaign'] ?? ''}${jsVerdad(a['adset']) ? ' · ${a['adset']}' : ''}', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 8),
        for (final k in m.keys)
          InkWell(
            onTap: () => mostrarExplicacion(context, m, k, x[k]),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.linea)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(m[k]!.largo, style: RkType.small.copyWith(color: c.texto)),
                  ),
                  CeldaMetrica(m: m, k: k, v: x[k]),
                  const SizedBox(width: 4),
                  Icon(Symbols.info_sharp, size: 16, color: c.texto3),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Gasto ${a['spend'] != null ? pesos(n0(a['spend'])) : '—'} · ${_num(a['leads'])} formularios${n0(a['meta_leads']) > 0 && a['meta_leads'] != a['leads'] ? ' (${_num(a['meta_leads'])} en Meta)' : ''} · ${_num(a['won'])} ventas${n0(a['won']) > 0 ? ' · ${pesos(n0(a['sold']))}' : ''}',
          style: RkType.small.copyWith(color: c.texto2),
        ),
        if (lista.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('QUIÉN LLENÓ EL FORMULARIO', style: RkType.mono11.copyWith(color: c.texto3)),
          for (final l in lista) _FilaLead(x: l),
        ],
      ],
    );
  }
}

class _FilaLead extends ConsumerWidget {
  const _FilaLead({required this.x, this.conAnuncio = false});
  final Map<String, dynamic> x;
  final bool conAnuncio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verSolicitudes = puede(ref.watch(perfilProvider).value, 'solicitudes');
    return RkFila(
      titulo: '${x['name']}',
      onTap: verSolicitudes ? () => context.push('/solicitudes/${x['id']}') : null,
      subtitulo: Text(
        [
          '${x['plan'] ?? '—'}',
          if (conAnuncio && jsVerdad(x['utm_content'])) '▸ ${plano(x['utm_content'])}',
          fechaCorta(DateTime.parse('${x['created_at']}').toLocal()),
        ].join(' · '),
      ),
      final_: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: RkEtiqueta(_estadosLead[x['status']] ?? '${x['status']}', tono: x['status'] == 'nueva' ? RkTono.accion : RkTono.neutra),
      ),
    );
  }
}

class _SinAnuncios extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(RkSpace.g),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Aún no hay visitas desde anuncios en este periodo. Para que cada anuncio quede identificado, en el Administrador de anuncios → cada anuncio → Parámetros de URL, pega:',
            style: RkType.body.copyWith(color: c.texto2),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: c.linea2)),
            child: SelectableText(utmParametros, style: RkType.mono11.copyWith(color: c.texto)),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Clipboard.setData(const ClipboardData(text: utmParametros)),
              icon: const Icon(Symbols.content_copy_sharp, size: 18),
              label: const Text('COPIAR'),
            ),
          ),
          Text('Meta cambia solo {{campaign.name}} y {{ad.name}} por los nombres reales.', style: RkType.small.copyWith(color: c.texto3)),
        ],
      ),
    );
  }
}
