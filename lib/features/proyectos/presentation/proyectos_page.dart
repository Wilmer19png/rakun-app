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
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../parrillas/data/parrilla_repo.dart';
import '../data/proyectos_repo.dart';
import '../../portal/presentation/portal_widgets.dart' show LineaDeTiempo;
import '../domain/proyecto.dart';
import 'nuevo_proyecto_hoja.dart';

enum _Filtro {
  activos('Activos'),
  marca('Redes'),
  produccion('Producción'),
  web('Web'),
  mios('Míos'),
  terminados('Terminados');

  const _Filtro(this.nombre);
  final String nombre;
}

/// 03 · Proyectos: lista con filtro (activos, por mundo, míos, terminados), etapa y vencidos.
/// La pestaña Cotizaciones llega con P2.
class ProyectosPage extends ConsumerStatefulWidget {
  const ProyectosPage({super.key});

  @override
  ConsumerState<ProyectosPage> createState() => _ProyectosPageState();
}

class _ProyectosPageState extends ConsumerState<ProyectosPage> {
  _Filtro _filtro = _Filtro.activos;
  bool _buscando = false;
  String _q = '';

  bool _pasa(Proyecto p, _Filtro f, String? yo) => switch (f) {
        _Filtro.activos => p.estado == EstadoProyecto.activo,
        _Filtro.marca => p.mundo == Mundo.marca && p.estado != EstadoProyecto.terminado,
        _Filtro.produccion => p.mundo == Mundo.produccion && p.estado != EstadoProyecto.terminado,
        _Filtro.web => p.mundo == Mundo.web && p.estado != EstadoProyecto.terminado,
        _Filtro.mios => p.aCargo == yo && p.estado != EstadoProyecto.terminado,
        _Filtro.terminados => p.estado == EstadoProyecto.terminado,
      };

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(proyectosProvider);
    final pendientes = ref.watch(pendientesPorProyectoProvider).value ?? const {};
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final perfil = ref.watch(perfilProvider).value;
    final datos = async.value;
    final sinRed = ref.watch(sinConexionProvider) || (datos?.desdeCache ?? false);
    final editar = puede(perfil, 'proyectos', editar: true) && !sinRed;

    final barra = RkBarraGrande(
      titulo: 'Proyectos',
      indice: '03',
      atras: Navigator.canPop(context),
      acciones: [
        IconButton(
          tooltip: _buscando ? 'Cerrar búsqueda' : 'Buscar',
          icon: Icon(_buscando ? Symbols.close_sharp : Symbols.search_sharp),
          onPressed: () => setState(() {
            _buscando = !_buscando;
            if (!_buscando) _q = '';
          }),
        ),
        IconButton(tooltip: 'Actualizar', icon: const Icon(Symbols.refresh_sharp), onPressed: () => ref.invalidate(proyectosProvider)),
      ],
    );

