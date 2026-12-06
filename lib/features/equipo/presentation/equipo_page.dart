import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/avatar.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../clientes/presentation/acceso_hoja.dart';
import '../../cotizaciones/domain/js.dart';
import '../../proyectos/domain/proyecto.dart';
import '../../proyectos/presentation/ficha_proyecto_page.dart' show elegirPersona;
import '../data/equipo_repo.dart';
import '../domain/equipo.dart';
import 'permisos_hoja.dart';

/// 10 · Equipo (viewTeam de admin.js): Personas (y permisos, para el admin), Carga de trabajo y
/// Pagos y comisiones (solo admin). Los mensajes del equipo tienen su pantalla propia.
class EquipoPage extends ConsumerStatefulWidget {
  const EquipoPage({super.key});

  @override
  ConsumerState<EquipoPage> createState() => _EquipoPageState();
}

class _EquipoPageState extends ConsumerState<EquipoPage> {
  int _tab = 0; // 0 personas · 1 carga · 2 pagos

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final yo = ref.watch(perfilProvider).value;
    final admin = yo?.esAdmin ?? false;
    final tabs = [(0, 'Personas'), (1, 'Carga'), if (admin) (2, 'Pagos')];
    if (_tab == 2 && !admin) _tab = 0;

    Widget pestanas() => Container(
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
        );

    final cuerpo = switch (_tab) {
      1 => const _Carga(),
      2 => const _Pagos(),
      _ => const _Personas(),
    };

    return RefreshIndicator(
      color: RkColors.rosa,
      onRefresh: () async {
        ref.invalidate(equipoProvider);
        ref.invalidate(cargaProvider);
        ref.invalidate(pagosEquipoProvider);
      },
      child: CustomScrollView(slivers: [
        RkBarraGrande(
          titulo: 'Equipo',
          indice: '10',
          atras: Navigator.canPop(context),
          acciones: [
            IconButton(tooltip: 'Mensajes del equipo', icon: const Icon(Symbols.forum_sharp), onPressed: () => context.go('/mas/seccion/mensajes')),
          ],
        ),
        SliverToBoxAdapter(child: pestanas()),
        SliverToBoxAdapter(child: cuerpo),
        const SliverToBoxAdapter(child: SizedBox(height: 48)),
      ]),
    );
  }
}

Widget _error(Object? e, VoidCallback reintentar) =>
    e is SinPermiso ? const RkSinPermiso() : RkError(mensaje: textoDeError(e), onReintentar: reintentar);

void _aviso(BuildContext context, Object e) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(textoDeError(e))));

/* ==========================================================================
   Personas (y permisos)
   ========================================================================== */
class _Personas extends ConsumerWidget {
  const _Personas();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final yo = ref.watch(perfilProvider).value;
    final admin = yo?.esAdmin ?? false;
    final sinRed = ref.watch(sinConexionProvider);
    final async = ref.watch(equipoProvider);
    final gente = async.value;
    if (gente == null) return async.hasError ? _error(async.error, () => ref.invalidate(equipoProvider)) : const RkEsqueleto(filas: 4);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (admin)
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 8),
          child: OutlinedButton.icon(
            onPressed: sinRed ? null : () => _invitar(context),
            icon: const Icon(Symbols.person_add_sharp),
            label: const Text('INVITAR AL EQUIPO'),
          ),
        ),
      RkGrupo('Personas', cuenta: gente.length, icono: Symbols.groups_sharp, color: RkColors.azul),
      for (final p in gente)
        RkFila(
          inicio: avatarDe(p),
          titulo: nombreDe(p),
          subtitulo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.area?.isNotEmpty == true ? p.area! : (p.esAdmin ? 'Admin' : 'Equipo')),
            if ((p.email ?? '').isNotEmpty) Text(p.email!, style: RkType.small.copyWith(color: c.texto3)),
          ]),
          final_: admin
              ? Padding(
                  padding: const EdgeInsets.only(left: 8, right: 12),
                  child: Text(mayus(p.esAdmin ? 'Admin · todo' : nombreRolListo(p.perms)), style: RkType.mono11.copyWith(color: c.texto2)),
                )
              : null,
          onTap: admin && !sinRed ? () => _persona(context, p) : null,
        ),
    ]);
  }

  void _persona(BuildContext context, Perfil p) => mostrarHoja<void>(context, titulo: nombreDe(p), cuerpo: _HojaPersona(p: p));

  Future<void> _invitar(BuildContext context) async {
    final r = await mostrarHoja<PersonaAcceso>(context, titulo: 'Invitar al equipo', cuerpo: const _NuevaPersona());
    if (r != null && context.mounted) await mostrarAcceso(context, r);
  }
}

