import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/avatar.dart';
import '../../../core/supabase/equipo.dart';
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
import '../../../core/utils/soltar.dart';

const _semana = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];

/// La pestaña «Seguimiento» de una campaña (segHTML): línea de tiempo, tareas por grupo, plantilla y «+ Tarea».
class SeguimientoCampana extends ConsumerStatefulWidget {
  const SeguimientoCampana({super.key, required this.campana, required this.tareas, required this.leads, required this.metricas, this.faltaFase = false});
  final Campana campana;
  final List<Map<String, dynamic>> tareas, leads;
  final Map<String, Metrica> metricas;
  final bool faltaFase;

  @override
  ConsumerState<SeguimientoCampana> createState() => _SeguimientoCampanaState();
}

class _SeguimientoCampanaState extends ConsumerState<SeguimientoCampana> {
  bool _verHechas = false;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final g = widget.campana;
    final fu = widget.tareas;
    final dia = diaDeCampana(g);
    final dias = [
      for (final f in fu)
        if (f['camp_day'] != null) n0(f['camp_day']).toInt(),
    ];
    final hitos = {0, ...dias}.toList()..sort();
    final filas = [for (final f in fu) (f: f, due: venceDe(f, g.primero))];
    List<({Map<String, dynamic> f, DateTime? due})> grupo(String k) => ordenEstable(
      filas.where((r) => grupoDe(r.f, r.due) == k),
      (a, b) => (a.due?.millisecondsSinceEpoch ?? 1 << 52).compareTo(b.due?.millisecondsSinceEpoch ?? 1 << 52),
    );
    Widget titulo(String t, int n, {bool urgente = false}) => n == 0 ? const SizedBox.shrink() : RkGrupo(t, cuenta: n, urgente: urgente, icono: urgente ? Symbols.warning_sharp : Symbols.task_alt_sharp, color: urgente ? RkColors.rosa : RkColors.lila);
    final hechas = grupo('hechas');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 4, RkSpace.g, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('LÍNEA DE TIEMPO${g.primero == null ? ' · ARRANCA EL PRIMER DÍA CON GASTO EN META' : ''}', style: RkType.mono11.copyWith(color: c.texto3)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in hitos)
                    () {
                      final deDia = fu.where((f) => n0(f['camp_day']).toInt() == d && f['camp_day'] != null && f['kind'] != 'regla').toList();
                      final ok = deDia.isNotEmpty && deDia.every((f) => f['done_at'] != null);
                      final fecha = g.primero == null ? '' : ' · ${fechaCorta(DateTime.parse(g.primero!).add(Duration(days: d)))}';
                      final ahora = dia != null && d == dia;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: ahora ? RkColors.rosa : null,
                          border: Border.all(color: ok ? c.ok : c.linea2),
                        ),
                        child: Text('Día $d${ok ? ' ✓' : ''}$fecha', style: RkType.mono11.copyWith(color: ahora ? RkColors.navy : c.texto)),
                      );
                    }(),
                  if (dia != null && !hitos.contains(dia))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      color: RkColors.rosa,
                      child: Text('Hoy · día $dia', style: RkType.mono11.copyWith(color: RkColors.navy)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => mostrarPlantilla(context, g.nombre), child: const Text('USAR PLANTILLA')),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => mostrarTarea(context, campana: g.nombre),
                      child: const Text('+ TAREA'),
                    ),
                  ),
                ],
              ),
              if (widget.faltaFase)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Falta correr supabase/fase14.sql en Supabase para guardar el seguimiento.', style: RkType.small.copyWith(color: c.rosaTexto)),
                ),
              if (fu.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Aún no hay tareas. Usa la plantilla de lanzamiento para crear las revisiones del día 3, 7 y 14 de una vez.',
                    style: RkType.small.copyWith(color: c.texto2),
                  ),
                ),
            ],
          ),
        ),
        titulo('Atrasadas y para hoy', grupo('hoy').length, urgente: true),
        for (final r in grupo('hoy')) _Tarea(f: r.f, due: r.due, campana: g, leads: widget.leads, metricas: widget.metricas),
        titulo('Siempre · reglas', grupo('siempre').length),
        for (final r in grupo('siempre')) _Tarea(f: r.f, due: r.due, campana: g, leads: widget.leads, metricas: widget.metricas),
        titulo('Próximas', grupo('proximas').length),
        for (final r in grupo('proximas')) _Tarea(f: r.f, due: r.due, campana: g, leads: widget.leads, metricas: widget.metricas),
        titulo('Sin fecha', grupo('sinfecha').length),
        for (final r in grupo('sinfecha')) _Tarea(f: r.f, due: r.due, campana: g, leads: widget.leads, metricas: widget.metricas),
        if (hechas.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _verHechas = !_verHechas),
              child: Text('✓ ${hechas.length} ${hechas.length == 1 ? 'HECHA' : 'HECHAS'} · ${_verHechas ? 'OCULTAR' : 'VER'}'),
            ),
          ),
        if (_verHechas)
          for (final r in hechas) _Tarea(f: r.f, due: r.due, campana: g, leads: widget.leads, metricas: widget.metricas),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Una tarea (taskHTML): casilla, tipo, título, nota, quién, cuándo, la regla en vivo y la pista de la revisión.
