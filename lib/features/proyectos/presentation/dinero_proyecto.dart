import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/datos/catalogo_web.dart';
import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/data/cotizaciones_repo.dart';
import '../../cotizaciones/domain/comisiones.dart';
import '../../cotizaciones/domain/js.dart';
import '../../cotizaciones/domain/pagos.dart';
import '../domain/dinero.dart';

/// Lo que se lee para el panel (las mismas consultas que moneyPanel de la web).
class DatosDinero {
  const DatosDinero({required this.proyecto, required this.quote, required this.tareas, required this.pagos, required this.comisiones, required this.reglas});
  final Map<String, dynamic> proyecto;
  final Map<String, dynamic>? quote;
  final List<Map<String, dynamic>> tareas, pagos, comisiones;
  final Reglas reglas;
}

final dineroProvider = FutureProvider.family<DatosDinero, String>((ref, id) async {
  ref.watch(revisionesProvider.select((r) => (r['deliverables'] ?? 0) + (r['quote_payments'] ?? 0) + (r['commissions'] ?? 0) + (r['quotes'] ?? 0)));
  final SupabaseClient sb = ref.watch(supabaseProvider);
  final (_, reglas) = await ref.watch(fuentesProvider.future);
  final r = await Future.wait([
    sb.from('projects').select('id, name, world, quote_id').eq('id', id).single(),
    sb.from('deliverables').select().eq('project_id', id).order('due_at', ascending: true, nullsFirst: false),
  ]);
  final p = Map<String, dynamic>.from(r[0] as Map);
  final quoteId = p['quote_id'] as String?;
  Map<String, dynamic>? q;
  var pagos = <Map<String, dynamic>>[], coms = <Map<String, dynamic>>[];
  if (quoteId != null) {
    final r2 = await Future.wait([
      sb.from('quotes').select().eq('id', quoteId).single(),
      sb.from('quote_payments').select().eq('quote_id', quoteId).order('paid_on', ascending: true),
      sb.from('commissions').select().eq('quote_id', quoteId).order('created_at', ascending: true),
    ]);
    q = Map<String, dynamic>.from(r2[0] as Map);
    pagos = mapas(r2[1]);
    coms = mapas(r2[2]);
  }
  return DatosDinero(proyecto: p, quote: q, tareas: mapas(r[1]), pagos: pagos, comisiones: coms, reglas: reglas);
});

String _signo(double n) => n < 0 ? '−${pesos(-n)}' : pesos(n);
const _mesesLargos = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
String _diaLargo(String d) {
  final f = DateTime.parse(d.substring(0, 10));
  return '${f.day} de ${_mesesLargos[f.month - 1]} de ${f.year}';
}

/// La pestaña «Dinero» de la ficha del proyecto (solo quien ve plata).
class DineroProyecto extends ConsumerStatefulWidget {
  const DineroProyecto({super.key, required this.proyectoId});
  final String proyectoId;

  @override
  ConsumerState<DineroProyecto> createState() => _DineroProyectoState();
}

class _DineroProyectoState extends ConsumerState<DineroProyecto> {
  String? _msg;
  bool _llenando = false;

  SupabaseClient get _sb => ref.read(supabaseProvider);

  Future<void> _guardarTarea(String id, Map<String, Object?> campos) async {
    setState(() => _msg = 'Guardando…');
    try {
      await _sb.from('deliverables').update(campos).eq('id', id);
      ref.invalidate(dineroProvider(widget.proyectoId));
      setState(() => _msg = '✓ Guardado');
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    }
  }

