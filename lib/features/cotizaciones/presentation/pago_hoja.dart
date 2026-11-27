import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../core/datos/catalogo_web.dart';
import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../clientes/presentation/acceso_hoja.dart';
import '../data/cotizaciones_repo.dart';
import '../domain/calculo.dart';
import '../domain/comisiones.dart';
import '../domain/js.dart';
import '../domain/pagos.dart';
import 'cotizaciones_page.dart';

const _medios = ['Transferencia', 'Nequi', 'Daviplata', 'Efectivo', 'Tarjeta', 'Otro'];
const _maxComprobante = 50 * 1024 * 1024;

/// Registrar un pago (payQuote de la web). Con el primero se crea un proyecto por bloque con sus
/// entregables de arranque. Todo va en un solo paso (fase20.sql). Devuelve la respuesta de la base.
Future<Map<String, dynamic>?> mostrarPago(BuildContext context, {required Map<String, dynamic> q, ClienteCot? cliente, required Reglas reglas}) =>
    mostrarHoja<Map<String, dynamic>>(context, titulo: 'Registrar pago', cuerpo: _Pago(q: q, cliente: cliente, reglas: reglas));

class _Proyecto {
  _Proyecto(this.i, this.b, this.nombre, this.dueno, this.inicio, int n) : marcadas = List.filled(n, true), quien = List.filled(n, null);
  final int i;
  final Map<String, dynamic> b;
  final TextEditingController nombre;
  String? dueno;
  String inicio;
  final List<bool> marcadas;
  final List<String?> quien;
}

class _Pago extends ConsumerStatefulWidget {
  const _Pago({required this.q, required this.cliente, required this.reglas});
  final Map<String, dynamic> q;
  final ClienteCot? cliente;
  final Reglas reglas;

  @override
  ConsumerState<_Pago> createState() => _PagoState();
}

class _PagoState extends ConsumerState<_Pago> {
  double? _pagado;
  int _hechos = 0;
  final _monto = TextEditingController();
  final _enlace = TextEditingController();
  String _medio = _medios.first;
  String _fecha = hoyColombia();
  File? _comprobante;
  String? _nombreComprobante;
  List<_Proyecto> _proyectos = [];
  bool _abiertos = false, _invitar = true, _enviando = false;
  String? _error;
  Object? _errorCarga;