class _Tarea extends ConsumerWidget {
  const _Tarea({required this.f, required this.due, required this.campana, required this.leads, required this.metricas});
  final Map<String, dynamic> f;
  final DateTime? due;
  final Campana campana;
  final List<Map<String, dynamic>> leads;
  final Map<String, Metrica> metricas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final quien = equipo.where((p) => p.id == f['assignee_id']).firstOrNull;
    final hizo = equipo.where((p) => p.id == f['done_by']).firstOrNull;
    final esRegla = f['kind'] == 'regla';
    final regla = esRegla ? estadoDeRegla(f, leads) : null;
    final (grande, chico, cls) = regla?.due ?? etiquetaVenceTarea(due, f['done_at']);
    final hecha = f['done_at'] != null;
    final pista = esRegla ? null : pistaDe(f, campana, metricas);
    final pasos = mapas(f['steps']);
    final colorFecha = cls == 'late'
        ? c.rosaTexto
        : cls == 'today'
        ? c.texto
        : c.texto2;

    return InkWell(
      onTap: () => mostrarTarea(context, tarea: f, campana: '${f['campaign'] ?? ''}'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 8, RkSpace.g, 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: c.linea),
            left: BorderSide(color: cls == 'late' && !hecha ? RkColors.rosa : Colors.transparent, width: 4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (esRegla)
              SizedBox(width: 48, height: 48, child: Icon(Symbols.autorenew_sharp, color: c.texto2))
            else
              Checkbox(value: hecha, onChanged: (_) => marcarTarea(context, ref, f)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${mayus(tipoTarea(f))}  ',
                          style: RkType.mono11.copyWith(color: c.texto3),
                        ),
                        TextSpan(text: '${f['title']}'),
                      ],
                    ),
                    style: RkType.bodyMedio.copyWith(color: hecha ? c.texto3 : c.texto, decoration: hecha ? TextDecoration.lineThrough : null),
                  ),
                  if (jsVerdad(f['note'])) Text('${f['note']}', style: RkType.small.copyWith(color: c.texto2)),
                  if (hecha)
                    Text(
                      'Hecha${hizo != null ? ' por ${hizo.primerNombre}' : ''}${jsVerdad(f['done_note']) ? ' · «${f['done_note']}»' : ''}',
                      style: RkType.small.copyWith(color: c.texto2),
                    ),
                  if (regla != null)
                    Text(
                      regla.texto,
                      style: RkType.small.copyWith(color: regla.n > 0 ? c.texto : c.texto3, fontWeight: regla.n > 0 ? FontWeight.w500 : null),
                    ),
                  if (pista != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Hoy · ${[if (pista.sinFormularios.isNotEmpty) 'Sin formularios: ${pista.sinFormularios.map((x) => '${x.$1} (${pesos(x.$2)})').join(', ')}', if (pista.enAlerta.isNotEmpty) 'En alerta: ${pista.enAlerta.join(', ')}'].join(' · ')}',
                        style: RkType.small.copyWith(color: c.rosaTexto),
                      ),
                    ),
                  if (pasos.isNotEmpty)
                    Text('${pasos.where((p) => p['done'] == true).length} de ${pasos.length} pasos', style: RkType.mono11.copyWith(color: c.texto3)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (quien != null) ...[
                        avatarDe(quien, chico: true),
                        const SizedBox(width: 6),
                        Text(quien.primerNombre, style: RkType.small.copyWith(color: c.texto2)),
                      ] else
                        Text('Sin asignar', style: RkType.small.copyWith(color: c.texto3)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(grande, style: RkType.mono12.copyWith(color: colorFecha)),
                Text(chico, style: RkType.mono11.copyWith(color: c.texto3)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Marcar hecha (en una revisión pregunta «¿Qué decidiste?») o volver a pendiente.
Future<void> marcarTarea(BuildContext context, WidgetRef ref, Map<String, dynamic> f) async {
  final repo = ref.read(metricasRepoProvider);
  final avisos = ScaffoldMessenger.of(context);
  try {
    if (f['done_at'] != null) {
      await repo.cambiarTarea(f['id'] as String, {'done_at': null, 'done_by': null, 'done_note': null});
    } else {
      String? nota = '';
      if (f['kind'] == 'revision') {
        final ctl = TextEditingController();
        nota = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: const RoundedRectangleBorder(),
            title: const Text('¿Qué decidiste?'),
            content: TextField(
              controller: ctl,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Opcional, queda en la tarea'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCELAR')),
              FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('MARCAR HECHA')),
            ],
          ),
        );
        soltarAlCerrar([ctl]);
        if (nota == null) return;
      }
      await repo.cambiarTarea(f['id'] as String, {
        'done_at': DateTime.now().toUtc().toIso8601String(),
        'done_by': ref.read(perfilProvider).value?.id,
        'done_note': nota.trim().isEmpty ? null : nota.trim(),
      });
    }
    ref.invalidate(metricasProvider);
  } catch (e) {
    avisos.showSnackBar(SnackBar(content: Text(textoDeError(e))));
  }
}

