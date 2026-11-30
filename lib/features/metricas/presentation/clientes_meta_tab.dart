import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/domain/js.dart';
import '../data/metricas_repo.dart';
import '../domain/metas.dart';

String _num(Object? n) => esCO(n0(n));

/// Clientes (metaClients de la web): sus cuentas de Meta y resultados. Conectar o editar una cuenta (y su token
/// secreto) se hace en la web: decisión de la auditoría, la app nunca lee ni escribe tokens.
class ClientesMetaTab extends ConsumerStatefulWidget {
  const ClientesMetaTab({super.key});

  @override
  ConsumerState<ClientesMetaTab> createState() => _ClientesMetaTabState();
}

class _ClientesMetaTabState extends ConsumerState<ClientesMetaTab> {
  String? _cuenta;
  String? _msg;
  bool _sincronizando = false;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(cuentasClientesProvider);
    final admin = ref.watch(perfilProvider).value?.esAdmin == true;
    final dias = ref.watch(diasMetricasProvider);
    final cuentas = async.value;
    if (cuentas == null) {
      return async.hasError
          ? RkError(
              mensaje: RegExp('meta_|relation|column').hasMatch('${async.error}') ? 'Falta correr supabase/fase11.sql en Supabase.' : textoDeError(async.error),
              onReintentar: () => ref.invalidate(cuentasClientesProvider),
            )
          : const RkEsqueleto(filas: 3);
    }
    if (cuentas.isEmpty) {
      return const RkVacio(
        antes: 'Ningún cliente',
        rosa: 'conectado.',
        texto: 'Conectar la cuenta publicitaria de un cliente se hace en la web (11 · Métricas → Clientes). Ahí verás su alcance, resultados, gasto y costo por resultado.',
      );
    }
    final sel = cuentas.where((a) => a['id'] == _cuenta).firstOrNull ?? cuentas.first;
    final resumen = ref.watch(resumenClienteProvider(sel['id'] as String));

