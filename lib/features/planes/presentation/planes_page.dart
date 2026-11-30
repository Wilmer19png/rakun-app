import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/env.dart';
import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/avatar.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/domain/js.dart';
import '../../cotizaciones/domain/pagos.dart';
import '../data/planes_repo.dart';
import '../domain/planes.dart';

/// 09 · Planes y precios: Recibo (consulta), Inicio (testimonios) y 🔒 Tarifas y pagos (admin).
/// El catálogo de precios y las piezas de cada plan se editan en el gestor web (decisión de Fase 2).
class PlanesPage extends ConsumerStatefulWidget {
  const PlanesPage({super.key});

  @override
  ConsumerState<PlanesPage> createState() => _PlanesPageState();
}

class _PlanesPageState extends ConsumerState<PlanesPage> {
  int _tab = 0; // 0 recibo · 1 inicio · 2 tarifas

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final yo = ref.watch(perfilProvider).value;
    final admin = yo?.esAdmin ?? false;
    final async = ref.watch(planesProvider);
    final d = async.value;
    final tabs = [(0, 'Recibo'), (1, 'Inicio'), if (admin) (2, 'Tarifas 🔒')];
    if (_tab == 2 && !admin) _tab = 0;

    Widget cuerpo;
    if (d == null) {
      cuerpo = async.hasError
          ? (async.error is SinPermiso ? const RkSinPermiso() : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(planesProvider)))
          : const RkEsqueleto(filas: 6);
    } else {
      cuerpo = switch (_tab) {
        1 => _Inicio(d: d, editar: puede(yo, 'planes', editar: true)),
        2 => _Tarifas(key: ValueKey(d.fechas['pagos']), d: d),
        _ => _Recibo(d: d),
      };
    }

    return CustomScrollView(slivers: [
      RkBarraGrande(
        titulo: 'Planes y precios',
        indice: '09',
        atras: Navigator.canPop(context),
        acciones: [IconButton(tooltip: 'Actualizar', icon: const Icon(Symbols.refresh_sharp), onPressed: () => ref.invalidate(planesProvider))],
      ),
      SliverToBoxAdapter(
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            for (final (i, t) in tabs)
              Expanded(
                child: Semantics(
                  selected: i == _tab,
                  button: true,
                  child: InkWell(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: i == _tab ? RkColors.rosa : Colors.transparent, width: 3))),
                      child: Text(t, style: RkType.bodyMedio.copyWith(color: i == _tab ? c.texto : c.texto2)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      SliverToBoxAdapter(child: cuerpo),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 24, RkSpace.g, 48),
          child: InkWell(
            onTap: () => Abrir.enlace('${Env.webUrl}/admin.html'),
            child: Text(
              'Los precios de Redes, Web y Producción y las piezas de cada plan se editan en el gestor web: son tablas densas que cambian la página pública. Toca para abrirlo.',
              style: RkType.small.copyWith(color: c.texto3),
            ),
          ),
        ),
      ),
    ]);
  }
}

String _fecha(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  const m = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${m[d.month - 1]} ${d.year}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'a. m.' : 'p. m.'}';
}

/* ==========================================================================
   Recibo (consulta)
   ========================================================================== */
class _Recibo extends StatelessWidget {
  const _Recibo({required this.d});
  final DatosPlanes d;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final r = d.recibo;
    Widget dato(String rotulo, Object? v) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
            const SizedBox(height: 2),
            SelectableText(jsVerdad(v) ? '$v' : '—', style: RkType.body.copyWith(color: c.texto)),
          ]),
        );
    final metodos = d.cobro == null ? null : metodosCobro(d.cobro!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Estos datos salen en el recibo de cada cotización (el enlace y el PDF que recibe el cliente). Se cambian en el gestor web.', style: RkType.small.copyWith(color: c.texto2)),
        if (d.fechas['recibo']?.isNotEmpty == true)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Publicado el ${_fecha(d.fechas['recibo'])}', style: RkType.mono11.copyWith(color: c.texto3))),
        const SizedBox(height: 16),
        dato('Razón social o nombre', r['legal']),
        dato('NIT o cédula', r['nit']),
        dato('Ciudad', r['city']),
        dato('WhatsApp de contacto', r['whatsapp']),
        if (metodos != null) ...[
          RkGrupo('Métodos de pago 🔒', cuenta: metodos.length, icono: Symbols.account_balance_sharp, color: RkColors.amarillo),
          const SizedBox(height: 8),
          if (metodos.isEmpty) Text('Ninguno con datos.', style: RkType.body.copyWith(color: c.texto3)),
          for (final (n, v) in metodos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(n),
              subtitle: Text(v),
              trailing: IconButton(
                tooltip: 'Copiar',
                icon: const Icon(Symbols.content_copy_sharp),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: v.split(' · ').first));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copiado')));
                },
              ),
            ),
          Text('Solo los ve quien tiene el enlace de una cotización.', style: RkType.small.copyWith(color: c.texto3)),
          const SizedBox(height: 16),
        ],
        dato('Nota de pago', r['payInfo']),
        dato('Condiciones', r['terms']),
      ]),
    );
  }
}