class _HojaPersona extends ConsumerStatefulWidget {
  const _HojaPersona({required this.p});
  final Perfil p;

  @override
  ConsumerState<_HojaPersona> createState() => _HojaPersonaState();
}

class _HojaPersonaState extends ConsumerState<_HojaPersona> {
  late final _area = TextEditingController(text: widget.p.area ?? '');
  bool _guardando = false;
  String? _msg;

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _guardarArea() async {
    setState(() => (_guardando = true, _msg = 'Guardando…'));
    try {
      await ref.read(equipoRepoProvider).cambiarArea(widget.p.id, _area.text);
      ref.invalidate(equipoProvider);
      setState(() => _msg = '✓ Área guardada');
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final p = widget.p;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(p.email ?? '', style: RkType.small.copyWith(color: c.texto2)),
      const SizedBox(height: 16),
      TextField(
        controller: _area,
        maxLength: 80,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Área', hintText: 'Edición y montaje'),
        onSubmitted: (_) => _guardarArea(),
      ),
      FilledButton(onPressed: _guardando ? null : _guardarArea, child: const Text('GUARDAR ÁREA')),
      if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2))),
      const SizedBox(height: 24),
      Text(mayus('Permisos'), style: RkType.mono12.copyWith(color: c.texto2)),
      const SizedBox(height: 8),
      if (p.esAdmin)
        Text('Admin · ve y edita todo.', style: RkType.body.copyWith(color: c.texto))
      else ...[
        Text(nombreRolListo(p.perms), style: RkType.body.copyWith(color: c.texto)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () {
            Navigator.pop(context);
            mostrarPermisos(context, p);
          },
          child: const Text('CAMBIAR PERMISOS'),
        ),
      ],
    ]);
  }
}

/// «Nueva persona en RAKÜN»: nombre, correo y WhatsApp; luego el mismo «Crear acceso» de Clientes.
class _NuevaPersona extends StatefulWidget {
  const _NuevaPersona();

  @override
  State<_NuevaPersona> createState() => _NuevaPersonaState();
}

class _NuevaPersonaState extends State<_NuevaPersona> {
  final _nombre = TextEditingController(), _correo = TextEditingController(), _tel = TextEditingController();
  String? _msg;

  @override
  void dispose() {
    for (final x in [_nombre, _correo, _tel]) {
      x.dispose();
    }
    super.dispose();
  }

  void _seguir() {
    final n = _nombre.text.trim(), e = _correo.text.trim().toLowerCase();
    if (n.isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
      setState(() => _msg = 'Falta el nombre o un correo válido.');
      return;
    }
    Navigator.pop(context, PersonaAcceso(nombre: n, correo: e, telefono: _tel.text.trim().isEmpty ? null : _tel.text.trim(), rol: 'equipo'));
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(controller: _nombre, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nombre *')),
      const SizedBox(height: 12),
      TextField(controller: _correo, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Correo *')),
      const SizedBox(height: 12),
      TextField(
        controller: _tel,
        keyboardType: TextInputType.phone,
        maxLength: 15,
        decoration: const InputDecoration(labelText: 'WhatsApp (para mandarle el enlace)', hintText: '3001234567'),
      ),
      if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.rosaTexto))),
      FilledButton(onPressed: _seguir, child: const Text('CONTINUAR')),
    ]);
  }
}

/* ==========================================================================
   Carga de trabajo (teamLoad): en la web se arrastra; aquí se toca y se elige a quién pasarla
   ========================================================================== */
