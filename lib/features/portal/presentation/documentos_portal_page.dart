import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../documentos/data/documentos_repo.dart';
import '../../documentos/domain/documento.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'portal_widgets.dart';

/// Documentos del cliente (openDocs de portal.js): carpetas con ícono, archivos y «Enviar material».
class DocumentosPortalPage extends ConsumerStatefulWidget {
  const DocumentosPortalPage({super.key});
  @override
  ConsumerState<DocumentosPortalPage> createState() => _DocumentosPortalPageState();
}

class _DocumentosPortalPageState extends ConsumerState<DocumentosPortalPage> {
  String _carpeta = '';

  Future<void> _abrir(Documento d) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      final url = await ref.read(documentosRepoProvider).enlace(d); // archivo: enlace temporal de 5 min
      if (!await Abrir.enlace(url)) avisos.showSnackBar(const SnackBar(content: Text('No se pudo abrir.')));
    } catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(textoDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final d = ref.watch(portalDocumentosProvider);
    final docs = d.value?.valor ?? const <Documento>[];
    final lista = docs.where((x) => _carpeta.isEmpty || x.carpeta == _carpeta).toList();

    return Scaffold(
      floatingActionButton: RkFab(onPressed: () => enviarMaterial(context, ref), etiqueta: 'Enviar material'),
      body: RefreshIndicator(
        onRefresh: () async => ref.read(revisionesProvider.notifier).subir(['documents']),
        child: CustomScrollView(slivers: [
          const RkBarraGrande(titulo: 'Documentos'),
          SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!d.hasValue && d.hasError)
                RkError(mensaje: textoDeError(d.error), onReintentar: () => ref.invalidate(portalDocumentosProvider))
              else if (!d.hasValue)
                const RkEsqueleto()
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
                  child: LayoutBuilder(builder: (_, k) {
                    final ancho = (k.maxWidth - 8) / 2;
                    return Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final (clave, nombre, n) in carpetasCliente(docs))
                        SizedBox(width: ancho, child: _Carpeta(clave: clave, nombre: nombre, n: n, activa: _carpeta == clave, onTap: () => setState(() => _carpeta = clave))),
                    ]);
                  }),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(RkSpace.g, 28, RkSpace.g, 12),
                  child: Text(mayus(_carpeta.isEmpty ? 'Recientes' : (_carpeta == 'material' ? 'Tu material' : (carpetas[_carpeta] ?? ''))),
                      style: RkType.display(24, height: .95).copyWith(color: c.texto)),
                ),
                if (lista.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
                    child: Text(
                      _carpeta == 'material'
                          ? 'Aún no nos has enviado material. Toca + para mandarnos fotos, textos o logos.'
                          : 'Aquí van a aparecer tus contratos, recibos, estrategias y entregas.',
                      style: RkType.body.copyWith(color: c.texto2),
                    ),
                  )
                else ...[
                  Container(decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea)))),
                  for (final x in lista) _Archivo(x, onTap: () => _abrir(x)),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
                  child: Row(children: [
                    Icon(Symbols.lock_sharp, size: 16, color: c.texto3),
                    const SizedBox(width: 6),
                    Expanded(child: Text('Privado: solo tú y RAKÜN. Los archivos se abren con un enlace de 5 minutos.', style: RkType.mono12.copyWith(color: c.texto3))),
                  ]),
                ),
              ],
              const SizedBox(height: 96),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Carpeta extends StatelessWidget {
  const _Carpeta({required this.clave, required this.nombre, required this.n, required this.activa, required this.onTap});
  final String clave, nombre;
  final int n;
  final bool activa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final tinta = activa ? c.fondo : c.texto;
    return Semantics(
      selected: activa,
      button: true,
      label: '$nombre, $n',
      excludeSemantics: true,
      child: Material(
        color: activa ? c.texto : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(12),
            decoration: activa ? null : BoxDecoration(border: Border.all(color: c.linea2)),
            child: Row(children: [
              Icon(clave.isEmpty ? Symbols.apps_sharp : carpetaVisual(clave).$1, size: 30, color: activa ? c.fondo : c.texto2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.bodyMedio.copyWith(color: tinta)),
                  Text('$n', style: RkType.mono12.copyWith(color: activa ? c.fondo : c.texto3)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Archivo extends StatelessWidget {
  const _Archivo(this.d, {required this.onTap});
  final Documento d;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final (icono, color) = carpetaVisual(d.carpeta);
    final estado = d.estado;
    final listo = const {'firmado', 'pagado', 'aprobado', 'entregado', 'recibido'}.contains(estado);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, 8, 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            CuadroIcono(icono, color: color, lado: 48, tam: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.bodyMedio.copyWith(color: c.texto)),
                const SizedBox(height: 4),
                Wrap(spacing: 10, children: [
                  if (estado != null)
                    DatoIcono(listo ? Symbols.check_sharp : Symbols.hourglass_top_sharp, (estadosDocumento[estado] ?? estado).toLowerCase(),
                        color: listo ? c.ok : (c.esClaro ? c.texto : RkColors.rosa)),
                  Text([fechaCorta(d.creado), if (d.peso != null) pesoDocumento(d.peso)].join(' · '), style: RkType.mono12.copyWith(color: c.texto3)),
                ]),
              ]),
            ),
            Icon(d.esArchivo ? Symbols.download_sharp : Symbols.open_in_new_sharp, color: c.texto3),
          ]),
        ),
      ),
    );
  }
}

