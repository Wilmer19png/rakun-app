import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/documentos_repo.dart';
import '../domain/documento.dart';
import 'subir_documento_hoja.dart';

/// 07 · Documentos (viewDocuments de admin-documentos.js): filtro por cliente, carpeta y mes,
/// orden, agrupado por mes; abrir (enlace de 5 min), estado, «lo ve el cliente», eliminar y subir.
class DocumentosPage extends ConsumerStatefulWidget {
  const DocumentosPage({super.key});

  @override
  ConsumerState<DocumentosPage> createState() => _DocumentosPageState();
}

class _DocumentosPageState extends ConsumerState<DocumentosPage> {
  String? _cliente, _carpeta, _mes;
  OrdenDocs _orden = OrdenDocs.recientes;
  bool _buscando = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(documentosProvider);
    final perfil = ref.watch(perfilProvider).value;
    final datos = async.value;
    final sinRed = ref.watch(sinConexionProvider) || (datos?.desdeCache ?? false);
    final editar = puede(perfil, 'documentos', editar: true) && !sinRed;

    final barra = RkBarraGrande(
      titulo: 'Documentos',
      indice: '07',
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
        IconButton(tooltip: 'Actualizar', icon: const Icon(Symbols.refresh_sharp), onPressed: () => ref.invalidate(documentosProvider)),
      ],
    );

    if (datos == null) {
      final cuerpo = async.hasError
          ? (async.error is SinPermiso
              ? RkSinPermiso(onIrAHoy: () => context.go('/hoy'))
              : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(documentosProvider)))
          : const RkEsqueleto();
      return CustomScrollView(slivers: [barra, SliverToBoxAdapter(child: cuerpo)]);
    }

    final v = datos.valor;
    if (_cliente != null && v.nombreCliente(_cliente!) == null) _cliente = null;
    // como la web: los meses salen de lo que queda tras cliente y carpeta
    final base = filtrarDocumentos(v.docs, cliente: _cliente, carpeta: _carpeta, q: _q);
    final meses = {for (final d in base) d.mes}.toList()..sort((a, b) => b.compareTo(a));
    if (_mes != null && !meses.contains(_mes)) _mes = null;
    final lista = filtrarDocumentos(v.docs, cliente: _cliente, carpeta: _carpeta, mes: _mes, orden: _orden, q: _q);
    final porMes = _orden != OrdenDocs.nombre;
    int cuenta(String? carpeta) => filtrarDocumentos(v.docs, cliente: _cliente, carpeta: carpeta, q: _q).length;

    final filas = <Widget>[];
    for (var i = 0; i < lista.length; i++) {
      final d = lista[i];
      if (porMes && (i == 0 || lista[i - 1].mes != d.mes)) {
        filas.add(RkGrupo(nombreMes(d.mes), cuenta: lista.where((x) => x.mes == d.mes).length, icono: Symbols.folder_open_sharp));
      }
      filas.add(_Fila(d: d, datos: v, editar: editar));
    }

    return Stack(children: [
      RefreshIndicator(
        color: RkColors.rosa,
        onRefresh: () => ref.refresh(documentosProvider.future),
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
                  onChanged: (x) => setState(() => _q = x),
                  decoration: const InputDecoration(hintText: 'Nombre del documento o del archivo…', prefixIcon: Icon(Symbols.search_sharp)),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: _Control(
              rotulo: 'Cliente',
              valor: _cliente == null ? 'Todos los clientes' : v.nombreCliente(_cliente!)!,
              onTap: () async {
                final x = await elegirEnHoja<String>(
                  context,
                  titulo: 'Cliente',
                  opciones: [('', 'Todos los clientes'), for (final cl in v.clientes) (cl.$1, cl.$2)],
                  actual: _cliente ?? '',
                );
                if (x != null) setState(() => _cliente = x.isEmpty ? null : x);
              },
            ),
          ),
          SliverToBoxAdapter(
            child: _Chips(
              opciones: [(null, 'Todo'), for (final e in carpetas.entries) (e.key, e.value)],
              actual: _carpeta,
              cuenta: cuenta,
              onElegir: (k) => setState(() => _carpeta = k),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(RkSpace.g - 12, 0, RkSpace.g - 12, 0),
              child: Row(children: [
                _Menu(
                  rotulo: 'Mes',
                  valor: _mes == null ? 'Todos' : nombreMes(_mes!),
                  onTap: () async {
                    final x = await elegirEnHoja<String>(
                      context,
                      titulo: 'Mes',
                      opciones: [('', 'Todos los meses'), for (final m in meses) (m, '${nombreMes(m)} · ${base.where((d) => d.mes == m).length}')],
                      actual: _mes ?? '',
                    );
                    if (x != null) setState(() => _mes = x.isEmpty ? null : x);
                  },
                ),
                const Spacer(),
                _Menu(
                  rotulo: 'Orden',
                  valor: _orden.etiqueta,
                  onTap: () async {
                    final x = await elegirEnHoja<OrdenDocs>(context, titulo: 'Ordenar', opciones: [for (final o in OrdenDocs.values) (o, o.etiqueta)], actual: _orden);
                    if (x != null) setState(() => _orden = x);
                  },
                ),
              ]),
            ),
          ),
          if (v.docs.isEmpty)
            SliverToBoxAdapter(
              child: RkVacio(
                antes: 'Aún sin',
                rosa: 'documentos.',
                texto: editar ? 'Sube un contrato, un recibo o guarda un enlace con el botón +.' : 'Cuando el equipo suba algo, aparece aquí.',
              ),
            )
          else if (lista.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(RkSpace.g),
                child: Text(_q.isNotEmpty ? 'Nada con «$_q».' : 'No hay documentos aquí todavía.', style: RkType.body.copyWith(color: c.texto2)),
              ),
            )
          else
            SliverList.list(children: filas),
          const SliverToBoxAdapter(child: SizedBox(height: 112)),
        ]),
      ),
      if (editar)
        Positioned(
          right: RkSpace.g,
          bottom: 16,
          child: RkFab(
            etiqueta: 'Subir documento',
            onPressed: () => mostrarSubirDocumento(context, v, cliente: _cliente, carpeta: _carpeta),
          ),
        ),
    ]);
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.rotulo, required this.valor, required this.onTap});
  final String rotulo, valor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: c.linea))),
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 10, 12, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
                const SizedBox(height: 4),
                Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.bodyMedio.copyWith(color: c.texto)),
              ]),
            ),
            Icon(Symbols.expand_more_sharp, size: 20, color: c.texto3),
          ]),
        ),
      ),
    );
  }
}

