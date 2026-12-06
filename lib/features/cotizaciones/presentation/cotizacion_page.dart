import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/datos/catalogo_web.dart';
import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/cotizaciones_repo.dart';
import '../domain/calculo.dart';
import '../domain/fuentes.dart';
import '../domain/js.dart';
import 'agregar_linea_page.dart';
import 'cotizaciones_page.dart';
import 'enviar_hoja.dart';
import 'linea_hoja.dart';
import 'pago_hoja.dart';
import '../../../core/utils/soltar.dart';

const _splits = [
  [50, 50],
  [40, 30, 30],
  [100],
];

/// Un bloque nuevo (newBlock de la web).
Map<String, dynamic> bloqueNuevo(String mundo) => {
      'world': mundo,
      'title': nombreMundo[mundo],
      'lines': <dynamic>[],
      'meta': mundo == 'produccion' ? {'tipo': 'Videoclip', 'dias': 1, 'duracion': '', 'ciudad': ''} : <String, dynamic>{},
    };

/// Armar una cotización (editQuote / renderEditor de la web): se guarda sola al dejar de escribir.
class CotizacionPage extends ConsumerStatefulWidget {
  const CotizacionPage({super.key, required this.id, this.clienteId, this.solicitudId, this.titulo, this.mundo});
  final String id; // 'nueva' para una nueva
  final String? clienteId, solicitudId, titulo, mundo;

  @override
  ConsumerState<CotizacionPage> createState() => _CotizacionPageState();
}

