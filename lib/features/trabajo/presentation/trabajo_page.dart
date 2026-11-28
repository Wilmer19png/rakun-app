import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/config/env.dart';
import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/trabajo_repo.dart';
import '../domain/trabajo.dart';
import 'editor_trabajo_page.dart';

/// 08 · Nuestro trabajo (viewWork): filtro por tipo, publicar/borrador, ★ en el Inicio (máx. 4),
/// videoteca, orden ↑↓, editar y ver en la página.
class TrabajoPage extends ConsumerStatefulWidget {
  const TrabajoPage({super.key});

  @override
  ConsumerState<TrabajoPage> createState() => _TrabajoPageState();
}

class _TrabajoPageState extends ConsumerState<TrabajoPage> {
  String _tipo = '';
  String? _msg;
  bool _ocupado = false;

  Future<void> _cambiar(String id, Map<String, Object?> patch) async {
    setState(() => (_ocupado = true, _msg = 'Guardando…'));
    try {
      await ref.read(trabajoRepoProvider).cambiar(id, patch);
      ref.invalidate(trabajosProvider);
      setState(() => _msg = '✓ Guardado');
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _mover(List<Map<String, dynamic>> todos, Map w, int paso) async {
    final cambios = reordenar(todos, todos.indexOf(w as Map<String, dynamic>), paso);
    if (cambios.isEmpty) return;
    setState(() => (_ocupado = true, _msg = 'Guardando…'));
    try {
      await ref.read(trabajoRepoProvider).ordenar(cambios);
      ref.invalidate(trabajosProvider);
      setState(() => _msg = null);
    } catch (e) {
      setState(() => _msg = textoDeError(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _editar(String? id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditorTrabajoPage(id: id)));
    ref.invalidate(trabajosProvider);
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final yo = ref.watch(perfilProvider).value;
    final editar = puede(yo, 'trabajo', editar: true) && !ref.watch(sinConexionProvider) && !_ocupado;
    final async = ref.watch(trabajosProvider);
    final todos = async.value;

    Widget cuerpo;
    if (todos == null) {
      cuerpo = async.hasError
          ? (async.error is SinPermiso ? const RkSinPermiso() : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(trabajosProvider)))
          : const RkEsqueleto(filas: 5);
    } else {
      final lista = todos.where((w) => _tipo.isEmpty || w['kind'] == _tipo).toList();
      final estrellas = destacados(todos);
      cuerpo = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 60,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6),
            children: [
              for (final (k, n) in [('', 'Todos'), for (final t in tiposTrabajo) (t.$1, t.$2)])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('$n  ${todos.where((w) => k.isEmpty || w['kind'] == k).length}'),
                    selected: _tipo == k,
                    onSelected: (_) => setState(() => _tipo = k),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 4, RkSpace.g, 8),
          child: Text('★ En el Inicio: $estrellas de $maxDestacados', style: RkType.mono12.copyWith(color: c.texto2)),
        ),
        if (_msg != null) Padding(padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2))),
        if (lista.isEmpty) const RkVacio(antes: 'Todavía no hay', rosa: 'proyectos.', texto: 'Agrega el primero con el botón +.'),
        for (final w in lista)
          _Fila(
            w: w,
            editar: editar,
            onEditar: () => _editar(w['id'] as String),
            onPublicar: () => _cambiar(w['id'] as String, {'status': w['status'] == 'publicado' ? 'borrador' : 'publicado'}),
            onEstrella: () {
              if (w['featured'] != true && estrellas >= maxDestacados) {
                setState(() => _msg = 'Ya hay 4 en el Inicio: quita la ★ de otro primero.');
                return;
              }
              _cambiar(w['id'] as String, {'featured': w['featured'] != true});
            },
            onVideoteca: () => _cambiar(w['id'] as String, {'in_videoteca': w['in_videoteca'] != true}),
            onSubir: () => _mover(todos, w, -1),
            onBajar: () => _mover(todos, w, 1),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
          child: Text(
            'Lo publicado aparece en «Todos los proyectos». La ★ lo pone también en las franjas del Inicio (máximo 4 videos). «Videoteca» agrega el botón «Ver el proyecto completo» en Producción. Videos, galerías y el PDF del manual se suben desde el gestor web.',
            style: RkType.small.copyWith(color: c.texto3),
          ),
        ),
      ]);
    }

    return Scaffold(
      floatingActionButton: editar ? RkFab(onPressed: () => _editar(null), etiqueta: 'Agregar proyecto') : null,
      body: RefreshIndicator(
        color: RkColors.rosa,
        onRefresh: () async => ref.invalidate(trabajosProvider),
        child: CustomScrollView(slivers: [
          RkBarraGrande(titulo: 'Nuestro trabajo', indice: '08', atras: Navigator.canPop(context)),
          if (async.isLoading && todos != null) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2, color: RkColors.rosa)),
          SliverToBoxAdapter(child: cuerpo),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ]),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.w,
    required this.editar,
    required this.onEditar,
    required this.onPublicar,
    required this.onEstrella,
    required this.onVideoteca,
    required this.onSubir,
    required this.onBajar,
  });
  final Map<String, dynamic> w;
  final bool editar;
  final VoidCallback onEditar, onPublicar, onEstrella, onVideoteca, onSubir, onBajar;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final img = miniatura(w, web: Env.webUrl);
    final pub = w['status'] == 'publicado';
    final video = w['kind'] == 'video';
    final vertical = w['kind'] == 'reel';
    return Container(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, 8, 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: editar ? onEditar : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: vertical ? 48 : 96,
              height: vertical ? 84 : 54,
              color: c.linea,
              child: img == null ? null : Image.network(img, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${w['title'] ?? ''}', style: RkType.bodyMedio.copyWith(color: c.texto)),
                if (subtituloTrabajo(w).isNotEmpty) Text(subtituloTrabajo(w), style: RkType.small.copyWith(color: c.texto2)),
                const SizedBox(height: 4),
                Text(nombreTipoTrabajo(w['kind']).toUpperCase(), style: RkType.mono11.copyWith(color: c.texto3)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
          ChoiceChip(label: Text(pub ? '● Publicado' : '○ Borrador'), selected: pub, onSelected: editar ? (_) => onPublicar() : null),
          if (video)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: w['featured'] == true ? 'Quitar del Inicio' : 'Poner en el Inicio',
              onPressed: editar ? onEstrella : null,
              icon: Icon(Symbols.star_sharp, fill: w['featured'] == true ? 1 : 0, color: w['featured'] == true ? RkColors.amarillo : c.texto2),
            ),
          if (video) ChoiceChip(label: const Text('Videoteca'), selected: w['in_videoteca'] == true, onSelected: editar ? (_) => onVideoteca() : null),
          IconButton(visualDensity: VisualDensity.compact, tooltip: 'Subir', onPressed: editar ? onSubir : null, icon: const Icon(Symbols.arrow_upward_sharp)),
          IconButton(visualDensity: VisualDensity.compact, tooltip: 'Bajar', onPressed: editar ? onBajar : null, icon: const Icon(Symbols.arrow_downward_sharp)),
          if (pub)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Ver en la página',
              onPressed: () => Abrir.enlace(vertical ? '${Env.webUrl}/trabajo.html#reel' : '${Env.webUrl}/proyecto.html?p=${Uri.encodeComponent('${w['slug']}')}'),
              icon: const Icon(Symbols.open_in_new_sharp),
            ),
        ]),
      ]),
    );
  }
}