    if (datos == null) {
      final cuerpo = async.hasError
          ? (async.error is SinPermiso
              ? RkSinPermiso(onIrAHoy: () => context.go('/hoy'))
              : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(proyectosProvider)))
          : const RkEsqueleto();
      return CustomScrollView(slivers: [barra, SliverToBoxAdapter(child: cuerpo)]);
    }

    final buscados = datos.valor.where((p) => p.coincide(_q)).toList();
    final cuenta = {for (final f in _Filtro.values) f: buscados.where((p) => _pasa(p, f, perfil?.id)).length};
    final lista = buscados.where((p) => _pasa(p, _filtro, perfil?.id)).toList();

    return Stack(children: [
      RefreshIndicator(
        color: RkColors.rosa,
        onRefresh: () => ref.refresh(proyectosProvider.future),
        child: CustomScrollView(slivers: [
          barra,
          if (datos.desdeCache) SliverToBoxAdapter(child: RkSinConexion(desde: horaCorta(datos.guardadoA!))),
          if (_buscando)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
                child: TextField(
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _q = v),
                  decoration: const InputDecoration(hintText: 'Proyecto, cliente, plan, etapa…', prefixIcon: Icon(Symbols.search_sharp)),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 60,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6), children: [
                for (final f in _Filtro.values)
                  _Chip(
                    nombre: f.nombre,
                    cuenta: cuenta[f] ?? 0,
                    on: f == _filtro,
                    mundo: switch (f) {
                      _Filtro.marca => Mundo.marca,
                      _Filtro.produccion => Mundo.produccion,
                      _Filtro.web => Mundo.web,
                      _ => null,
                    },
                    onTap: () => setState(() => _filtro = f),
                  ),
              ]),
            ),
          ),
          if (datos.valor.isEmpty)
            const SliverToBoxAdapter(
              child: RkVacio(antes: 'Nada', rosa: 'arrancó aún.', texto: 'Crea el primero para un cliente, o registra el anticipo de una cotización y se crea solo.'),
            )
          else if (lista.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(RkSpace.g),
                child: Text(_q.isNotEmpty ? 'Nada con «$_q» en ${_filtro.nombre}.' : 'Nada en ${_filtro.nombre}.', style: RkType.body.copyWith(color: c.texto2)),
              ),
            )
          else
            SliverList.builder(
              itemCount: lista.length,
              itemBuilder: (_, i) => TarjetaProyectoEquipo(
                key: ValueKey(lista[i].id),
                p: lista[i],
                pendientes: pendientes[lista[i].id] ?? const [],
                equipo: equipo,
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ]),
      ),
      if (editar)
        Positioned(right: RkSpace.g, bottom: 16, child: RkFab(etiqueta: 'Nuevo proyecto', onPressed: () => mostrarNuevoProyecto(context))),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.nombre, required this.cuenta, required this.on, required this.onTap, this.mundo});
  final String nombre;
  final int cuenta;
  final bool on;
  final Mundo? mundo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: on,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: on ? c.texto : Colors.transparent, border: Border.all(color: on ? c.texto : c.linea2)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (mundo != null) ...[RkMundo(mundo!, conNombre: false), const SizedBox(width: 6)],
                Text(nombre, style: RkType.small.copyWith(fontWeight: FontWeight.w500, color: on ? c.fondo : c.texto2)),
                const SizedBox(width: 8),
                Text('$cuenta', style: RkType.mono11.copyWith(color: on ? c.fondo : c.texto3)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un proyecto como tarjeta que se despliega (Wilmer, 2026-11-30: «dividirlo por proyectos y de ahí
/// que se despliegue todo»). Cerrada: mundo, cliente, nombre, línea de tiempo de etapas y avisos.
/// Abierta: lo que falta (entregables pendientes) y los botones para entrar al proyecto o a su parrilla.
class TarjetaProyectoEquipo extends ConsumerStatefulWidget {
  const TarjetaProyectoEquipo({super.key, required this.p, required this.pendientes, required this.equipo});
  final Proyecto p;
  final List<Entregable> pendientes;
  final List<Perfil> equipo;

  @override
  ConsumerState<TarjetaProyectoEquipo> createState() => _TarjetaProyectoEquipoState();
}

class _TarjetaProyectoEquipoState extends ConsumerState<TarjetaProyectoEquipo> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final p = widget.p;
    final etapas = p.etapas;
    final i = etapas.indexOf(p.etapa ?? '');
    final actual = i < 0 ? 0 : i;
    final vencidos = widget.pendientes.where((e) => plazoDe(e) == Plazo.vencido).length;
    final responsable = widget.equipo.where((x) => x.id == p.aCargo).firstOrNull;
    Perfil? persona(String? id) => widget.equipo.where((x) => x.id == id).firstOrNull;

    return Container(
      margin: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 10),
      decoration: BoxDecoration(border: Border.all(color: vencidos > 0 ? RkColors.rosa : c.linea2, width: vencidos > 0 ? 2 : 1)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // cabecera: se toca para desplegar
        Semantics(
          button: true,
          expanded: _abierta,
          label: '${p.nombre}, ${p.clienteNombre ?? ''}, etapa ${etapas.isEmpty ? p.etapa ?? '' : '${actual + 1} de ${etapas.length}'}${vencidos > 0 ? ', $vencidos vencidos' : ''}',
          excludeSemantics: true,
          child: InkWell(
            onTap: () => setState(() => _abierta = !_abierta),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  RkMundo(p.mundo),
                  const SizedBox(width: 8),
                  Expanded(child: Text(p.clienteNombre ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.mono12.copyWith(color: c.texto2))),
                  if (p.estado != EstadoProyecto.activo) ...[RkEtiqueta(p.estado.nombre, tono: RkTono.apagada), const SizedBox(width: 8)],
                  if (responsable != null) avatarDe(responsable, chico: true),
                  const SizedBox(width: 4),
                  Icon(_abierta ? Symbols.expand_less_sharp : Symbols.expand_more_sharp, color: c.texto2),
                ]),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(mayus(p.nombre), maxLines: 2, overflow: TextOverflow.ellipsis, style: RkType.display(24, height: .92).copyWith(color: c.texto))),
                  if (etapas.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '${actual + 1}', style: RkType.display(30, height: .8).copyWith(color: RkColors.rosa)),
                        TextSpan(text: '/${etapas.length}', style: RkType.mono12.copyWith(color: c.texto3)),
                      ])),
                    ),
                ]),
                if (etapas.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(padding: const EdgeInsets.only(right: 6), child: LineaDeTiempo(etapas: etapas, actual: actual)),
                ],
                const SizedBox(height: 10),
                Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('AHORA ', style: RkType.mono11.copyWith(color: c.texto3)),
                    Text(mayus(p.etapa ?? '—'), style: RkType.display(16, height: 1).copyWith(color: c.texto)),
                  ]),
                  _Dato(icono: Symbols.checklist_sharp, texto: widget.pendientes.isEmpty ? 'al día' : '${widget.pendientes.length} pendientes'),
                  if (vencidos > 0) _Dato(icono: Symbols.warning_sharp, texto: vencidos == 1 ? '1 vencido' : '$vencidos vencidos', urgente: true),
                ]),
              ]),
            ),
          ),
        ),
        // lo que se despliega
        _Despliegue(
          child: !_abierta
              ? const SizedBox(width: double.infinity)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(height: 1, color: c.linea),
                  if ((p.plan ?? '').isNotEmpty || p.fin != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                      child: Wrap(spacing: 14, runSpacing: 6, children: [
                        if ((p.plan ?? '').isNotEmpty) _Dato(icono: Symbols.sell_sharp, texto: p.plan!),
                        if (p.fin != null) _Dato(icono: Symbols.flag_sharp, texto: 'Entrega ${fechaCorta(p.fin!)}'),
                      ]),
                    ),
                  if (widget.pendientes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                      child: Text('No hay entregables pendientes.', style: RkType.small.copyWith(color: c.texto2)),
                    )
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                      child: Text('LO QUE FALTA', style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto3)),
                    ),
                    for (final e in widget.pendientes.take(6)) _Pendiente(e: e, hace: persona(e.hace)),
                    if (widget.pendientes.length > 6)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: Text('y ${widget.pendientes.length - 6} más en el proyecto', style: RkType.small.copyWith(color: c.texto2)),
                      ),
                  ],
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => context.push('/proyectos/${p.id}'),
                          icon: const Icon(Symbols.open_in_full_sharp, size: 18),
                          label: const Text('ABRIR'),
                        ),
                      ),
                      if (p.mundo == Mundo.marca) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            ref.read(seleccionParrillaProvider.notifier).proyecto(p.id);
                            // la parrilla está en la barra de abajo o en Más, según el rol (como la ficha)
                            barraPara(ref.read(perfilProvider).value).contains(Destino.parrillas) ? context.go('/parrillas') : context.push('/mas/seccion/parrillas');
                          },
                          icon: const Icon(Symbols.grid_view_sharp, size: 18),
                          label: const Text('PARRILLA'),
                        ),
                      ],
                    ]),
                  ),
                ]),
        ),
      ]),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto, this.urgente = false});
  final IconData icono;
  final String texto;
  final bool urgente;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final color = urgente ? (c.esClaro ? c.texto : RkColors.rosa) : c.texto2;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (urgente && c.esClaro) Container(width: 6, height: 6, margin: const EdgeInsets.only(right: 5), color: RkColors.rosa),
      Icon(icono, size: 16, color: urgente && !c.esClaro ? RkColors.rosa : color),
      const SizedBox(width: 4),
      Text(texto, style: RkType.mono12.copyWith(color: color, fontWeight: urgente ? FontWeight.w600 : null)),
    ]);
  }
}