    String estado(Map a) => jsVerdad(a['last_error'])
        ? '⚠ con error'
        : a['last_sync'] != null
        ? '✓ ${() {
            final x = DateTime.parse('${a['last_sync']}').toLocal();
            return '${fechaCorta(x)} ${horaCorta(x)}';
          }()}'
        : 'sin datos aún';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () async {
            final x = await elegirEnHoja<String>(
              context,
              titulo: 'Cuenta del cliente',
              opciones: [for (final a in cuentas) (a['id'] as String, '${a['name']} · ${estado(a)}${a['show_in_portal'] == true ? ' · en su portal' : ''}')],
              actual: sel['id'] as String,
            );
            if (x != null) setState(() => (_cuenta = x, _msg = null));
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 10, 12, 10),
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: c.linea)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CUENTA · ${cuentas.length}', style: RkType.mono11.copyWith(color: c.texto3)),
                      Text('${sel['name']}', style: RkType.bodyMedio.copyWith(color: c.texto)),
                      Text(
                        [
                          sel['ad_account_id'],
                          if (jsVerdad(sel['pixel_id'])) 'píxel ${sel['pixel_id']}',
                          if (jsVerdad(sel['page_name'])) sel['page_name'],
                          estado(sel),
                          if (sel['show_in_portal'] == true) 'en su portal',
                        ].join(' · '),
                        style: RkType.mono11.copyWith(color: c.texto2),
                      ),
                    ],
                  ),
                ),
                Icon(Symbols.expand_more_sharp, size: 20, color: c.texto3),
              ],
            ),
          ),
        ),
        if (jsVerdad(sel['last_error']))
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Text('${sel['last_error']}', style: RkType.small.copyWith(color: c.rosaTexto)),
          ),
        if (admin)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _sincronizando
                      ? null
                      : () async {
                          setState(() => (_sincronizando = true, _msg = 'Trayendo los datos de Meta…'));
                          final r = await ref.read(metricasRepoProvider).actualizarMeta(cuenta: sel['id'] as String);
                          if (!mounted) return;
                          setState(() => (_sincronizando = false, _msg = r));
                          if (r.startsWith('✓')) {
                            ref.invalidate(cuentasClientesProvider);
                            ref.invalidate(resumenClienteProvider(sel['id'] as String));
                          }
                        },
                  icon: const Icon(Symbols.sync_sharp, size: 18),
                  label: const Text('ACTUALIZAR AHORA'),
                ),
              ],
            ),
          ),
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2)),
          ),
        if (resumen.value == null)
          resumen.hasError ? RkError(mensaje: textoDeError(resumen.error)) : const RkEsqueleto(filas: 3)
        else
          _Resumen(s: resumen.value!, dias: dias),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
          child: Text(
            'Conectar otro cliente o cambiar la conexión (y su token) se hace en la web: un token secreto no se escribe desde el celular.',
            style: RkType.small.copyWith(color: c.texto3),
          ),
        ),
      ],
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.s, required this.dias});
  final Map<String, dynamic> s;
  final int dias;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final resultados = n0(s['leads']) + n0(s['messages']);
    final semanas = mapas(s['weeks']);
    final tope = semanas.fold<double>(1, (m, w) => n0(w['results']) > m ? n0(w['results']) : m);
    Widget kpi(String r, String v, String pie, {bool oscuro = false}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oscuro ? c.s2 : null,
        border: Border.all(color: c.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(mayus(r), style: RkType.mono11.copyWith(color: c.texto3)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(v, style: RkType.cifraGrande.copyWith(color: c.texto)),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(RkSpace.g),
          child: GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.45,
            children: [
              kpi('Alcance', _num(s['reach']), '${_num(s['impressions'])} impresiones'),
              kpi('Resultados', esCO(resultados), '${_num(s['leads'])} clientes potenciales · ${_num(s['messages'])} mensajes'),
              kpi('Gasto', pesos(jsRound(n0(s['spend']))), '${_num(s['clicks'])} clics'),
              kpi('Costo por resultado', resultados != 0 ? pesos(jsRound(n0(s['spend']) / resultados)) : '—', 'últimos $dias días', oscuro: true),
            ],
          ),
        ),
        RkGrupo('Resultados por semana', icono: Symbols.bar_chart_sharp, color: RkColors.azul, numero: 1),
        if (semanas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(RkSpace.g),
            child: Text('Sin datos en este periodo.', style: RkType.body.copyWith(color: c.texto2)),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
            child: SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final w in semanas)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(_num(w['results']), style: RkType.mono11.copyWith(color: c.texto)),
                            const SizedBox(height: 2),
                            FractionallySizedBox(
                              widthFactor: .7,
                              child: Container(height: 90 * (n0(w['results']) / tope).clamp(.04, 1), color: RkColors.rosa),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              fechaCorta(DateTime.parse('${w['week']}')),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: RkType.mono11.copyWith(color: c.texto3, fontSize: 9),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        RkGrupo('Anuncios con mejor resultado', icono: Symbols.star_sharp, color: RkColors.amarillo, numero: 2),
        if (mapas(s['ads']).isEmpty)
          Padding(
            padding: const EdgeInsets.all(RkSpace.g),
            child: Text('Sin anuncios en este periodo.', style: RkType.body.copyWith(color: c.texto2)),
          ),
        for (final a in mapas(s['ads']).take(8))
          RkFila(
            titulo: jsVerdad(a['ad_name']) ? '${a['ad_name']}' : '—',
            subtitulo: Text('${a['campaign_name'] ?? ''}'),
            final_: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text('${esCO(n0(a['leads']) + n0(a['messages']))} · ${pesos(n0(a['spend']))}', style: RkType.mono12.copyWith(color: c.texto)),
            ),
          ),
      ],
    );
  }
}