class _CotizacionPageState extends ConsumerState<CotizacionPage> {
  Map<String, dynamic>? q;
  Object? _error;
  String _guardado = '';
  String? _msg;
  Timer? _timer;
  final _ctl = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (q != null && _timer != null) _guardarYa(silencioso: true);
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final repo = ref.read(cotizacionesRepoProvider);
      final yo = ref.read(perfilProvider).value?.id;
      final m = widget.id == 'nueva'
          ? <String, dynamic>{
              'client_id': widget.clienteId ?? '',
              'lead_id': widget.solicitudId,
              'title': widget.titulo ?? '',
              'status': 'borrador',
              'valid_days': 15,
              'blocks': [if (widget.mundo != null) bloqueNuevo(widget.mundo!)],
              'discount': 0,
              'iva': false,
              'split': [50, 50],
              'note': '',
              'owner_id': yo,
            }
          : await repo.una(widget.id);
      m['blocks'] = clonar(m['blocks'] ?? <dynamic>[]);
      m['split'] = List<dynamic>.from((m['split'] as List?) ?? const [50, 50]);
      if (!mounted) return;
      setState(() {
        q = m;
        _guardado = m['id'] != null ? '✓ Guardada' : (jsVerdad(m['client_id']) ? 'Sin guardar' : 'Sin guardar · elige el cliente');
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  TextEditingController _c(String clave, String valor) => _ctl.putIfAbsent(clave, () => TextEditingController(text: valor));

  bool get _bloqueada => const ['anticipo', 'pagada'].contains(q!['status']);

  /// changed(): agenda el guardado (0,7 s) y redibuja.
  void _cambio() {
    setState(() {});
    _timer?.cancel();
    final m = q!;
    if (!jsVerdad(m['client_id']) || '${m['title']}'.trim().isEmpty) {
      _guardado = jsVerdad(m['client_id']) ? 'Ponle un nombre para guardarla' : 'Elige el cliente para guardarla';
      return;
    }
    _guardado = '● Cambios sin guardar';
    _timer = Timer(const Duration(milliseconds: 700), _guardarYa);
  }

  Future<bool> _guardarYa({bool silencioso = false}) async {
    _timer?.cancel();
    _timer = null;
    final m = q!;
    if (!jsVerdad(m['client_id']) || '${m['title']}'.trim().isEmpty) return false;
    if (!silencioso && mounted) setState(() => _guardado = 'Guardando…');
    try {
      final f = await ref.read(cotizacionesRepoProvider).guardar(m);
      m.addAll({'id': f['id'], 'number': f['number'], 'token': f['token'], 'status': f['status'], 'created_at': f['created_at'], 'sent_at': f['sent_at']});
      ref.invalidate(cotizacionesProvider);
      if (!silencioso && mounted) setState(() => _guardado = '✓ Guardada');
      return true;
    } catch (e) {
      if (!silencioso && mounted) setState(() => _guardado = textoDeError(e));
      return false;
    }
  }

  Future<void> _patch(Map<String, Object?> campos) async {
    try {
      await ref.read(cotizacionesRepoProvider).cambiar(q!['id'] as String, campos);
      q!.addAll(campos);
      ref.invalidate(cotizacionesProvider);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _msg = textoDeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final perfil = ref.watch(perfilProvider).value;
    final fuentes = ref.watch(fuentesProvider);
    final clientes = ref.watch(clientesCotProvider).value ?? const <ClienteCot>[];
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final sinRed = ref.watch(sinConexionProvider);

    if (!puedeCotizar(perfil) && perfil != null) {
      return Scaffold(appBar: AppBar(title: const Text('Cotización')), body: RkSinPermiso(onIrAHoy: () => context.go('/hoy')));
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Cotización')), body: RkError(titulo: 'No pudimos abrir la cotización.', mensaje: textoDeError(_error), onReintentar: () {
        setState(() => _error = null);
        _cargar();
      }));
    }
    final m = q;
    if (m == null || fuentes.value == null) {
      return Scaffold(appBar: AppBar(title: const Text('Cotización')), body: fuentes.hasError ? RkError(mensaje: textoDeError(fuentes.error)) : const RkEsqueleto());
    }
    final (fu, _) = fuentes.value!;
    final t = totales(m);
    final cliente = clientes.where((x) => x.id == m['client_id']).firstOrNull;
    final bloques = (m['blocks'] as List).cast<Map<String, dynamic>>();
    final editar = !sinRed;
    final estado = m['status'] as String;
    final token = m['token'] as String?;

    return Scaffold(
      appBar: AppBar(
        title: Text(m['id'] == null ? 'Nueva cotización' : '${m['number']} · ${cliente?.nombre ?? ''}', overflow: TextOverflow.ellipsis),
        actions: [
          if (token != null) IconButton(tooltip: 'Ver el recibo', icon: const Icon(Symbols.receipt_long_sharp), onPressed: () => Abrir.enlace(enlaceCotizacion(token))),
          if (m['id'] != null)
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              icon: const Icon(Symbols.more_vert_sharp),
              enabled: editar,
              onSelected: (x) => _menu(x),
              itemBuilder: (_) => [
                if (token != null) const PopupMenuItem(value: 'pdf', child: Text('Descargar PDF (web)')),
                if (const ['enviada', 'aceptada'].contains(estado)) const PopupMenuItem(value: 'rechazar', child: Text('Marcar como rechazada')),
                if (const ['borrador', 'rechazada'].contains(estado) && perfil?.esAdmin == true) const PopupMenuItem(value: 'eliminar', child: Text('Eliminar cotización')),
              ],
            ),
        ],
      ),
      body: ListView(padding: EdgeInsets.zero, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 12),
          child: Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            RkEtiqueta('${estadosCot[estado] ?? estado}${vencida(m) ? ' · vencida' : ''}', tono: estado == 'aceptada' ? RkTono.accion : RkTono.neutra),
            Semantics(liveRegion: true, child: Text(_guardado, style: RkType.mono11.copyWith(color: _guardado.startsWith('✓') ? c.ok : c.texto3))),
          ]),
        ),
        if (_bloqueada)
          Container(
            margin: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: c.linea2)),
            child: Text('Esta cotización ya tiene pagos: los cambios en las líneas no cambian lo que ya se cobró. Si hace falta algo nuevo, mejor crea otra cotización.', style: RkType.small.copyWith(color: c.texto2)),
          ),
        _Control(
          rotulo: 'Cliente *',
          valor: cliente?.etiqueta ?? 'Elige el cliente…',
          vacio: cliente == null,
          onTap: !editar
              ? null
              : () async {
                  final x = await elegirEnHoja<String>(context, titulo: 'Cliente', opciones: [for (final cl in clientes) (cl.id, cl.etiqueta)], actual: m['client_id'] as String?, ayuda: '¿Cliente nuevo? Créalo en Clientes y vuelve.');
                  if (x != null) {
                    m['client_id'] = x;
                    _cambio();
                  }
                },
        ),
        _Campo(rotulo: 'Nombre de la cotización *', child: TextField(controller: _c('title', '${m['title'] ?? ''}'), enabled: editar, maxLength: 160, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Redes + página de citas', counterText: ''), onChanged: (v) {
                  m['title'] = v;
                  _cambio();
                })),
        Row(children: [
          Expanded(
            child: _Campo(
              rotulo: 'Validez (días)',
              child: TextField(
                controller: _c('valid', '${m['valid_days'] ?? 15}'),
                enabled: editar,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) {
                  m['valid_days'] = (int.tryParse(v) ?? 0).clamp(0, 365);
                  _cambio();
                },
              ),
            ),
          ),
          Expanded(
            child: _Control(
              rotulo: 'Te atiende',
              valor: equipo.where((p) => p.id == m['owner_id']).firstOrNull?.nombre ?? '—',
              onTap: !editar
                  ? null
                  : () async {
                      final x = await elegirEnHoja<String>(context, titulo: 'Te atiende', opciones: [for (final p in equipo) (p.id, p.nombre.isEmpty ? (p.email ?? '') : p.nombre)], actual: m['owner_id'] as String?);
                      if (x != null) {
                        m['owner_id'] = x;
                        _cambio();
                      }
                    },
            ),
          ),
        ]),
        for (var i = 0; i < bloques.length; i++) _bloque(context, fu, bloques, i, editar),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
          child: Text(mayus('+ Agregar ${bloques.isEmpty ? '' : 'otro '}bloque · cada bloque será un proyecto'), style: RkType.mono11.copyWith(color: c.texto3)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
          child: Row(children: [
            for (final w in const ['marca', 'produccion', 'web']) ...[
              if (w != 'marca') const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 6)),
                  onPressed: !editar
                      ? null
                      : () async {
                          bloques.add(bloqueNuevo(w));
                          _cambio();
                          await _agregarLinea(context, fu, bloques.last);
                        },
                  child: Column(mainAxisSize: MainAxisSize.min, children: [RkMundo(Mundo.desde(w)!, conNombre: false), const SizedBox(height: 4), Text(nombreMundo[w]!.split(' ').first.toUpperCase(), style: RkType.mono11)]),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 20),
        _Campo(
          rotulo: 'Forma de pago',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in _splits)
              ChoiceChip(
                label: Text(s.join(' / ')),
                selected: (m['split'] as List).join() == s.join(),
                onSelected: !editar ? null : (_) {
                  m['split'] = List<dynamic>.from(s);
                  _cambio();
                },
              ),
            ChoiceChip(
              label: Text(_splits.any((s) => s.join() == (m['split'] as List).join()) ? 'Otra' : (m['split'] as List).join(' / ')),
              selected: !_splits.any((s) => s.join() == (m['split'] as List).join()),
              onSelected: !editar ? null : (_) => _otraForma(),
            ),
          ]),
        ),
        for (var i = 0; i < t.cuotas.length; i++)
          _Renglon(izq: '${nombreCuota(i, t.cuotas.length)} · ${limpio(t.cuotas[i].pct)} %', der: pesos(t.cuotas[i].monto)),
        if (t.mensual > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 0),
            child: Text('Redes sigue en ${pesos(t.mensual)}${m['iva'] == true ? ' + IVA' : ''} cada mes desde el mes 2.', style: RkType.small.copyWith(color: c.texto2)),
          ),
        const SizedBox(height: 12),
        _Campo(
          rotulo: 'Descuento (\$)',
          child: TextField(
            controller: _c('disc', jsVerdad(m['discount']) ? pesos(n0(m['discount'])).substring(1) : ''),
            enabled: editar,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: '0', prefixText: '\$ '),
            onChanged: (v) {
                  m['discount'] = limpio(n0(v.replaceAll(RegExp(r'\D'), '')));
                  _cambio();
                },
          ),
        ),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
          value: m['iva'] == true,
          onChanged: !editar ? null : (x) {
                  m['iva'] = x;
                  _cambio();
                },
          title: Text('IVA 19 %', style: RkType.body.copyWith(color: c.texto)),
          subtitle: Text(m['iva'] == true ? pesos(t.iva) : 'no aplica', style: RkType.mono11.copyWith(color: c.texto2)),
        ),
        _Campo(
          rotulo: 'Nota para el cliente',
          child: TextField(
            controller: _c('note', '${m['note'] ?? ''}'),
            enabled: editar,
            maxLines: 3,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Incluye una revisión de la estrategia al mes 3.'),
            onChanged: (v) {
                  m['note'] = v;
                  _cambio();
                },
          ),
        ),
        if (_msg != null) Padding(padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.rosaTexto))),
        const SizedBox(height: 24),
      ]),
      bottomNavigationBar: _Resumen(
        t: t,
        enviar: m['id'] != null && !_bloqueada && editar ? (estado == 'borrador' ? 'ENVIAR' : 'REENVIAR') : null,
        onEnviar: _enviar,
        pagar: m['id'] != null && const ['enviada', 'aceptada', 'anticipo'].contains(estado) && editar,
        onPagar: _pagar,
      ),
    );
  }

  Widget _bloque(BuildContext context, Fuentes fu, List<Map<String, dynamic>> bloques, int i, bool editar) {
    final c = RkColors.of(context);
    final b = bloques[i];
    final mundo = Mundo.desde(b['world'] as String);
    final lineas = (b['lines'] as List).cast<Map<String, dynamic>>();
    final meta = (b['meta'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    return Container(
      margin: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: mundo?.color ?? c.linea2, width: 3), bottom: BorderSide(color: c.linea))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, 4, 4),
          child: Row(children: [
            if (mundo != null) ...[RkMundo(mundo, conNombre: false), const SizedBox(width: 8)],
            Expanded(child: Text('${b['title']}', style: RkType.bodyMedio.copyWith(color: c.texto), overflow: TextOverflow.ellipsis)),
            RkEtiqueta(cobroMundo[b['world']] ?? '', tono: RkTono.apagada),
            const SizedBox(width: 8),
            Text(pesos(totalBloque(b)), style: RkType.mono12.copyWith(color: c.texto)),
            PopupMenuButton<String>(
              tooltip: 'Opciones del bloque',
              icon: const Icon(Symbols.more_vert_sharp),
              enabled: editar,
              onSelected: (x) => _menuBloque(x, bloques, i),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'nombre', child: Text('Cambiar el nombre')),
                if (i > 0) const PopupMenuItem(value: 'subir', child: Text('Subir')),
                if (i < bloques.length - 1) const PopupMenuItem(value: 'bajar', child: Text('Bajar')),
                const PopupMenuItem(value: 'quitar', child: Text('Quitar el bloque')),
              ],
            ),
          ]),
        ),
        if (b['world'] == 'produccion') _metaProduccion(meta, b, editar),
        for (var j = 0; j < lineas.length; j++)
          InkWell(
            onTap: () => _editarLinea(context, fu, lineas, j, editar),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.fromLTRB(RkSpace.g, 10, RkSpace.g, 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${lineas[j]['name']}'.isEmpty ? 'Línea sin nombre' : '${lineas[j]['name']}', style: RkType.bodyMedio.copyWith(color: c.texto)),
                    Text(_detalleLinea(lineas[j]), style: RkType.small.copyWith(color: c.texto2)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text(pesos(totalLinea(lineas[j])), style: RkType.mono12.copyWith(color: c.texto)),
              ]),
            ),
          ),
        if (b['world'] == 'marca' && precioPlanes(b) > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 4, RkSpace.g, 0),
            child: Text('Desde el mes 2: ${pesos(precioPlanes(b))} / mes (solo el plan, antes del descuento)', style: RkType.mono11.copyWith(color: c.texto3)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: TextButton.icon(onPressed: !editar ? null : () => _agregarLinea(context, fu, b), icon: const Icon(Symbols.add_sharp, size: 20), label: const Text('AGREGAR LÍNEA')),
          ),
        ),
      ]),
    );
  }

  String _detalleLinea(Map l) {
    final cambios = (l['changes'] as List?) ?? const [];
    final origen = {'plan': 'plan', 'cambio': 'cambio al plan', 'carta': 'carta del club', 'libreria': 'librería', 'libre': 'línea libre'}[l['source']] ?? '${l['source'] ?? 'línea libre'}'.toLowerCase();
    return [
      '${limpio(nFinito(l['qty']))} × ${jsVerdad(l['unit']) ? l['unit'] : 'unidad'}',
      origen,
      if (cambios.isNotEmpty) '${cambios.length} ${cambios.length == 1 ? 'cambio' : 'cambios'}',
    ].join(' · ');
  }

  Widget _metaProduccion(Map<String, dynamic> meta, Map<String, dynamic> b, bool editar) {
    void poner(String k, Object v) {
      b['meta'] = {...meta, k: v};
      _cambio();
    }

    final tipos = (catalogoWeb['PROD_TYPES'] as List).cast<String>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: RkCampoElegible(
              texto: 'Tipo · ${meta['tipo'] ?? '—'}',
              onTap: !editar ? null : () async {
                final x = await elegirEnHoja<String>(context, titulo: 'Tipo de producción', opciones: [for (final t in tipos) (t, t)], actual: meta['tipo'] as String?);
                if (x != null) poner('tipo', x);
              },
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: TextField(
              controller: _c('dias${identityHashCode(b)}', '${meta['dias'] ?? ''}'),
              enabled: editar,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Días de rodaje'),
              onChanged: (v) => poner('dias', int.tryParse(v) ?? 0),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _c('dur${identityHashCode(b)}', '${meta['duracion'] ?? ''}'), enabled: editar, decoration: const InputDecoration(labelText: 'Duración final', hintText: '3:30 min'), onChanged: (v) => poner('duracion', v))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _c('ciu${identityHashCode(b)}', '${meta['ciudad'] ?? ''}'), enabled: editar, decoration: const InputDecoration(labelText: 'Ciudad'), onChanged: (v) => poner('ciudad', v))),
        ]),
      ]),
    );
  }

  Future<void> _agregarLinea(BuildContext context, Fuentes fu, Map<String, dynamic> b) async {
    FocusScope.of(context).unfocus(); // que el teclado no quede abierto encima de la lista
    final linea = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => AgregarLineaPage(fuentes: fu, mundo: b['world'] as String, titulo: '${b['title']}')));
    if (linea == null || !mounted) return;
    (b['lines'] as List).add(linea);
    _cambio();
    if (linea['source'] == 'libre' && '${linea['name']}'.isEmpty && context.mounted) {
      final lineas = (b['lines'] as List).cast<Map<String, dynamic>>();
      await _editarLinea(context, fu, lineas, lineas.length - 1, true);
    }
  }

  Future<void> _editarLinea(BuildContext context, Fuentes fu, List<Map<String, dynamic>> lineas, int j, bool editar) async {
    FocusScope.of(context).unfocus();
    final quitar = await mostrarLinea(context, linea: lineas[j], fuentes: fu, editar: editar, alCambiar: _cambio);
    if (quitar == true) {
      lineas.removeAt(j);
      _cambio();
    }
  }

  Future<void> _menuBloque(String x, List<Map<String, dynamic>> bloques, int i) async {
    switch (x) {
      case 'subir' || 'bajar':
        final k = i + (x == 'subir' ? -1 : 1);
        final tmp = bloques[i];
        bloques[i] = bloques[k];
        bloques[k] = tmp;
        _cambio();
      case 'quitar':
        final b = bloques[i];
        if ((b['lines'] as List).isNotEmpty && !await _confirmar('¿Quitar el bloque «${b['title']}» con sus líneas?', 'QUITAR')) return;
        bloques.removeAt(i);
        _cambio();
      case 'nombre':
        final ctl = TextEditingController(text: '${bloques[i]['title']}');
        final nuevo = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: const RoundedRectangleBorder(),
            title: const Text('Nombre del bloque'),
            content: TextField(controller: ctl, autofocus: true, textCapitalization: TextCapitalization.sentences),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCELAR')),
              FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('LISTO')),
            ],
          ),
        );
        soltarAlCerrar([ctl]);
        if (nuevo != null && nuevo.trim().isNotEmpty) {
          bloques[i]['title'] = nuevo.trim();
          _cambio();
        }
    }
  }

  Future<void> _otraForma() async {
    final ctl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        title: const Text('Otra forma de pago'),
        content: TextField(controller: ctl, autofocus: true, keyboardType: TextInputType.text, decoration: const InputDecoration(hintText: '30 / 70', helperText: 'Porcentajes que sumen 100')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('LISTO')),
        ],
      ),
    );
    soltarAlCerrar([ctl]);
    if (v == null || v.trim().isEmpty) return; // casilla vacía = como CANCELAR
    final partes = v.split(RegExp(r'[^\d]+')).map((x) => int.tryParse(x) ?? 0).where((x) => x > 0).toList();
    if (partes.isEmpty || partes.fold(0, (a, b) => a + b) != 100) {
      setState(() => _msg = 'Las cuotas deben sumar 100 %.');
      return;
    }
    _msg = null;
    q!['split'] = partes;
    _cambio();
  }

  Future<bool> _confirmar(String texto, String si) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: const RoundedRectangleBorder(),
          title: Text(texto),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(si)),
          ],
        ),
      ) ??
      false;

  Future<void> _menu(String x) async {
    final m = q!;
    switch (x) {
      case 'pdf':
        await Abrir.enlace(enlaceCotizacion(m['token'] as String, pdf: true));
      case 'rechazar':
        if (await _confirmar('¿Marcar la cotización como rechazada? Se va al archivo.', 'RECHAZADA')) await _patch({'status': 'rechazada'});
      case 'eliminar':
        if (!await _confirmar('¿Eliminar ${m['number']}? No se puede deshacer.', 'ELIMINAR')) return;
        try {
          _timer?.cancel();
          _timer = null;
          await ref.read(cotizacionesRepoProvider).eliminar(m['id'] as String);
          ref.invalidate(cotizacionesProvider);
          if (mounted) context.pop();
        } catch (e) {
          setState(() => _msg = textoDeError(e));
        }
    }
  }

  /// sendQuote: guarda, exige una línea, pasa a «Enviada» (si es borrador o venció) y ofrece el enlace.
  Future<void> _enviar() async {
    final m = q!;
    if (!await _guardarYa()) return;
    if (!(m['blocks'] as List).any((b) => ((b as Map)['lines'] as List).isNotEmpty)) {
      setState(() => _msg = 'Agrega al menos una línea antes de enviarla.');
      return;
    }
    if (m['status'] == 'borrador' || vencida(m)) await _patch({'status': 'enviada', 'sent_at': DateTime.now().toUtc().toIso8601String()});
    if (!mounted) return;
    final cliente = (ref.read(clientesCotProvider).value ?? const []).where((x) => x.id == m['client_id']).firstOrNull;
    await mostrarEnviar(context, q: m, cliente: cliente);
  }

  Future<void> _pagar() async {
    if (!await _guardarYa()) return;
    if (!mounted) return;
    final (_, reglas) = ref.read(fuentesProvider).value!;
    final cliente = (ref.read(clientesCotProvider).value ?? const []).where((x) => x.id == q!['client_id']).firstOrNull;
    final r = await mostrarPago(context, q: q!, cliente: cliente, reglas: reglas);
    if (r != null && mounted) {
      q!['status'] = r['status'];
      q!['accepted_at'] ??= DateTime.now().toUtc().toIso8601String();
      setState(() {});
    }
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.rotulo, required this.valor, this.onTap, this.vacio = false});
  final String rotulo, valor;
  final VoidCallback? onTap;
  final bool vacio;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 10, 12, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
              const SizedBox(height: 4),
              Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.bodyMedio.copyWith(color: vacio ? c.texto3 : c.texto)),
            ]),
          ),
          if (onTap != null) Icon(Symbols.expand_more_sharp, size: 20, color: c.texto3),
        ]),
      ),
    );
  }
}