/// Un entregable pendiente dentro de la tarjeta: quién lo hace, título y para cuándo.
class _Pendiente extends StatelessWidget {
  const _Pendiente({required this.e, this.hace});
  final Entregable e;
  final Perfil? hace;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final tarde = plazoDe(e) == Plazo.vencido;
    return InkWell(
      onTap: () => context.push('/hoy/tarea/${e.id}'),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea))),
        child: Row(children: [
          if (hace != null) avatarDe(hace!, chico: true) else const RkAvatar(iniciales: '—', chico: true),
          const SizedBox(width: 10),
          Expanded(child: Text(e.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.body.copyWith(color: c.texto))),
          const SizedBox(width: 8),
          if (tarde) Container(width: 6, height: 6, margin: const EdgeInsets.only(right: 5), color: RkColors.rosa),
          Text(etiquetaVence(e), style: RkType.mono12.copyWith(color: tarde ? c.rosaTexto : c.texto2, fontWeight: tarde ? FontWeight.w600 : null)),
          Icon(Symbols.chevron_right_sharp, size: 20, color: c.texto3),
        ]),
      ),
    );
  }
}

/// Se abre con animación corta; con «reducir movimiento», de una vez (AnimatedSize no admite duración 0).
class _Despliegue extends StatelessWidget {
  const _Despliegue({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(duration: const Duration(milliseconds: 180), alignment: Alignment.topCenter, child: child);
}