  Map<String, dynamic> get q => widget.q;
  List<Map<String, dynamic>> get _bloques => (q['blocks'] as List).cast<Map<String, dynamic>>();
  bool get _crear => _hechos == 0 && _bloques.any((b) => (b['lines'] as List).isNotEmpty);

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _monto.dispose();
    _enlace.dispose();
    for (final p in _proyectos) {
      p.nombre.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final (pagado, hechos) = await ref.read(cotizacionesRepoProvider).estadoDePago(q['id'] as String);
      final t = totales(q);
      final (sig, _) = siguienteCuota(t, pagado);
      final yo = ref.read(perfilProvider).value?.id;
      final cl = widget.cliente;
      final templates = catalogoWeb['TEMPLATES'] as Map;
      if (!mounted) return;
      setState(() {
        _pagado = pagado;
        _hechos = hechos;
        _monto.text = pesos(sig > 0 ? jsRound(sig) : 0).substring(1);
        _proyectos = [
          for (var i = 0; i < _bloques.length; i++)
            if ((_bloques[i]['lines'] as List).isNotEmpty)
              _Proyecto(
                i,
                _bloques[i],
                TextEditingController(text: '${_bloques[i]['title']} · ${(cl?.empresa ?? '').isNotEmpty ? cl!.empresa : cl?.nombre ?? ''}'),
                jsVerdad(q['owner_id']) ? q['owner_id'] as String : yo,
                hoyColombia(),
                (templates[_bloques[i]['world']] as List).length,
              ),
        ];
      });
    } catch (e) {
      if (mounted) setState(() => _errorCarga = e);
    }
  }

  Future<void> _elegir(String desde) async {
    setState(() => _error = null);
    try {
      String? ruta, nombre;
      if (desde == 'archivo') {
        final r = (await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'heic'])).firstOrNull;
        ruta = r?.path;
        nombre = r?.name;
      } else {
        final f = await ImagePicker().pickImage(source: desde == 'camara' ? ImageSource.camera : ImageSource.gallery, imageQuality: 85);
        ruta = f?.path;
        nombre = f?.name;
      }
      if (ruta == null || !mounted) return;
      final f = File(ruta);
      if (await f.length() > _maxComprobante) return setState(() => _error = 'El comprobante pesa más de 50 MB.');
      setState(() => (_comprobante = f, _nombreComprobante = nombre ?? 'comprobante'));
    } catch (e) {
      setState(() => _error = textoDeError(e));
    }
  }

  /// Los proyectos con sus entregables, como los arma la web (due = inicio 6 p. m. + días).
  List<Map<String, Object?>> _armarProyectos() {
    if (!_crear) return const [];
    final templates = catalogoWeb['TEMPLATES'] as Map;
    final stages = catalogoWeb['STAGES'] as Map;
    return [
      for (final p in _proyectos)
        () {
          final b = p.b;
          final lineas = (b['lines'] as List).cast<Map>();
          final plan = '${(lineas.where((l) => l['source'] == 'plan').firstOrNull ?? lineas.first)['name']}';
          final ini = DateTime.parse(p.inicio);
          final nombre = p.nombre.text.trim();
          final tpl = (templates[b['world']] as List).cast<List>();
          return <String, Object?>{
            'world': b['world'],
            'name': (nombre.isEmpty ? '${b['title']}' : (nombre.length > 160 ? nombre.substring(0, 160) : nombre)),
            'plan': plan.length > 160 ? plan.substring(0, 160) : plan,
            'stage': (stages[b['world']] as List).first,
            'start_date': p.inicio,
            'owner_id': p.dueno,
            'deliverables': [
              for (var k = 0; k < tpl.length; k++)
                if (p.marcadas[k])
                  () {
                    final quien = p.quien[k] ?? p.dueno;
                    return {
                      'title': tpl[k][0],
                      'kind': tpl[k][1],
                      'assignee_id': quien,
                      'reviewer_id': quien != null && quien != p.dueno ? p.dueno : null,
                      'due_at': DateTime(ini.year, ini.month, ini.day + (tpl[k][2] as int), 18).toUtc().toIso8601String(),
                      'sort': k,
                    };
                  }(),
            ],
          };
        }(),
    ];
  }

  Future<void> _guardar() async {
    final monto = n0(_monto.text.replaceAll(RegExp(r'\D'), ''));
    if (monto <= 0) return setState(() => _error = 'Escribe el monto recibido.');
    final enlace = enlaceSeguro(_enlace.text);
    if (_enlace.text.trim().isNotEmpty && enlace.isEmpty) return setState(() => _error = 'Ese enlace del comprobante no parece válido.');
    setState(() => (_enviando = true, _error = null));
    final repo = ref.read(cotizacionesRepoProvider);
    final nav = Navigator.of(context);
    String? ruta;
    try {
      if (_comprobante != null) ruta = await repo.subirComprobante(q['id'] as String, _comprobante!, _nombreComprobante ?? 'comprobante');
      // la comisión del manager (si la cotización es suya): mensual por planes, única por lo demás
      final comisiones = filasDeComision(quote: q, pago: {'amount': limpio(monto), 'paid_on': _fecha}, reglas: widget.reglas, primero: (_pagado ?? 0) == 0);
      final r = await repo.registrarPago({
        'quote_id': q['id'],
        'amount': limpio(monto),
        'method': _medio,
        'paid_on': _fecha,
        'proof_path': ruta,
        'proof_url': enlace.isEmpty ? null : enlace,
        'commissions': comisiones,
        'projects': _armarProyectos(),
      });
      ref.invalidate(cotizacionesProvider);
      final cl = widget.cliente;
      final darAcceso = _crear && _invitar && cl != null && !cl.conAcceso;
      nav.pop(r);
      if (!mounted) return;
      final hechos = (r['projects'] as List?)?.length ?? 0;
      final saldo = totales(q).total - (_pagado ?? 0) - monto;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(['Pago guardado', if (saldo > 0) 'saldo ${pesos(saldo)}', if (hechos > 0) '$hechos ${hechos == 1 ? 'proyecto creado' : 'proyectos creados'}'].join(' · ')),
      ));
      if (darAcceso) await mostrarAcceso(context, PersonaAcceso(nombre: cl.nombre, correo: cl.correo, telefono: cl.telefono, clienteId: cl.id));
    } catch (e) {
      if (ruta != null) await repo.borrarComprobante(ruta);
      final falta = e is PostgrestException && (e.code == 'PGRST202' || e.message.contains('register_quote_payment'));
      if (mounted) setState(() => (_enviando = false, _error = falta ? 'Falta correr supabase/fase20.sql en Supabase. No se guardó nada.' : textoDeError(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    if (_errorCarga != null) return RkError(titulo: 'No pudimos revisar los pagos.', mensaje: textoDeError(_errorCarga));
    if (_pagado == null) return const SizedBox(height: 240, child: Center(child: CircularProgressIndicator(color: RkColors.rosa)));
    final t = totales(q);
    final (sig, nombre) = siguienteCuota(t, _pagado!);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    String quien(String? id) => equipo.where((p) => p.id == id).firstOrNull?.primerNombre ?? 'sin responsable';
    final templates = catalogoWeb['TEMPLATES'] as Map;
    final kinds = catalogoWeb['KINDS'] as Map;
    Widget rotulo(String s) => Padding(padding: const EdgeInsets.only(bottom: 6, top: 12), child: Text(mayus(s), style: RkType.mono11.copyWith(color: c.texto3)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${q['number']} · ${widget.cliente?.nombre ?? ''}', style: RkType.mono11.copyWith(color: c.texto3)),
      rotulo('$nombre · monto recibido'),
      TextField(controller: _monto, enabled: !_enviando, keyboardType: TextInputType.number, style: RkType.cifra.copyWith(color: c.texto), decoration: const InputDecoration(prefixText: '\$ ')),
      if (t.cuotas.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('$nombre esperado: ${pesos(sig)} · total ${pesos(t.total)}', style: RkType.small.copyWith(color: c.texto2))),
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            rotulo('Medio'),
            RkCampoElegible(
              texto: _medio,
              onTap: _enviando ? null : () async {
                final x = await elegirEnHoja<String>(context, titulo: 'Medio', opciones: [for (final m in _medios) (m, m)], actual: _medio);
                if (x != null) setState(() => _medio = x);
              },
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            rotulo('Fecha'),
            RkCampoElegible(
              texto: fechaLarga(DateTime.parse(_fecha)),
              onTap: _enviando ? null : () async {
                final d0 = DateTime.parse(_fecha);
                final d = await showDatePicker(context: context, initialDate: d0, firstDate: DateTime(d0.year - 2), lastDate: DateTime(d0.year + 1), helpText: 'FECHA DEL PAGO');
                if (d != null) setState(() => _fecha = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
              },
            ),
          ]),
        ),
      ]),
      rotulo('Comprobante'),
      if (_comprobante == null)
        Row(children: [
          for (final (k, texto, icono) in [('camara', 'Foto', Symbols.photo_camera_sharp), ('galeria', 'Galería', Symbols.photo_library_sharp), ('archivo', 'Archivo', Symbols.folder_sharp)]) ...[
            if (k != 'camara') const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 64), padding: EdgeInsets.zero),
                onPressed: _enviando ? null : () => _elegir(k),
                child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icono), const SizedBox(height: 4), Text(texto.toUpperCase(), style: RkType.mono11)]),
              ),
            ),
          ],
        ])
      else
        Container(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Row(children: [
            Icon(Symbols.receipt_sharp, color: c.texto2),
            const SizedBox(width: 10),
            Expanded(child: Text(_nombreComprobante ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.small.copyWith(color: c.texto))),
            IconButton(tooltip: 'Quitar comprobante', onPressed: _enviando ? null : () => setState(() => _comprobante = null), icon: const Icon(Symbols.close_sharp)),
          ]),
        ),
      const SizedBox(height: 8),
      TextField(controller: _enlace, enabled: !_enviando, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: '…o un enlace (https://)')),
      Padding(padding: const EdgeInsets.only(top: 8), child: Text('Pagado hasta hoy: ${pesos(_pagado!)} de ${pesos(t.total)}', style: RkType.mono11.copyWith(color: c.texto3))),
      if (_crear) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(border: Border.all(color: RkColors.rosa)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('CON ESTE PRIMER PAGO SE CREAN', style: RkType.mono11.copyWith(color: c.rosaTexto)),
            const SizedBox(height: 8),
            for (final p in _proyectos)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  if (Mundo.desde(p.b['world'] as String) case final m?) ...[RkMundo(m, conNombre: false), const SizedBox(width: 8)],
                  Expanded(child: Text('${p.nombre.text} · ${p.marcadas.where((x) => x).length} entregables', style: RkType.small.copyWith(color: c.texto))),
                ]),
              ),
            Text('Responsables e inicio: ${{for (final p in _proyectos) quien(p.dueno)}.join(', ')} · ${{for (final p in _proyectos) p.inicio == hoyColombia() ? 'hoy' : fechaCorta(DateTime.parse(p.inicio))}.join(', ')}',
                style: RkType.small.copyWith(color: c.texto2)),
            Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _enviando ? null : () => setState(() => _abiertos = !_abiertos), child: Text(_abiertos ? 'LISTO' : 'CAMBIAR'))),
            if (_abiertos)
              for (final p in _proyectos) ...[
                const Divider(),
                TextField(controller: p.nombre, maxLength: 160, decoration: const InputDecoration(labelText: 'Proyecto', counterText: ''), onChanged: (_) => setState(() {})),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: RkCampoElegible(
                      texto: 'Responsable · ${quien(p.dueno)}',
                      onTap: () async {
                        final x = await elegirEnHoja<String>(context, titulo: 'Responsable', opciones: [for (final e in equipo) (e.id, e.nombre)], actual: p.dueno);
                        if (x != null) setState(() => p.dueno = x);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RkCampoElegible(
                      texto: 'Inicio · ${fechaCorta(DateTime.parse(p.inicio))}',
                      onTap: () async {
                        final d0 = DateTime.parse(p.inicio);
                        final d = await showDatePicker(context: context, initialDate: d0, firstDate: DateTime(d0.year - 1), lastDate: DateTime(d0.year + 2), helpText: 'INICIO');
                        if (d != null) setState(() => p.inicio = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                      },
                    ),
                  ),
                ]),
                rotulo('Entregables de arranque · plantilla ${nombreMundo[p.b['world']]}'),
                for (var k = 0; k < p.marcadas.length; k++)
                  () {
                    final tpl = (templates[p.b['world']] as List)[k] as List;
                    return Row(children: [
                      Checkbox(value: p.marcadas[k], onChanged: (x) => setState(() => p.marcadas[k] = x ?? true)),
                      Expanded(child: Text('${tpl[0]} · ${kinds[tpl[1]]} · día ${tpl[2]}', style: RkType.small.copyWith(color: c.texto))),
                      TextButton(
                        onPressed: !p.marcadas[k]
                            ? null
                            : () async {
                                final x = await elegirEnHoja<String>(context, titulo: 'Quién lo hace', opciones: [('', 'Responsable del proyecto'), for (final e in equipo) (e.id, e.nombre)], actual: p.quien[k] ?? '');
                                if (x != null) setState(() => p.quien[k] = x.isEmpty ? null : x);
                              },
                        child: Text(p.quien[k] == null ? 'RESP.' : quien(p.quien[k]).toUpperCase(), style: RkType.mono11),
                      ),
                    ]);
                  }(),
              ],
          ]),
        ),
        if (widget.cliente != null && !widget.cliente!.conAcceso)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _invitar,
            onChanged: _enviando ? null : (x) => setState(() => _invitar = x ?? false),
            title: Text('Darle acceso al portal a ${widget.cliente!.nombre} (${widget.cliente!.correo})', style: RkType.small.copyWith(color: c.texto)),
          ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        Row(children: [Container(width: 6, height: 6, color: RkColors.rosa), const SizedBox(width: 8), Expanded(child: Text(_error!, style: RkType.small.copyWith(color: c.texto)))]),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _enviando ? null : _guardar,
        child: Text(_enviando
            ? 'GUARDANDO…'
            : _crear
                ? 'GUARDAR Y CREAR ${_proyectos.length == 1 ? 'EL PROYECTO' : '${_proyectos.length} PROYECTOS'}'
                : 'GUARDAR EL PAGO'),
      ),
      Padding(padding: const EdgeInsets.only(top: 6), child: Text('Todo se guarda junto: si algo falla, no queda nada a medias.', style: RkType.mono11.copyWith(color: c.texto3))),
      Text('Estado: ${estadosCot[q['status']] ?? q['status']}', style: RkType.mono11.copyWith(color: c.texto3)),
    ]);
  }
}