/// Crear o editar una tarea (taskForm de la web).
Future<void> mostrarTarea(BuildContext context, {Map<String, dynamic>? tarea, String campana = ''}) => mostrarHoja<void>(
  context,
  titulo: tarea == null ? 'Nueva tarea' : 'Editar tarea',
  cuerpo: _FormTarea(t: tarea, campana: campana),
);

class _FormTarea extends ConsumerStatefulWidget {
  const _FormTarea({this.t, required this.campana});
  final Map<String, dynamic>? t;
  final String campana;

  @override
  ConsumerState<_FormTarea> createState() => _FormTareaState();
}

class _FormTareaState extends ConsumerState<_FormTarea> {
  late final t = widget.t ?? {'kind': 'tarea', 'campaign': widget.campana, 'steps': const [], 'rule': null};
  late final _titulo = TextEditingController(text: '${t['title'] ?? ''}');
  late final _nota = TextEditingController(text: '${t['note'] ?? ''}');
  late final _pasos = TextEditingController(text: mapas(t['steps']).map((s) => s['t']).join('\n'));
  late final _dia = TextEditingController(text: '${t['camp_day'] ?? 7}');
  late final _regla = reglaCompleta(t['rule']);
  late final _sla = TextEditingController(text: '${_regla['sla']}');
  late final _desde = TextEditingController(text: '${_regla['from']}');
  late final _hasta = TextEditingController(text: '${_regla['to']}');
  late String _tipo = '${t['kind'] ?? 'tarea'}';
  late String _cuando = t['due_at'] != null
      ? 'fecha'
      : t['camp_day'] != null
      ? 'dia'
      : 'sin';
  late String? _quien = t['assignee_id'] as String?;
  late DateTime? _fecha = t['due_at'] == null ? null : DateTime.parse('${t['due_at']}').toLocal();
  late final Set<int> _dias = {for (final d in _regla['days'] as List) (d as num).toInt()};
  late final List<Map<String, dynamic>> _estadoPasos = mapas(t['steps']);
  bool _guardando = false;
  String? _msg;