/// Hoja «Envíanos material»: foto, galería, archivo o enlace (uploadMaterial de portal.js:
/// carpeta material, estado recibido, visible, en `documentos/cliente/…`).
Future<void> enviarMaterial(BuildContext context, WidgetRef ref) => mostrarHoja<void>(context, titulo: 'Envíanos material', cuerpo: const _Enviar());

class _Enviar extends ConsumerStatefulWidget {
  const _Enviar();
  @override
  ConsumerState<_Enviar> createState() => _EnviarState();
}

class _EnviarState extends ConsumerState<_Enviar> {
  final _titulo = TextEditingController();
  final _url = TextEditingController();
  File? _archivo;
  String? _nombre;
  int? _peso;
  bool _enlace = false;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _titulo.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _tomar(String ruta, String nombre) async {
    final f = File(ruta);
    final peso = await f.length();
    if (!mounted) return;
    setState(() {
      _archivo = f;
      _nombre = nombre;
      _peso = peso;
      _enlace = false;
      _error = peso > maxDocumento ? 'Pesa más de 25 MB. Súbelo a Drive y mándanos el link.' : null;
      if (_titulo.text.trim().isEmpty) _titulo.text = nombre.replaceFirst(RegExp(r'\.[^.]+$'), '');
    });
  }

  Future<void> _elegir(String desde) async {
    setState(() => _error = null);
    try {
      switch (desde) {
        case 'camara':
          final f = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
          if (f != null) await _tomar(f.path, f.name);
        case 'galeria':
          final f = await ImagePicker().pickMedia();
          if (f != null) await _tomar(f.path, f.name);
        default:
          final r = (await FilePicker.pickFiles()).firstOrNull;
          if (r?.path != null) await _tomar(r!.path!, r.name);
      }
    } catch (e) {
      setState(() => _error = textoDeError(e));
    }
  }

  Future<void> _enviar() async {
    final nav = Navigator.of(context);
    final avisos = ScaffoldMessenger.of(context);
    final yo = ref.read(perfilProvider).value?.id;
    final cliente = await ref.read(miClienteProvider.future);
    if (!mounted) return;
    if (yo == null || cliente == null) return setState(() => _error = 'Tu cuenta aún no está ligada a un proyecto. Escríbenos.');
    final enlace = enlaceSeguro(_url.text);
    if (_titulo.text.trim().isEmpty) return setState(() => _error = 'Cuéntanos qué es (un nombre corto).');
    final err = errorSubida(titulo: _titulo.text, esArchivo: !_enlace, enlace: enlace, peso: _archivo == null ? null : _peso);
    if (err != null) return setState(() => _error = err);
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ref.read(documentosRepoProvider).crear(
            clienteId: cliente.id,
            carpeta: 'material',
            estado: 'recibido',
            titulo: _titulo.text,
            visible: true,
            yo: yo,
            archivo: _enlace ? null : _archivo,
            nombreArchivo: _nombre,
            enlace: enlace,
          );
      ref.invalidate(portalDocumentosProvider);
      nav.pop();
      avisos.showSnackBar(const SnackBar(content: Text('Material enviado · el equipo ya lo ve')));
    } catch (e) {
      setState(() {
        _enviando = false;
        _error = textoDeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Fotos, textos, logos o referencias que necesitemos de ti.', style: RkType.small.copyWith(color: c.texto2)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _Origen(icono: Symbols.photo_camera_sharp, color: RkColors.rosa, texto: 'Foto', onTap: () => _elegir('camara'))),
        const SizedBox(width: 8),
        Expanded(child: _Origen(icono: Symbols.photo_library_sharp, color: RkColors.amarillo, texto: 'Galería', onTap: () => _elegir('galeria'))),
        const SizedBox(width: 8),
        Expanded(child: _Origen(icono: Symbols.folder_sharp, color: RkColors.azul, texto: 'Archivo', onTap: () => _elegir('archivo'))),
      ]),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => setState(() {
          _enlace = !_enlace;
          _error = null;
        }),
        icon: const Icon(Symbols.link_sharp, size: 20),
        label: Text(_enlace ? 'MEJOR UN ARCHIVO' : 'PEGAR UN ENLACE'),
      ),
      const SizedBox(height: 12),
      if (_enlace)
        TextField(controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'ENLACE *', hintText: 'https://drive.google.com/…'))
      else if (_nombre != null)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Row(children: [
            Icon(Symbols.attach_file_sharp, color: c.texto2),
            const SizedBox(width: 8),
            Expanded(child: Text('$_nombre · ${pesoDocumento(_peso)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.small.copyWith(color: c.texto))),
          ]),
        ),
      const SizedBox(height: 12),
      TextField(controller: _titulo, maxLength: 200, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: '¿QUÉ ES? *', hintText: 'Fotos del consultorio', counterText: '')),
      const SizedBox(height: 8),
      Text('Hasta 25 MB. Videos pesados: mejor un enlace.', style: RkType.small.copyWith(color: c.texto3)),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: RkType.small.copyWith(color: c.texto))),
      const SizedBox(height: 16),
      FilledButton(onPressed: _enviando ? null : _enviar, child: Text(_enviando ? 'ENVIANDO…' : 'ENVIAR')),
    ]);
  }
}

class _Origen extends StatelessWidget {
  const _Origen({required this.icono, required this.color, required this.texto, required this.onTap});
  final IconData icono;
  final Color color;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      button: true,
      label: texto,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 80,
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CuadroIcono(icono, color: color, lado: 40, tam: 24),
            const SizedBox(height: 8),
            Text(texto.toUpperCase(), style: RkType.boton.copyWith(fontSize: 13, color: c.texto)),
          ]),
        ),
      ),
    );
  }
}