/// «MES Todos ▾»: compacto, para el filtro de mes y el orden (la web los tiene en la barra de la tabla).
class _Menu extends StatelessWidget {
  const _Menu({required this.rotulo, required this.valor, required this.onTap});
  final String rotulo, valor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(mayus(rotulo), style: RkType.mono11.copyWith(color: c.texto3)),
          const SizedBox(width: 8),
          Text(valor, style: RkType.small.copyWith(color: c.texto, fontWeight: FontWeight.w500)),
          Icon(Symbols.expand_more_sharp, size: 18, color: c.texto3),
        ]),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.opciones, required this.actual, required this.cuenta, required this.onElegir});
  final List<(String?, String)> opciones;
  final String? actual;
  final int Function(String?) cuenta;
  final ValueChanged<String?> onElegir;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return SizedBox(
      height: 60,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6), children: [
        for (final (k, nombre) in opciones)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              selected: k == actual,
              button: true,
              child: InkWell(
                onTap: () => onElegir(k),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: k == actual ? c.texto : Colors.transparent, border: Border.all(color: k == actual ? c.texto : c.linea2)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(nombre, style: RkType.small.copyWith(fontWeight: FontWeight.w500, color: k == actual ? c.fondo : c.texto2)),
                      const SizedBox(width: 8),
                      Text('${cuenta(k)}', style: RkType.mono11.copyWith(color: k == actual ? c.fondo : c.texto3)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Fila extends ConsumerWidget {
  const _Fila({required this.d, required this.datos, required this.editar});
  final Documento d;
  final DatosDocumentos datos;
  final bool editar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final subio = equipo.where((p) => p.id == d.subioId).firstOrNull;
    final linea = [
      datos.nombreCliente(d.clienteId) ?? '—',
      if (d.proyectoId != null) ?datos.nombreProyecto(d.proyectoId!),
      fechaCorta(d.creado),
      if (d.peso != null && d.peso! > 0) pesoDocumento(d.peso),
      if (subio != null) 'subió ${subio.primerNombre}' else if (d.carpeta == 'material') 'subió el cliente',
    ].join(' · ');
    final estado = estadosDocumento[d.estado];

    return RkFila(
      titulo: d.titulo,
      onTap: () => abrirDocumento(context, ref, d),
      inicio: Container(
        width: 44,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border.all(color: c.linea2)),
        child: Text(d.tipo, style: RkType.mono11.copyWith(color: d.esArchivo ? c.texto : c.texto2)),
      ),
      subtitulo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(linea, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          d.visible ? TextSpan(text: '● lo ve el cliente', style: TextStyle(color: c.ok)) : TextSpan(text: 'Solo el equipo', style: TextStyle(color: c.texto3)),
          if (estado != null) TextSpan(text: ' · ${estado.toLowerCase()}', style: TextStyle(color: c.texto2)),
        ])),
      ]),
      final_: IconButton(
        tooltip: 'Opciones de ${d.titulo}',
        icon: const Icon(Symbols.more_vert_sharp),
        onPressed: () => mostrarHoja<void>(context, titulo: d.titulo, cuerpo: _Opciones(d: d, editar: editar)),
      ),
    );
  }
}