  @override
  void dispose() {
    for (final c in [_titulo, _nota, _pasos, _dia, _sla, _desde, _hasta]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final titulo = _titulo.text.trim();
    if (titulo.length < 2) return setState(() => _msg = 'Escribe qué hay que hacer.');
    final dia = int.tryParse(_dia.text) ?? 0;
    if (_tipo != 'regla' && _cuando == 'dia' && (dia < 0 || dia > 365)) {
      return setState(() => _msg = 'El día de la campaña va de 0 a 365.');
    }
    final prev = {for (final s in _estadoPasos) '${s['t']}': s['done'] == true};
    final fila = <String, Object?>{
      'title': titulo,
      'kind': _tipo,
      'note': _nota.text.trim().isEmpty ? null : _nota.text.trim(),
      'assignee_id': _quien,
      'campaign': jsVerdad(t['campaign']) ? t['campaign'] : (widget.campana.isEmpty ? null : widget.campana),
      'client_id': null,
      'steps': [
        for (final s in _pasos.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty)) {'t': s, 'done': prev[s] ?? false},
      ],
      'due_at': _tipo != 'regla' && _cuando == 'fecha' && _fecha != null ? _fecha!.toUtc().toIso8601String() : null,
      'camp_day': _tipo != 'regla' && _cuando == 'dia' ? (int.tryParse(_dia.text) ?? 0) : null,
      'rule': _tipo == 'regla'
          ? {
              'sla': int.tryParse(_sla.text) ?? 15,
              'from': int.tryParse(_desde.text) ?? 0,
              'to': int.tryParse(_hasta.text) ?? 24,
              'days': (_dias.toList()..sort()),
            }
          : null,
    };
    setState(() => (_guardando = true, _msg = 'Guardando…'));
    try {
      await ref.read(metricasRepoProvider).guardarTarea(fila, id: t['id'] as String?);
      ref.invalidate(metricasProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => (_guardando = false, _msg = RegExp(r'relation.*followups.*does not exist|PGRST205').hasMatch('$e') ?'Falta correr supabase/fase14.sql en Supabase.' : textoDeError(e)));
    }
  }

  Future<void> _borrar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        title: const Text('¿Borrar esta tarea?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('BORRAR')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    try {
      await ref.read(metricasRepoProvider).borrarTarea(t['id'] as String);
      ref.invalidate(metricasProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    }
  }

  Future<void> _paso(int i, bool v) async {
    _estadoPasos[i] = {..._estadoPasos[i], 'done': v};
    setState(() {});
    try {
      await ref.read(metricasRepoProvider).cambiarTarea(t['id'] as String, {'steps': _estadoPasos});
      ref.invalidate(metricasProvider);
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    Widget rotulo(String s) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(mayus(s), style: RkType.mono11.copyWith(color: c.texto3)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Seguimiento · ${jsVerdad(t['campaign']) ? t['campaign'] : (widget.campana.isEmpty ? 'RAKÜN' : widget.campana)}',
          style: RkType.mono11.copyWith(color: c.texto3),
        ),
        if (t['id'] != null && _estadoPasos.isNotEmpty) ...[
          rotulo('Pasos'),
          for (var i = 0; i < _estadoPasos.length; i++)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _estadoPasos[i]['done'] == true,
              onChanged: (v) => _paso(i, v ?? false),
              title: Text('${_estadoPasos[i]['t']}', style: RkType.body.copyWith(color: c.texto)),
            ),
        ],
        rotulo('Qué hay que hacer *'),
        TextField(
          controller: _titulo,
          maxLength: 300,
          maxLines: 2,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(counterText: ''),
        ),
        rotulo('Tipo'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in tiposTarea.entries) ChoiceChip(label: Text(e.value), selected: _tipo == e.key, onSelected: (_) => setState(() => _tipo = e.key)),
          ],
        ),
        rotulo('Para quién'),
        RkCampoElegible(
          texto: equipo.where((p) => p.id == _quien).firstOrNull?.nombre ?? 'Sin asignar',
          vacio: _quien == null,
          onTap: () async {
            final x = await elegirEnHoja<String>(
              context,
              titulo: 'Para quién',
              opciones: [('', 'Sin asignar'), for (final p in equipo) (p.id, p.nombre)],
              actual: _quien ?? '',
            );
            if (x != null) setState(() => _quien = x.isEmpty ? null : x);
          },
        ),
        if (_tipo != 'regla') ...[
          rotulo('Cuándo'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (k, n) in const [('fecha', 'Fecha y hora'), ('dia', 'Día de la campaña'), ('sin', 'Sin fecha')])
                ChoiceChip(label: Text(n), selected: _cuando == k, onSelected: (_) => setState(() => _cuando = k)),
            ],
          ),
          if (_cuando == 'fecha') ...[
            const SizedBox(height: 8),
            RkCampoElegible(
              texto: _fecha == null ? 'Elige fecha y hora' : '${diaCorto(_fecha!)} · ${horaCorta(_fecha!)}',
              vacio: _fecha == null,
              onTap: () async {
                final hoy = reloj();
                final d = await showDatePicker(
                  context: context,
                  initialDate: _fecha ?? hoy,
                  firstDate: DateTime(hoy.year - 1),
                  lastDate: DateTime(hoy.year + 2),
                  helpText: 'FECHA',
                );
                if (d == null || !context.mounted) return;
                final h = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_fecha ?? DateTime(d.year, d.month, d.day, 18)));
                setState(() => _fecha = DateTime(d.year, d.month, d.day, h?.hour ?? 18, h?.minute ?? 0));
              },
            ),
          ],
          if (_cuando == 'dia') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _dia,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Día de la campaña (0 = el primer día con gasto)'),
            ),
          ],
        ] else ...[
          rotulo('La regla'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _sla,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Responder en (min)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _desde,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Desde (hora)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _hasta,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Hasta (hora)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < 7; i++)
                FilterChip(label: Text(_semana[i]), selected: _dias.contains(i), onSelected: (v) => setState(() => v ? _dias.add(i) : _dias.remove(i))),
            ],
          ),
        ],
        rotulo('Pasos (uno por línea, opcional)'),
        TextField(controller: _pasos, maxLines: 4, minLines: 2),
        rotulo('Nota'),
        TextField(controller: _nota, maxLines: 3, minLines: 1, maxLength: 2000),
        if (_msg != null) Text(_msg!, style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 12),
        FilledButton(onPressed: _guardando ? null : _guardar, child: Text(t['id'] != null ? 'GUARDAR' : 'CREAR TAREA')),
        if (t['id'] != null) ...[const SizedBox(height: 8), OutlinedButton(onPressed: _guardando ? null : _borrar, child: const Text('BORRAR TAREA'))],
      ],
    );
  }
}