/* ==========================================================================
   Inicio: prender/apagar testimonios (se publica en la página)
   ========================================================================== */
class _Inicio extends ConsumerStatefulWidget {
  const _Inicio({required this.d, required this.editar});
  final DatosPlanes d;
  final bool editar;

  @override
  ConsumerState<_Inicio> createState() => _InicioState();
}

class _InicioState extends ConsumerState<_Inicio> {
  late bool _testimonios = testimoniosVisibles(widget.d.sitio);
  bool _ocupado = false;
  String? _msg;

  bool get _sucio => _testimonios != testimoniosVisibles(widget.d.sitio);

  Future<void> _publicar() async {
    final yo = ref.read(perfilProvider).value?.id;
    if (yo == null) return;
    setState(() => (_ocupado = true, _msg = 'Publicando…'));
    try {
      await ref.read(planesRepoProvider).publicarSitio({...widget.d.sitio, 'testimonios': _testimonios}, yo);
      ref.invalidate(planesProvider);
      setState(() => _msg = 'Publicado ahora · ya se ve en la página');
    } catch (e) {
      setState(() => _msg = RegExp('plan_catalog_id_check').hasMatch('$e') ? 'Falta correr supabase/fase8.sql en Supabase para guardar esto.' : textoDeError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final editar = widget.editar && !ref.watch(sinConexionProvider);
    final f = widget.d.fechas['sitio'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Secciones del Inicio que puedes mostrar u ocultar. Toca «Publicar en la página» para que se aplique.', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('«Lo que dicen»'),
          subtitle: const Text('Los testimonios de clientes (en «¿Por qué RAKÜN?»)'),
          value: _testimonios,
          onChanged: editar && !_ocupado ? (v) => setState(() => (_testimonios = v, _msg = null)) : null,
        ),
        const SizedBox(height: 8),
        Text(
          _msg ?? (_sucio ? '● Hay cambios sin publicar · la página todavía muestra la versión anterior' : (f?.isNotEmpty == true ? '✓ Publicado por última vez el ${_fecha(f)}' : '✓ Aún no se ha publicado: «Lo que dicen» se ve en el Inicio')),
          style: RkType.small.copyWith(color: _sucio ? c.rosaTexto : c.texto3),
        ),
        if (editar) ...[
          const SizedBox(height: 12),
          FilledButton(onPressed: _sucio && !_ocupado ? _publicar : null, child: const Text('PUBLICAR EN LA PÁGINA')),
        ],
      ]),
    );
  }
}

/* ==========================================================================
   🔒 Tarifas y pagos (pagosEditHTML): comisión del manager, pagos por pieza y quién cubre cada rol
   ========================================================================== */
class _Tarifas extends ConsumerStatefulWidget {
  const _Tarifas({super.key, required this.d});
  final DatosPlanes d;

  @override
  ConsumerState<_Tarifas> createState() => _TarifasState();
}

class _TarifasState extends ConsumerState<_Tarifas> {
  late Map<String, dynamic> _p = clonar(widget.d.reglas.pagos);
  late final String _guardado = widget.d.pagosGuardados == null ? '' : jsonEncode(widget.d.reglas.pagos);
  int _sub = 0;
  int _ver = 0; // al descartar, los campos se vuelven a crear
  bool _ocupado = false;
  String? _msg;

  bool get _sucio => jsonEncode(_p) != _guardado;
  Map get _redes => widget.d.reglas.redes;
  Map get _piezas => widget.d.reglas.piezas;

  void _poner(String ruta, Object? v) => setState(() => (_p = conValor(_p, ruta, v), _msg = null));

  Future<void> _guardar() async {
    final yo = ref.read(perfilProvider).value?.id;
    if (yo == null) return;
    setState(() => (_ocupado = true, _msg = 'Guardando…'));
    try {
      await ref.read(planesRepoProvider).guardarPagos(_p, yo);
      ref.invalidate(planesProvider);
    } catch (e) {
      setState(() => (_ocupado = false, _msg = RegExp('app_settings').hasMatch('$e') ? 'Falta correr supabase/fase9.sql en Supabase.' : textoDeError(e)));
    }
  }