class _Carga extends ConsumerWidget {
  const _Carga();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final yo = ref.watch(perfilProvider).value;
    final puedeReasignar = puede(yo, 'proyectos', editar: true) && !ref.watch(sinConexionProvider);
    final async = ref.watch(cargaProvider);
    final gente = ref.watch(equipoProvider).value;
    final filas = async.value;
    if (filas == null || gente == null) return async.hasError ? _error(async.error, () => ref.invalidate(cargaProvider)) : const RkEsqueleto(filas: 5);
    final carga = cargaDeTrabajo(filas, gente);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 8),
        child: Text(
          puedeReasignar ? 'Lo pendiente de cada persona, por fecha. Toca una tarea para pasársela a otra persona.' : 'Lo pendiente de cada persona, por fecha.',
          style: RkType.small.copyWith(color: c.texto2),
        ),
      ),
      for (final col in carga.columnas) ...[
        _CabezaColumna(col: col, max: carga.max),
        for (final d in col.items) _Tarjeta(d: d, onTap: puedeReasignar ? () => _reasignar(context, ref, d, gente) : null),
      ],
    ]);
  }

  Future<void> _reasignar(BuildContext context, WidgetRef ref, Map<String, dynamic> d, List<Perfil> gente) async {
    final r = await elegirPersona(context, titulo: 'Reasignar', equipo: gente, actual: d['assignee_id'] as String?, vacio: 'Sin asignar');
    if (r == null || r.id == d['assignee_id']) return;
    try {
      await ref.read(equipoRepoProvider).reasignar(d['id'] as String, r.id);
      ref.invalidate(cargaProvider);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('«${d['title']}» ahora es de ${r.nombre}.')));
    } catch (e) {
      if (context.mounted) _aviso(context, e);
    }
  }
}

class _CabezaColumna extends StatelessWidget {
  const _CabezaColumna({required this.col, required this.max});
  final Columna col;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final p = col.persona;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea), bottom: BorderSide(color: c.linea))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (p != null) avatarDe(p) else const RkAvatar(iniciales: '?'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p == null ? 'Sin asignar' : p.primerNombre, style: RkType.bodyMedio.copyWith(color: c.texto)),
              if ((p?.area ?? '').isNotEmpty) Text(p!.area!, style: RkType.mono11.copyWith(color: c.texto3)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(col.cuenta, style: RkType.mono12.copyWith(color: c.texto)),
            Text(col.resumen, style: RkType.mono11.copyWith(color: col.vencidos > 0 ? c.rosaTexto : c.texto3)),
          ]),
        ]),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (_, k) => Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 4,
              width: k.maxWidth * col.items.length / max,
              color: col.vencidos > 0 ? RkColors.rosa : c.texto2,
            ),
          ),
        ),
      ]),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.d, this.onTap});
  final Map<String, dynamic> d;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final e = Entregable.desdeFila(d);
    final tarde = vencido(d);
    final pr = d['projects'] as Map?;
    final mundo = Mundo.desde(pr?['world'] as String?);
    return RkFila(
      titulo: e.titulo,
      onTap: onTap,
      subtitulo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (mundo != null) Padding(padding: const EdgeInsets.only(bottom: 2), child: RkMundo(mundo)),
        Text('${pr?['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
      final_: Padding(
        padding: const EdgeInsets.only(left: 8, right: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (tarde) ...[Container(width: 6, height: 6, color: RkColors.rosa), const SizedBox(width: 6)],
          Text(etiquetaVence(e), style: RkType.mono12.copyWith(color: tarde ? c.rosaTexto : c.texto2, fontWeight: tarde ? FontWeight.w600 : null)),
          if (onTap != null) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Symbols.swap_horiz_sharp, size: 18, color: c.texto3)),
        ]),
      ),
    );
  }
}

/* ==========================================================================
   Pagos y comisiones (viewPayouts, solo admin)
   ========================================================================== */