/// La plantilla de lanzamiento: revisiones del día 0, 3, 7, 14 y la regla de responder en 15 min.
Future<void> mostrarPlantilla(BuildContext context, String campana) =>
    mostrarHoja<void>(context, titulo: 'Lanzamiento de campaña', cuerpo: _Plantilla(campana));

class _Plantilla extends ConsumerStatefulWidget {
  const _Plantilla(this.campana);
  final String campana;

  @override
  ConsumerState<_Plantilla> createState() => _PlantillaState();
}

class _PlantillaState extends ConsumerState<_Plantilla> {
  late final _usar = List.filled(plantillaLanzamiento.length, true);
  late final List<String?> _quien = List.filled(plantillaLanzamiento.length, ref.read(perfilProvider).value?.id);
  String? _msg;

  Future<void> _crear() async {
    final filas = [
      for (var i = 0; i < plantillaLanzamiento.length; i++)
        if (_usar[i])
          {
            ...plantillaLanzamiento[i],
            'steps': [
              for (final t in (plantillaLanzamiento[i]['steps'] as List?) ?? const []) {'t': t, 'done': false},
            ],
            'assignee_id': _quien[i],
            'campaign': widget.campana,
            'client_id': null,
          },
    ];
    if (filas.isEmpty) return setState(() => _msg = 'Elige al menos una.');
    setState(() => _msg = 'Creando…');
    try {
      await ref.read(metricasRepoProvider).crearTareas(filas);
      ref.invalidate(metricasProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.campana} · las revisiones se cuentan desde el primer día con gasto en Meta. Quita las que no quieras y elige a quién va cada una.',
          style: RkType.small.copyWith(color: c.texto2),
        ),
        for (var i = 0; i < plantillaLanzamiento.length; i++) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _usar[i],
            onChanged: (v) => setState(() => _usar[i] = v ?? false),
            title: Text(
              '${plantillaLanzamiento[i]['kind'] == 'regla' ? 'Siempre' : 'Día ${plantillaLanzamiento[i]['camp_day']}'} · ${plantillaLanzamiento[i]['title']}',
              style: RkType.small.copyWith(color: c.texto),
            ),
          ),
          if (_usar[i])
            Padding(
              padding: const EdgeInsets.only(left: 48, bottom: 8),
              child: RkCampoElegible(
                texto: equipo.where((p) => p.id == _quien[i]).firstOrNull?.nombre ?? 'Sin asignar',
                onTap: () async {
                  final x = await elegirEnHoja<String>(
                    context,
                    titulo: 'Para quién',
                    opciones: [('', 'Sin asignar'), for (final p in equipo) (p.id, p.nombre)],
                    actual: _quien[i] ?? '',
                  );
                  if (x != null) setState(() => _quien[i] = x.isEmpty ? null : x);
                },
              ),
            ),
        ],
        if (_msg != null) Text(_msg!, style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 12),
        FilledButton(onPressed: _crear, child: const Text('CREAR TAREAS')),
      ],
    );
  }
}