  Widget _pct(String ruta, String etiqueta) => _CampoNum(
        key: ValueKey('pct:$ruta:$_ver'),
        inicial: textoPct(_valor(ruta)),
        sufijo: '%',
        etiqueta: etiqueta,
        habilitado: !_ocupado,
        alCambiar: (t) => _poner(ruta, leerPct(t)),
      );

  Widget _plata(String ruta, String etiqueta) => _CampoNum(
        key: ValueKey('cop:$ruta:$_ver'),
        inicial: '${_valor(ruta) ?? ''}',
        prefijo: r'$',
        etiqueta: etiqueta,
        ancho: 130,
        habilitado: !_ocupado,
        alCambiar: (t) => _poner(ruta, leerPrecio(t)),
      );

  Object? _valor(String ruta) {
    Object? o = _p;
    for (final k in ruta.split('.')) {
      o = (o as Map?)?[k];
    }
    return o;
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final sinRed = ref.watch(sinConexionProvider);
    final f = widget.d.fechas['pagos'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, t) in const [(0, 'Comisión del manager'), (1, 'Pagos por pieza'), (2, 'Quién cubre cada rol')])
            ChoiceChip(label: Text(t), selected: _sub == i, onSelected: (_) => setState(() => _sub = i)),
        ]),
        const SizedBox(height: 12),
        Text(
          'Solo tú ves esta pestaña. Los campos se editan; lo demás se calcula con los precios de Redes y las piezas de cada plan. El manager cobra cada mes mientras el cliente esté activo y haya pagado. La pauta no genera comisión. Todo se redondea a la centena.',
          style: RkType.small.copyWith(color: c.texto2),
        ),
        const SizedBox(height: 8),
        switch (_sub) {
          1 => _piezasTab(c),
          2 => _cubre(c),
          _ => _manager(c),
        },
        const SizedBox(height: 16),
        Text(
          _msg ?? (_sucio ? '● Hay cambios sin guardar' : (f?.isNotEmpty == true ? '✓ Guardado el ${_fecha(f)}' : '✓ Aún no se ha guardado: estos son % de ejemplo')),
          style: RkType.small.copyWith(color: _sucio ? c.rosaTexto : c.texto3),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _sucio && !_ocupado ? () => setState(() => (_p = clonar(widget.d.reglas.pagos), _msg = null, _ver++)) : null,
              child: const Text('DESCARTAR'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _sucio && !_ocupado && !sinRed ? _guardar : null, child: const Text('GUARDAR'))),
        ]),
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Aplica a las ventas nuevas.', style: RkType.small.copyWith(color: c.texto3))),
      ]),
    );
  }

  Widget _fila(RkColors c, String a, String b, {bool fuerte = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(a, style: RkType.small.copyWith(color: c.texto2))),
          Text(b, style: RkType.mono12.copyWith(color: fuerte ? c.ok : c.texto, fontWeight: fuerte ? FontWeight.w600 : null)),
        ]),
      );

  Widget _titulo(RkColors c, String t, [String? d]) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(mayus(t), style: RkType.mono12.copyWith(color: c.texto)),
          if (d != null) Text(d, style: RkType.small.copyWith(color: c.texto3)),
        ]),
      );

  Widget _caja(RkColors c, List<Widget> hijos) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: c.linea)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
      );

  Widget _manager(RkColors c) {
    Widget plan(String cat, String lv) {
      final p = mapas(mapas(_redes['cats']).where((x) => x['key'] == cat).firstOrNull?['plans']).where((x) => x['name'] == lv).firstOrNull;
      if (p == null) return const SizedBox();
      final a = managerDePlan(_p, _redes, cat, lv, false)!;
      final b = managerDePlan(_p, _redes, cat, lv, true)!;
      final base = 'manager.$cat.$lv';
      return _caja(c, [
        Row(children: [Expanded(child: Text(lv, style: RkType.bodyMedio.copyWith(color: c.texto))), Text(pesos(nPagos(p['ed'])), style: RkType.mono12.copyWith(color: c.texto2))]),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: Text('Venta', style: RkType.small.copyWith(color: c.texto2))), _pct('$base.venta', '% venta $lv'), SizedBox(width: 96, child: Text(pesos(a.venta), textAlign: TextAlign.end, style: RkType.mono12.copyWith(color: c.texto)))]),
        if (cat == 'gestion')
          Row(children: [
            Expanded(child: Text('Operación · base ${pesos(a.opBase)}', style: RkType.small.copyWith(color: c.texto2))),
            _pct('$base.operacion', '% operación $lv'),
            SizedBox(width: 96, child: Text(pesos(a.operacion), textAlign: TextAlign.end, style: RkType.mono12.copyWith(color: c.texto))),
          ]),
        Row(children: [
          Expanded(child: Text('Grabación · extra ${pesos(b.recExtra)}', style: RkType.small.copyWith(color: c.texto2))),
          _pct('$base.grabacion', '% grabación $lv'),
          SizedBox(width: 96, child: Text(pesos(b.grabacion), textAlign: TextAlign.end, style: RkType.mono12.copyWith(color: c.texto))),
        ]),
        const Divider(height: 16),
        _fila(c, 'Total sin grabación', pesos(a.total), fuerte: true),
        _fila(c, 'Total con grabación', pesos(b.total), fuerte: true),
      ]);
    }

    Widget extra(String nombre, double precio) {
      final m = managerUnaVez(_p, nombre, precio);
      return _caja(c, [
        Row(children: [Expanded(child: Text(nombre, style: RkType.bodyMedio.copyWith(color: c.texto))), Text(pesos(precio), style: RkType.mono12.copyWith(color: c.texto2))]),
        _fila(c, 'Venta', pesos(m.venta)),
        _fila(c, 'Operación', pesos(m.operacion)),
        _fila(c, 'Total manager', pesos(m.venta + m.operacion), fuerte: true),
        _fila(c, 'Queda agencia', pesos(precio - m.venta - m.operacion)),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _titulo(c, 'Gestión completa · por mes', 'Venta + operación + grabación. La base de operación es el precio de Gestión completa menos el de Solo contenido del mismo nivel.'),
      for (final lv in niveles3) plan('gestion', lv),
      _titulo(c, 'Solo contenido · por mes', 'Sin campañas = sin operación.'),
      for (final lv in niveles3) plan('contenido', lv),
      _titulo(c, 'Una sola vez · ventas sueltas'),
      Row(children: [Expanded(child: Text('Video suelto (ágil, Pro, Premium) · también los que se agregan a un plan', style: RkType.small.copyWith(color: c.texto2))), _pct('manager.video', '% video suelto')]),
      const SizedBox(height: 8),
      Row(children: [Expanded(child: Text('Todo lo demás de la carta del club, web y producción', style: RkType.small.copyWith(color: c.texto2))), _pct('manager.otros', '% lo demás')]),
      _titulo(c, 'Campañas extra · por encima del plan'),
      Row(children: [
        Expanded(child: Text('Venta', style: RkType.small.copyWith(color: c.texto2))),
        _pct('manager.extras.venta', '% venta campañas extra'),
        const SizedBox(width: 16),
        Text('Operación', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(width: 8),
        _pct('manager.extras.operacion', '% operación campañas extra'),
      ]),
      const SizedBox(height: 8),
      extra('Campaña extra', 300000),
      extra('Retargeting extra', 200000),
    ]);
  }

  Widget _piezasTab(RkColors c) {
    double lista(String k) => n0(((_piezas['items'] as Map)[k] as Map?)?['price']);
    final ed = _p['editor'] as Map;
    Map? plan(String cat, String lv) => mapas(mapas(_redes['cats']).where((x) => x['key'] == cat).firstOrNull?['plans']).where((x) => x['name'] == lv).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _titulo(c, 'Editor · por video entregado y aprobado'),
      Row(children: [
        Expanded(child: Text('Pago', style: RkType.small.copyWith(color: c.texto2))),
        _pct('editor.pct', 'Pago al editor, % del precio'),
        const SizedBox(width: 16),
        Text('Ronda extra', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(width: 8),
        _pct('editor.ronda', 'Ronda extra, % del precio'),
      ]),
      const SizedBox(height: 8),
      for (final (k, n) in videosEditor)
        _caja(c, [
          Row(children: [Expanded(child: Text(n, style: RkType.bodyMedio.copyWith(color: c.texto))), Text(pesos(lista(k)), style: RkType.mono12.copyWith(color: c.texto2))]),
          _fila(c, 'Pago al editor', pesos(r100(lista(k) * nPagos(ed['pct']) / 100)), fuerte: true),
          _fila(c, 'Ronda extra', pesos(r100(lista(k) * nPagos(ed['ronda']) / 100))),
        ]),
      _titulo(c, 'Grabación · por sesión, para quien graba'),
      Row(children: [Expanded(child: Text('De lo que suma la grabación al plan', style: RkType.small.copyWith(color: c.texto2))), _pct('camara.pct', 'Quien graba, % de la grabación del plan')]),
      const SizedBox(height: 8),
      for (final lv in niveles3)
        _caja(c, [
          Text(lv, style: RkType.bodyMedio.copyWith(color: c.texto)),
          for (final (cat, n) in const [('contenido', 'Solo contenido'), ('gestion', 'Gestión completa')])
            _fila(c, n, () {
              final p = plan(cat, lv);
              return p == null ? '—' : pesos(r100((nPagos(p['rec']) - nPagos(p['ed'])) * nPagos((_p['camara'] as Map)['pct']) / 100));
            }(), fuerte: true),
        ]),
      _titulo(c, 'Diseñadora · por pieza'),
      for (final (k, n) in const [('guion', 'Guion'), ('carrusel', 'Carrusel'), ('parrilla', 'Parrilla · por cliente al mes')])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [Expanded(child: Text(n, style: RkType.small.copyWith(color: c.texto2))), _plata('diseno.$k', 'Pago por $n')]),
        ),
      for (final lv in niveles3)
        () {
          final t = equipoDePlan(_p, _piezas, partesDePlan(_piezas, _redes, 'gestion', lv, false));
          final cuenta = (t['count'] as Map?) ?? const {};
          return _caja(c, [
            Text('Gestión $lv · al mes', style: RkType.bodyMedio.copyWith(color: c.texto)),
            _fila(c, 'Guiones · ${limpio(n0(cuenta['guion']))}', pesos(n0(t['guiones']))),
            _fila(c, 'Carruseles · ${limpio(n0(cuenta['carrusel']))}', pesos(n0(t['carruseles']))),
            _fila(c, 'Parrilla', pesos(n0(t['parrilla']))),
            _fila(c, 'Total', pesos(n0(t['diseno'])), fuerte: true),
          ]);
        }(),
      Text('Las cantidades salen de 09 → Piezas de cada plan. Si un cliente personaliza su plan, el pago sigue lo que de verdad se entrega.', style: RkType.small.copyWith(color: c.texto3)),
    ]);
  }

  Widget _cubre(RkColors c) {
    final gente = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final cover = (_p['cover'] as Map?) ?? const {};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      for (final (rol, n) in rolesPago) ...[
        Text(n, style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 6),
        RkCampoElegible(
          texto: gente.where((p) => p.id == cover[rol]).map(nombreDe).firstOrNull ?? 'Nadie aún',
          vacio: gente.every((p) => p.id != cover[rol]),
          onTap: _ocupado
              ? null
              : () async {
                  final r = await elegirEnHoja<String>(
                    context,
                    titulo: n.split(' · ').first,
                    opciones: [('', 'Nadie aún'), for (final p in gente) (p.id, nombreDe(p))],
                    actual: '${cover[rol] ?? ''}',
                  );
                  if (r != null) _poner('cover.$rol', r.isEmpty ? null : r);
                },
        ),
        const SizedBox(height: 14),
      ],
      Text(
        'Hoy el mismo manager hace venta y operación: pon a la misma persona en las dos. Si cambia, cada persona cobra su parte. Cada quien ve en el Tarifario cuánto gana por producto.',
        style: RkType.small.copyWith(color: c.texto3),
      ),
    ]);
  }
}

/// Un campo numérico corto (% o $) que guarda al escribir.
class _CampoNum extends StatefulWidget {
  const _CampoNum({super.key, required this.inicial, required this.etiqueta, required this.alCambiar, this.sufijo, this.prefijo, this.ancho = 76, this.habilitado = true});
  final String inicial, etiqueta;
  final String? sufijo, prefijo;
  final double ancho;
  final bool habilitado;
  final ValueChanged<String> alCambiar;

  @override
  State<_CampoNum> createState() => _CampoNumState();
}

class _CampoNumState extends State<_CampoNum> {
  late final _c = TextEditingController(text: widget.inicial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.ancho,
        child: Semantics(
          label: widget.etiqueta,
          child: TextField(
            controller: _c,
            enabled: widget.habilitado,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.end,
            decoration: InputDecoration(isDense: true, suffixText: widget.sufijo, prefixText: widget.prefijo, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
            onChanged: widget.alCambiar,
          ),
        ),
      );
}