class _Pagos extends ConsumerWidget {
  const _Pagos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final sinRed = ref.watch(sinConexionProvider);
    final async = ref.watch(pagosEquipoProvider);
    final gente = ref.watch(equipoProvider).value;
    final d = async.value;
    if (d == null || gente == null) return async.hasError ? _error(async.error, () => ref.invalidate(pagosEquipoProvider)) : const RkEsqueleto(filas: 5);
    final lista = deudas(d.tareas, d.comisiones, gente);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 8),
        child: Text(
          'Lo que se le debe a cada quien: tareas aprobadas con valor y comisiones causadas. Lo que está en curso aparece aparte (todavía no se debe).',
          style: RkType.small.copyWith(color: c.texto2),
        ),
      ),
      if (lista.isEmpty) const RkVacio(antes: 'No se le debe', rosa: 'nada.', texto: 'Cuando haya tareas aprobadas con valor o comisiones, aparecen aquí.'),
      for (final x in lista) ...[
        Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea), bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            avatarDe(x.persona),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nombreDe(x.persona), style: RkType.bodyMedio.copyWith(color: c.texto)),
                if ((x.persona.area ?? '').isNotEmpty) Text(x.persona.area!, style: RkType.mono11.copyWith(color: c.texto3)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(mayus('Por pagar'), style: RkType.mono11.copyWith(color: c.texto3)),
              Text(pesos(x.total), style: RkType.mono12.copyWith(color: c.texto, fontWeight: FontWeight.w600)),
              if (x.enCurso != 0) Text('+ ${pesos(x.enCurso)} en curso', style: RkType.mono11.copyWith(color: c.texto3)),
            ]),
          ]),
        ),
        for (final t in x.tareas)
          RkFila(
            titulo: '${t['title']}',
            subtitulo: Text([if ((t['projects'] as Map?)?['name'] != null) '${(t['projects'] as Map)['name']}', if (jsVerdad(t['pay_note'])) '${t['pay_note']}'].join(' · ')),
            final_: _Cobro(
              monto: n0(t['pay_amount']),
              boton: t['status'] == 'aprobado' ? 'Marcar pagado' : null,
              onTap: sinRed ? null : () => _pagar(context, ref, '«${t['title']}»', pesos(n0(t['pay_amount'])), () => ref.read(equipoRepoProvider).tareaPagada(t['id'] as String)),
            ),
          ),
        for (final k in x.comisiones)
          RkFila(
            titulo: 'Comisión ${k['kind'] == 'mensual' ? 'mensual' : 'única'} · ${k['concept'] ?? ''}',
            subtitulo: Text([
              if ((k['projects'] as Map?)?['name'] != null) '${(k['projects'] as Map)['name']}',
              if (jsVerdad(k['period'])) mesDe('${k['period']}'),
              '${limpio(n0(k['pct']))} %',
            ].join(' · ')),
            final_: _Cobro(
              monto: n0(k['amount']),
              boton: 'Marcar pagada',
              onTap: sinRed ? null : () => _pagar(context, ref, 'la comisión «${k['concept'] ?? ''}»', pesos(n0(k['amount'])), () => ref.read(equipoRepoProvider).comisionPagada(k['id'] as String)),
            ),
          ),
      ],
    ]);
  }

  /// En el celular un toque es fácil de dar sin querer: se confirma antes de marcar un pago.
  Future<void> _pagar(BuildContext context, WidgetRef ref, String que, String monto, Future<void> Function() hacer) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        title: const Text('¿Marcar como pagado?'),
        content: Text('$que · $monto. Queda con la fecha de hoy.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('MARCAR')),
        ],
      ),
    );
    if (si != true) return;
    try {
      await hacer();
      ref.invalidate(pagosEquipoProvider);
    } catch (e) {
      if (context.mounted) _aviso(context, e);
    }
  }
}

class _Cobro extends StatelessWidget {
  const _Cobro({required this.monto, this.boton, this.onTap});
  final double monto;
  final String? boton; // null = en curso
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(pesos(monto), style: RkType.mono12.copyWith(color: c.texto)),
        if (boton == null)
          Text('en curso', style: RkType.mono11.copyWith(color: c.texto3))
        else
          TextButton(onPressed: onTap, child: Text(mayus(boton!))),
      ]),
    );
  }
}
