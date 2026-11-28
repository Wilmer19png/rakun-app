import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../cotizaciones/domain/js.dart';
import '../data/trabajo_repo.dart';
import '../domain/trabajo.dart';

/// editWork simplificado: tipo, datos, textos, portada y dónde aparece. Lo demás (escenas en video,
/// reels, galerías, manual en PDF, paleta) se edita en el gestor web y aquí se conserva tal cual.
class EditorTrabajoPage extends ConsumerStatefulWidget {
  const EditorTrabajoPage({super.key, this.id});
  final String? id; // null = nuevo

  @override
  ConsumerState<EditorTrabajoPage> createState() => _EditorTrabajoPageState();
}

class _EditorTrabajoPageState extends ConsumerState<EditorTrabajoPage> {
  Map<String, dynamic>? _w;
  Object? _error;
  bool _ocupado = false;
  String? _msg;
  final _c = <String, TextEditingController>{};

  static const _textos = ['title', 'client', 'year', 'summary', 'description', 'exp_title', 'exp_text', 'quote', 'quote_by', 'site_url'];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final w = widget.id == null
          ? <String, dynamic>{'kind': 'video', 'category': 'videoclip', 'status': 'borrador', 'featured': false, 'in_videoteca': true}
          : await ref.read(trabajoRepoProvider).uno(widget.id!);
      for (final k in _textos) {
        _c[k] = TextEditingController(text: w[k] == null ? '' : '${w[k]}');
      }
      setState(() => _w = w);
    } catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Set<String> get _hicimos => {for (final s in '${_w!['did'] ?? ''}'.split('·').map((s) => s.trim())) if (s.isNotEmpty) s};

  String get _carpeta => slugify('${_w!['slug'] ?? _c['title']!.text}'.trim().isEmpty ? 'proyecto' : '${_w!['slug'] ?? _c['title']!.text}');

  Future<void> _portada() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null) return;
    setState(() => (_ocupado = true, _msg = 'Optimizando y subiendo la imagen…'));
    try {
      final url = await ref.read(trabajoRepoProvider).subirImagen(_carpeta, await x.readAsBytes(), x.name);
      final antes = _w!['cover_url'];
      setState(() {
        _w!['cover_url'] = url;
        _msg = '✓ Imagen lista. Recuerda guardar.';
      });
      if (widget.id != null && antes != null) _viejas.add('$antes');
    } catch (e) {
      setState(() => _msg = _errorSubida(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  final _viejas = <String>[]; // portadas reemplazadas: se borran al guardar

  String _errorSubida(Object e) {
    final m = '$e';
    if (RegExp('bucket not found', caseSensitive: false).hasMatch(m)) return 'No existe la carpeta «trabajo» en Supabase: corre supabase/fase6.sql.';
    if (RegExp('row-level security|unauthorized|403', caseSensitive: false).hasMatch(m)) return 'Supabase no te dejó subirlo: cierra sesión, vuelve a entrar e inténtalo otra vez.';
    if (RegExp('exceeded|too large|413|payload', caseSensitive: false).hasMatch(m)) return 'El archivo supera el límite de Supabase (50 MB).';
    if (RegExp('mime|not supported|415', caseSensitive: false).hasMatch(m)) return 'Supabase no acepta este tipo de archivo. Usa JPG o PNG.';
    return 'No se pudo subir: ${textoDeError(e)}';
  }

  Future<void> _guardar() async {
    final w = _w!;
    for (final k in _textos) {
      w[k] = _c[k]!.text;
    }
    final err = errorAlGuardar(w);
    if (err != null) return setState(() => _msg = err);
    final repo = ref.read(trabajoRepoProvider);
    setState(() => (_ocupado = true, _msg = 'Guardando…'));
    try {
      if (w['featured'] == true && w['kind'] == 'video' && w['status'] == 'publicado' && await repo.destacadosMenos(widget.id) >= maxDestacados) {
        return setState(() => (_ocupado = false, _msg = 'Ya hay 4 videos con ★ en el Inicio: quita la ★ de otro primero (o desmarca esta).'));
      }
      await repo.guardar(filaTrabajo(w), id: widget.id);
      for (final u in _viejas) {
        await repo.borrarArchivo(u).catchError((_) {});
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => (_ocupado = false, _msg = textoDeError(e)));
    }
  }

  Future<void> _eliminar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(),
        title: Text('¿Eliminar «${_w!['title']}»?'),
        content: const Text('Se borran el proyecto y todos sus archivos (videos, imágenes, manual). No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCELAR')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ELIMINAR')),
        ],
      ),
    );
    if (si != true) return;
    setState(() => (_ocupado = true, _msg = 'Eliminando…'));
    try {
      await ref.read(trabajoRepoProvider).eliminar(_w!);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => (_ocupado = false, _msg = textoDeError(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final w = _w;
    Widget rotulo(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Text(t.toUpperCase(), style: RkType.mono12.copyWith(color: c.texto2)));
    Widget campo(String k, String label, {int lineas = 1, int? max, TextInputType? teclado, String? ayuda}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _c[k],
            enabled: !_ocupado,
            minLines: lineas,
            maxLines: lineas == 1 ? 1 : lineas + 4,
            maxLength: max,
            keyboardType: teclado,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: label, hintText: ayuda),
          ),
        );

    Widget cuerpo;
    if (w == null) {
      cuerpo = _error != null ? RkError(mensaje: textoDeError(_error), onReintentar: _cargar) : const RkEsqueleto(filas: 6);
    } else {
      final k = w['kind'];
      final hicimos = _hicimos;
      cuerpo = Padding(
        padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          rotulo('1 · Tipo de proyecto'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (t, n, _) in tiposTrabajo)
              ChoiceChip(label: Text(n), selected: k == t, onSelected: _ocupado ? null : (_) => setState(() => w['kind'] = t)),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tiposTrabajo.firstWhere((t) => t.$1 == k).$3, style: RkType.small.copyWith(color: c.texto3)),
          ),
          rotulo('2 · Datos'),
          campo('title', 'Título *', max: 160),
          if (k == 'video') ...[
            RkCampoElegible(
              texto: 'Categoría · ${nombreCategoria(w['category']) ?? 'Videoclip'}',
              onTap: _ocupado
                  ? null
                  : () async {
                      final r = await elegirEnHoja<String>(context, titulo: 'Categoría', opciones: categoriasVideo, actual: '${w['category'] ?? 'videoclip'}');
                      if (r != null) setState(() => w['category'] = r);
                    },
            ),
            const SizedBox(height: 12),
          ],
          campo('client', k == 'identidad' ? 'Marca' : k == 'reel' ? 'Perfil (ej. Veterinaria)' : 'Cliente', max: 160),
          if (k != 'reel') campo('year', 'Año', teclado: TextInputType.number),
          if (k != 'reel') ...[
            Text('Qué hicimos', style: RkType.small.copyWith(color: c.texto2)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final d in queHicimos)
                FilterChip(
                  label: Text(d),
                  selected: hicimos.contains(d),
                  onSelected: _ocupado
                      ? null
                      : (si) => setState(() {
                            final s = {...hicimos};
                            si ? s.add(d) : s.remove(d);
                            w['did'] = [for (final x in queHicimos) if (s.contains(x)) x].join(' · ');
                          }),
                ),
            ]),
            const SizedBox(height: 12),
          ],
          campo('summary', 'Línea corta (franja, tarjetas y portada del proyecto)', max: 300, ayuda: 'La crudeza urbana contada sin filtros.'),
          if (k == 'web') campo('site_url', 'Enlace del sitio * (con https://)', teclado: TextInputType.url, ayuda: 'https://tutienda.com'),
          if (k != 'reel') ...[
            rotulo('3 · Textos'),
            campo('description', 'Descripción («El proyecto»)', lineas: 4),
            if (k == 'video') ...[
              campo('exp_title', 'La experiencia · título', max: 160),
              campo('exp_text', 'La experiencia · texto', lineas: 3),
              campo('quote', 'Frase destacada', max: 400),
              campo('quote_by', 'Quién la dijo', max: 160),
            ],
          ],
          rotulo(k == 'web' ? 'Captura del sitio *' : k == 'identidad' ? 'Imagen para la tarjeta (opcional)' : 'Portada'),
          if (jsVerdad(w['cover_url'])) ...[
            AspectRatio(aspectRatio: k == 'reel' ? 9 / 16 : 16 / 9, child: Image.network('${w['cover_url']}', fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())),
            const SizedBox(height: 8),
          ],
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _ocupado ? null : _portada,
                icon: const Icon(Symbols.image_sharp),
                label: Text(jsVerdad(w['cover_url']) ? 'CAMBIAR IMAGEN' : 'ELEGIR IMAGEN'),
              ),
            ),
            if (jsVerdad(w['cover_url'])) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Quitar la imagen',
                onPressed: _ocupado
                    ? null
                    : () => setState(() {
                          _viejas.add('${w['cover_url']}');
                          w['cover_url'] = null;
                        }),
                icon: const Icon(Symbols.close_sharp),
              ),
            ],
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Se optimiza sola (WebP de máx. 2000 px).${k == 'video' ? ' Si la dejas vacía se usa la miniatura de YouTube.' : ''}', style: RkType.small.copyWith(color: c.texto3)),
          ),
          rotulo('Dónde aparece'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Publicado (sale en «Todos los proyectos»)'),
            value: w['status'] == 'publicado',
            onChanged: _ocupado ? null : (v) => setState(() => w['status'] = v ? 'publicado' : 'borrador'),
          ),
          if (k == 'video') ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('★ En las franjas del Inicio (máx. 4)'),
              value: w['featured'] == true,
              onChanged: _ocupado ? null : (v) => setState(() => w['featured'] = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Botón en la videoteca de Producción'),
              value: w['in_videoteca'] == true,
              onChanged: _ocupado ? null : (v) => setState(() => w['in_videoteca'] = v),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            k == 'reel'
                ? 'Los reels (enlaces de YouTube Shorts) se agregan desde el gestor web.'
                : k == 'identidad'
                ? 'El manual en PDF, la paleta y las imágenes se suben desde el gestor web.'
                : 'Los videos (escenas y fragmentos) y las galerías se suben desde el gestor web.',
            style: RkType.small.copyWith(color: c.texto3),
          ),
          if (_msg != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg!, style: RkType.small.copyWith(color: c.texto))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _ocupado ? null : _guardar, child: Text(widget.id == null ? 'CREAR PROYECTO' : 'GUARDAR')),
          if (widget.id != null) ...[
            const SizedBox(height: 16),
            TextButton(onPressed: _ocupado ? null : _eliminar, child: Text('ELIMINAR PROYECTO', style: RkType.mono12.copyWith(color: c.rosaTexto))),
          ],
          const SizedBox(height: 48),
        ]),
      );
    }

    return Scaffold(
      body: CustomScrollView(slivers: [
        RkBarraGrande(titulo: widget.id == null ? 'Agregar proyecto' : '${w?['title'] ?? 'Proyecto'}', indice: '08', atras: true),
        SliverToBoxAdapter(child: cuerpo),
      ]),
    );
  }
}