  /// «Llenar los pagos vacíos con lo sugerido» (y lo que vale una ronda extra de edición).
  Future<void> _llenar(DatosDinero d, ResumenDinero r) async {
    setState(() => (_llenando = true, _msg = 'Llenando…'));
    try {
      for (final t in d.tareas.where((t) => t['pay_amount'] == null && (r.paraTipo[t['kind']] ?? 0) != 0)) {
        final campos = <String, Object?>{
          'pay_amount': limpio(r.paraTipo[t['kind']]!),
          'pay_note': jsVerdad(t['pay_note']) ? t['pay_note'] : 'Según 09 → Tarifas y pagos',
        };
        if (t['kind'] == 'edicion' && r.ronda != 0) campos['round_pay'] = limpio(r.ronda);
        await _sb.from('deliverables').update(campos).eq('id', t['id'] as Object);
      }
      ref.invalidate(dineroProvider(widget.proyectoId));
      setState(() => _msg = '✓ Pagos llenados');
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _llenando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(dineroProvider(widget.proyectoId));
    final perfil = ref.watch(perfilProvider).value;
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final sinRed = ref.watch(sinConexionProvider);
    final editar = puede(perfil, 'proyectos', editar: true) && veDinero(perfil) && !sinRed;
    final d = async.value;
    if (d == null) {
      return async.hasError
          ? RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(dineroProvider(widget.proyectoId)))
          : const RkEsqueleto(filas: 4);
    }
    final mes = inicioDeMes(hoyColombia());
    final r = resumenDinero(
      mundo: '${d.proyecto['world']}',
      quote: d.quote,
      tareas: d.tareas,
      pagos: d.pagos,
      comisiones: d.comisiones,
      reglas: d.reglas,
      mes: mes,
    );
    final kinds = catalogoWeb['KINDS'] as Map;
    String nombre(String? id) => equipo.where((p) => p.id == id).firstOrNull?.primerNombre ?? 'Sin asignar';
    final mgr = r.manager;

    Widget kpi(String rotulo, double v, String pie, {bool oscuro = false}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: oscuro ? c.s2 : null,
        border: Border.all(color: c.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(_signo(v), style: RkType.cifra.copyWith(color: c.texto)),
          ),
          const SizedBox(height: 2),
          Text(pie, style: RkType.small.copyWith(color: c.texto2)),
        ],
      ),
    );
    final pctEquipo = r.pct(r.pagosEquipo), pctQueda = r.pct(r.queda);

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
            childAspectRatio: 1.35,
            children: [
              kpi(
                r.mensual ? 'Cobra el cliente · al mes' : 'Cobra el cliente',
                r.cobra,
                d.quote != null ? 'pagado ${pesos(r.pagado)} · ${d.quote!['number']}' : 'proyecto sin cotización',
              ),
              kpi(
                'Pagos al equipo${r.mensual ? ' · mes' : ''}',
                r.pagosEquipo,
                '${pctEquipo != null ? '$pctEquipo % · ' : ''}${r.personas} ${r.personas == 1 ? 'persona' : 'personas'}',
              ),
              kpi(
                'Comisión manager${r.mensual ? ' · mes' : ''}',
                r.comisionAhora,
                mgr != null
                    ? 'venta ${pesos(mgr.venta + mgr.grabacion)}${mgr.operacion != 0 ? ' · operación ${pesos(mgr.operacion)}' : ''} al mes'
                    : r.unaVez != null
                    ? '${limpio(r.unaVez!.pv)} % una vez'
                    : 'sin comisión',
              ),
              kpi('Queda RAKÜN', r.queda, pctQueda != null ? '$pctQueda %' : '—', oscuro: true),
            ],
          ),
        ),
        if (r.mensual && d.quote != null && editar)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 16),
            child: FilledButton(onPressed: () => _pagoDelMes(d, r), child: Text('REGISTRAR PAGO DEL MES ${siguienteMes(d.pagos)}')),
          ),
        if (r.sugeridos.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: c.linea2)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('LO SUGERIDO AL MES · 09 → TARIFAS Y PAGOS', style: RkType.mono11.copyWith(color: c.texto3)),
                const SizedBox(height: 6),
                for (final (n, v) in r.sugeridos)
                  Row(
                    children: [
                      Expanded(
                        child: Text(n, style: RkType.small.copyWith(color: c.texto2)),
                      ),
                      Text(pesos(v), style: RkType.mono12.copyWith(color: c.texto)),
                    ],
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text('Queda para la agencia', style: RkType.small.copyWith(color: c.texto2)),
                    ),
                    Text(_signo(r.cobra - r.sugeridoTotal), style: RkType.mono12.copyWith(color: c.texto)),
                  ],
                ),
                if (r.ronda != 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Cada ronda extra de edición: +${pesos(r.ronda)} · videos: ${[for (final k in (r.equipo!['vids'] as List)) '${(r.equipo!['count'] as Map)[k]} ${('${((d.reglas.piezas['items'] as Map)[k] as Map?)?['name'] ?? k}').toLowerCase()}'].join(', ')}',
                      style: RkType.small.copyWith(color: c.texto3),
                    ),
                  ),
                if (editar && d.tareas.any((t) => t['pay_amount'] == null && (r.paraTipo[t['kind']] ?? 0) != 0))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(onPressed: _llenando ? null : () => _llenar(d, r), child: const Text('LLENAR LOS PAGOS VACÍOS CON LO SUGERIDO')),
                  ),
              ],
            ),
          ),
        RkGrupo('Lo que gana cada quien por tarea${r.mensual ? ' · este mes' : ''}'),
        if (d.tareas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(RkSpace.g),
            child: Text('Aún no hay entregables.', style: RkType.body.copyWith(color: c.texto2)),
          ),
        for (final t in d.tareas)
          Opacity(
            opacity: enElMes(mensual: r.mensual, vence: t['due_at'], mes: mes) ? 1 : .5,
            child: RkFila(
              titulo: '${t['title']}',
              onTap: editar ? () => _editarPago(t) : null,
              subtitulo: Text(['${kinds[t['kind']] ?? ''}', nombre(t['assignee_id'] as String?), if (jsVerdad(t['pay_note'])) '${t['pay_note']}'].join(' · ')),
              final_: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(t['pay_amount'] == null ? '—' : pesos(n0(t['pay_amount'])), style: RkType.mono12.copyWith(color: c.texto)),
                    Text(
                      t['paid_at'] != null
                          ? 'Pagado ${fechaCorta(DateTime.parse('${t['paid_at']}'.substring(0, 10)))}'
                          : t['pay_amount'] != null
                          ? 'Por pagar'
                          : '',
                      style: RkType.mono11.copyWith(color: t['paid_at'] != null ? c.ok : c.texto3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Text(_msg!, style: RkType.mono11.copyWith(color: c.texto3)),
          ),
        if (d.quote != null) ...[
          RkGrupo('Pagos del cliente', cuenta: d.pagos.length),
          if (d.pagos.isEmpty)
            Padding(
              padding: const EdgeInsets.all(RkSpace.g),
              child: Text('Sin pagos registrados.', style: RkType.body.copyWith(color: c.texto2)),
            ),
          for (final x in d.pagos)
            _Ref(izq: [_diaLargo('${x['paid_on']}'), '${x['method']}', if (jsVerdad(x['note'])) '${x['note']}'].join(' · '), der: pesos(n0(x['amount']))),
          if (d.comisiones.isNotEmpty) ...[
            RkGrupo('Comisiones de ${nombre(d.comisiones.first['manager_id'] as String?)}'),
            for (final m in d.comisiones)
              _Ref(
                izq: [
                  m['kind'] == 'mensual'
                      ? 'Mensual · ${_mesesLargos[DateTime.parse('${m['period']}').month - 1]} ${DateTime.parse('${m['period']}').year}'
                      : 'Única',
                  '${m['concept']}',
                  '${limpio(n0(m['pct']))} %',
                ].join(' · '),
                der: '${pesos(n0(m['amount']))}${m['status'] == 'pagada' ? ' ✓' : ''}',
              ),
          ],
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Future<void> _editarPago(Map<String, dynamic> t) async {
    final nota = TextEditingController(text: '${t['pay_note'] ?? ''}');
    final valor = TextEditingController(text: t['pay_amount'] == null ? '' : pesos(n0(t['pay_amount'])).substring(1));
    final ok = await mostrarHoja<bool>(
      context,
      titulo: '${t['title']}',
      cuerpo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: valor,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Valor', prefixText: '\$ '),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: nota,
            decoration: const InputDecoration(labelText: 'Cómo se paga', hintText: 'Fijo, por unidad…'),
          ),
        ],
      ),
      pie: Builder(
        builder: (ctx) => FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('GUARDAR')),
      ),
    );
    if (ok == true) {
      final v = n0(valor.text.replaceAll(RegExp(r'\D'), ''));
      await _guardarTarea(t['id'] as String, {'pay_amount': v == 0 ? null : limpio(v), 'pay_note': nota.text.trim().isEmpty ? null : nota.text.trim()});
    }
    nota.dispose();
    valor.dispose();
  }

  /// El pago de un mes de Redes (desde el mes 2): el pago y la comisión mensual, en un solo paso (fase20.sql).
  Future<void> _pagoDelMes(DatosDinero d, ResumenDinero r) async {
    final q = d.quote!;
    final n = siguienteMes(d.pagos);
    final monto = TextEditingController(text: pesos(jsRound(r.cobra * (q['iva'] == true ? 1.19 : 1))).substring(1));
    var medio = 'Transferencia';
    var fecha = hoyColombia();
    final ok = await mostrarHoja<bool>(
      context,
      titulo: 'Pago del mes $n',
      cuerpo: StatefulBuilder(
        builder: (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${d.proyecto['name']}', style: RkType.mono11.copyWith(color: RkColors.of(ctx).texto3)),
            const SizedBox(height: 12),
            TextField(
              controller: monto,
              keyboardType: TextInputType.number,
              style: RkType.cifra,
              decoration: const InputDecoration(labelText: 'Monto recibido', prefixText: '\$ '),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: RkCampoElegible(
                    texto: medio,
                    onTap: () async {
                      final x = await elegirEnHoja<String>(
                        ctx,
                        titulo: 'Medio',
                        opciones: [
                          for (final m in const ['Transferencia', 'Nequi', 'Daviplata', 'Efectivo', 'Tarjeta', 'Otro']) (m, m),
                        ],
                        actual: medio,
                      );
                      if (x != null) set(() => medio = x);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RkCampoElegible(
                    texto: fechaLarga(DateTime.parse(fecha)),
                    onTap: () async {
                      final d0 = DateTime.parse(fecha);
                      final x = await showDatePicker(
                        context: ctx,
                        initialDate: d0,
                        firstDate: DateTime(d0.year - 1),
                        lastDate: DateTime(d0.year + 1),
                        helpText: 'FECHA DEL PAGO',
                      );
                      if (x != null) set(() => fecha = '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Con este pago se anota la comisión mensual del manager (si la cotización es suya).',
              style: RkType.small.copyWith(color: RkColors.of(ctx).texto2),
            ),
          ],
        ),
      ),
      pie: Builder(
        builder: (ctx) => FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('GUARDAR EL PAGO')),
      ),
    );
    final v = n0(monto.text.replaceAll(RegExp(r'\D'), ''));
    monto.dispose();
    if (ok != true || !mounted) return;
    if (v <= 0) return setState(() => _msg = 'Escribe el monto.');
    setState(() => _msg = 'Guardando…');
    try {
      final coms = filasDeComision(quote: q, pago: {'amount': limpio(v), 'paid_on': fecha}, reglas: d.reglas, mensual: true, proyectoId: widget.proyectoId);
      await ref.read(cotizacionesRepoProvider).registrarPago({
        'quote_id': q['id'],
        'amount': limpio(v),
        'method': medio,
        'paid_on': fecha,
        'note': 'Mes $n',
        'monthly': true,
        'commissions': coms,
      });
      ref.invalidate(dineroProvider(widget.proyectoId));
      ref.invalidate(cotizacionesProvider);
      setState(() => _msg = '✓ Pago del mes $n guardado');
    } catch (e) {
      final falta = e is PostgrestException && (e.code == 'PGRST202' || e.message.contains('register_quote_payment'));
      setState(() => _msg = falta ? 'Falta correr supabase/fase20.sql en Supabase.' : textoDeError(e));
    }
  }
}

class _Ref extends StatelessWidget {
  const _Ref({required this.izq, required this.der});
  final String izq, der;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.linea)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(izq, style: RkType.small.copyWith(color: c.texto2)),
          ),
          const SizedBox(width: 8),
          Text(der, style: RkType.mono12.copyWith(color: c.texto)),
        ],
      ),
    );
  }
}