/// Abre el link, o el archivo con un enlace temporal de 5 minutos (como openDocument).
Future<void> abrirDocumento(BuildContext context, WidgetRef ref, Documento d) async {
  final avisos = ScaffoldMessenger.of(context);
  try {
    final url = await ref.read(documentosRepoProvider).enlace(d);
    if (!await Abrir.enlace(url)) avisos.showSnackBar(const SnackBar(content: Text('No se pudo abrir este documento.')));
  } catch (e) {
    avisos.showSnackBar(SnackBar(content: Text(textoDeError(e))));
  }
}

class _Opciones extends ConsumerStatefulWidget {
  const _Opciones({required this.d, required this.editar});
  final Documento d;
  final bool editar;

  @override
  ConsumerState<_Opciones> createState() => _OpcionesState();
}

class _OpcionesState extends ConsumerState<_Opciones> {
  late Documento d = widget.d;
  bool _guardando = false;
  String? _msg;

  Future<void> _guardar(Future<void> Function() accion, Documento nuevo, String ok) async {
    setState(() {
      _guardando = true;
      _msg = null;
    });
    try {
      await accion();
      ref.invalidate(documentosProvider);
      setState(() {
        d = nuevo;
        _msg = '✓ $ok';
      });
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _eliminar() async {
    final c = RkColors.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        title: Text('¿Eliminar «${d.titulo}»?'),
        content: Text(d.esArchivo ? 'El archivo se borra para siempre.' : 'Se borra el registro; el link original no se toca.', style: RkType.body.copyWith(color: c.texto2)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ELIMINAR')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    final nav = Navigator.of(context);
    final avisos = ScaffoldMessenger.of(context);
    setState(() => _guardando = true);
    try {
      await ref.read(documentosRepoProvider).eliminar(d);
      ref.invalidate(documentosProvider);
      nav.pop();
      avisos.showSnackBar(const SnackBar(content: Text('Documento eliminado')));
    } catch (e) {
      setState(() {
        _guardando = false;
        _msg = textoDeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final repo = ref.read(documentosRepoProvider);
    final editar = widget.editar && !_guardando;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text([carpetas[d.carpeta] ?? d.carpeta, if (d.nombreArchivo != null) d.nombreArchivo!, fechaLarga(d.creado), horaCorta(d.creado)].join(' · '),
          style: RkType.small.copyWith(color: c.texto2)),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => abrirDocumento(context, ref, d),
        icon: Icon(d.esArchivo ? Symbols.open_in_new_sharp : Symbols.link_sharp, size: 20),
        label: const Text('ABRIR'),
      ),
      if (d.esArchivo)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Privado: se abre con un enlace de 5 minutos.', style: RkType.small.copyWith(color: c.texto3)),
        ),
      const SizedBox(height: 20),
      Text(mayus('Estado'), style: RkType.mono11.copyWith(color: c.texto3)),
      const SizedBox(height: 6),
      RkCampoElegible(
        texto: estadosDocumento[d.estado] ?? '—',
        vacio: d.estado == null,
        onTap: !editar
            ? null
            : () async {
                final x = await elegirEnHoja<String>(context, titulo: 'Estado', opciones: [('', '—'), for (final e in estadosDocumento.entries) (e.key, e.value)], actual: d.estado ?? '');
                if (x == null) return;
                final nuevo = x.isEmpty ? null : x;
                await _guardar(() => repo.cambiarEstado(d.id, nuevo), d.copiar(estado: nuevo, quitarEstado: nuevo == null), 'Estado guardado');
              },
      ),
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: d.visible,
        onChanged: !editar ? null : (x) => _guardar(() => repo.cambiarVisible(d.id, x), d.copiar(visible: x), 'Visibilidad guardada'),
        title: Text('Lo ve el cliente en su portal', style: RkType.body.copyWith(color: c.texto)),
        subtitle: Text(d.visible ? 'Sí' : 'Solo el equipo', style: RkType.small.copyWith(color: c.texto2)),
      ),
      if (_msg != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_msg!, style: RkType.mono11.copyWith(color: c.texto2))),
      if (widget.editar) ...[
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: editar ? _eliminar : null,
          icon: const Icon(Symbols.delete_sharp, size: 20),
          label: const Text('ELIMINAR DOCUMENTO'),
        ),
      ] else if (!puede(ref.watch(perfilProvider).value, 'documentos', editar: true))
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Solo puedes ver los documentos.', style: RkType.small.copyWith(color: c.texto3)))
      else
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Sin conexión: los cambios se activan al volver.', style: RkType.small.copyWith(color: c.texto3))),
    ]);
  }
}