class _Campo extends StatelessWidget {
  const _Campo({required this.rotulo, required this.child});
  final String rotulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 8, RkSpace.g, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
        const SizedBox(height: 6),
        child,
      ]),
    );
  }
}

class _Renglon extends StatelessWidget {
  const _Renglon({required this.izq, required this.der});
  final String izq, der;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
      child: Row(children: [
        Expanded(child: Text(izq, style: RkType.small.copyWith(color: c.texto2))),
        Text(der, style: RkType.mono12.copyWith(color: c.texto)),
      ]),
    );
  }
}

/// La franja fija de abajo (qsum del diseño): subtotal, descuento, IVA, total y las dos acciones.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.t, required this.enviar, required this.onEnviar, required this.pagar, required this.onPagar});
  final Totales t;
  final String? enviar;
  final VoidCallback onEnviar, onPagar;
  final bool pagar;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    Widget r(String a, String b) => Row(children: [Expanded(child: Text(a, style: RkType.small.copyWith(color: c.texto2))), Text(b, style: RkType.mono12.copyWith(color: c.texto))]);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 10, RkSpace.g, 10),
        decoration: BoxDecoration(color: c.s2, border: Border(top: BorderSide(color: c.linea2))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          r('Subtotal', pesos(t.suma)),
          r('Descuento', pesos(t.descuento)),
          r('IVA 19 %', t.iva > 0 ? pesos(t.iva) : 'no aplica'),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Text('TOTAL', style: RkType.mono11.copyWith(color: c.texto3))),
            Text(pesos(t.total), style: RkType.cifraGrande.copyWith(color: c.texto)),
          ]),
          if (enviar != null || pagar) ...[
            const SizedBox(height: 8),
            Row(children: [
              if (enviar != null) Expanded(child: OutlinedButton(onPressed: onEnviar, child: Text(enviar!))),
              if (enviar != null && pagar) const SizedBox(width: 8),
              if (pagar) Expanded(child: FilledButton(onPressed: onPagar, child: const Text('REGISTRAR PAGO'))),
            ]),
          ],
        ]),
      ),
    );
  }
}
