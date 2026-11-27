import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/documentos_repo.dart';
import '../domain/documento.dart';

/// «Subir documento» (uploadForm de admin-documentos.js): escanear, galería o archivos
/// (privado, máx. 25 MB) o guardar un enlace. Cliente y carpeta obligatorios.
Future<void> mostrarSubirDocumento(BuildContext context, DatosDocumentos datos, {String? cliente, String? carpeta}) {
  if (datos.clientes.isEmpty) {
    return mostrarHoja<void>(
      context,
      titulo: 'Primero un cliente',
      cuerpo: Text('Los documentos van en la carpeta de un cliente. Créalo en Clientes.', style: RkType.body.copyWith(color: RkColors.of(context).texto2)),
    );
  }
  return mostrarHoja<void>(context, titulo: 'Subir documento', cuerpo: _Subir(datos: datos, cliente: cliente, carpeta: carpeta));
}

class _Subir extends ConsumerStatefulWidget {
  const _Subir({required this.datos, this.cliente, this.carpeta});
  final DatosDocumentos datos;
  final String? cliente, carpeta;

  @override
  ConsumerState<_Subir> createState() => _SubirState();
}

class _SubirState extends ConsumerState<_Subir> {
  late String _cliente = widget.cliente ?? widget.datos.clientes.first.$1;
  String? _proyecto, _estado;
  late String _carpeta = widget.carpeta ?? carpetas.keys.first;
  final _titulo = TextEditingController();
  final _url = TextEditingController();
  bool _enlace = false, _visible = true, _enviando = false;
  File? _archivo;
  String? _nombre, _error;
  int _peso = 0;

  @override
  void dispose() {
    _titulo.dispose();
    _url.dispose();
    super.dispose();
  }

  void _tomar(String ruta, String nombre) async {
    final f = File(ruta);
    final peso = await f.length();
    if (!mounted) return;
    setState(() {
      _archivo = f;
      _nombre = nombre;
      _peso = peso;
      _enlace = false;
      _error = peso > maxDocumento ? 'El archivo pesa más de 25 MB. Súbelo a Drive y guárdalo como link.' : null;
      if (_titulo.text.trim().isEmpty) _titulo.text = nombre.replaceFirst(RegExp(r'\.[^.]+$'), '');
    });
  }

  Future<void> _elegir(String desde) async {
    setState(() => _error = null);
    try {
      switch (desde) {
        case 'escanear':
          // escáner de Google (Play services): bordes, recorte y varias páginas → un PDF
          final scanner = DocumentScanner(options: DocumentScannerOptions(documentFormats: {DocumentFormat.pdf}, pageLimit: 20, mode: ScannerMode.full, isGalleryImport: true));
          try {
            final r = await scanner.scanDocument();
            final ruta = r.pdf?.uri;
            if (ruta == null) return;
            final n = reloj();
            String dos(int x) => x.toString().padLeft(2, '0');
            _tomar(ruta, 'escaneo-${n.year}${dos(n.month)}${dos(n.day)}-${dos(n.hour)}${dos(n.minute)}.pdf');
          } finally {
            scanner.close();
          }
        case 'galeria':
          final f = await ImagePicker().pickMedia();
          if (f != null) _tomar(f.path, f.name);
        default:
          final r = (await FilePicker.pickFiles()).firstOrNull;
          if (r?.path != null) _tomar(r!.path!, r.name);
      }
    } on PlatformException catch (e) {
      if ((e.message ?? '').contains('cancelled')) return; // cerró el escáner: no es un error
      setState(() => _error = 'No se pudo abrir el escáner. Usa Galería o Archivos.');
    } catch (e) {
      setState(() => _error = textoDeError(e));
    }
  }

  Future<void> _guardar() async {
    final yo = ref.read(perfilProvider).value?.id;
    if (yo == null) return;
    final enlace = enlaceSeguro(_url.text);
    final err = errorSubida(titulo: _titulo.text, esArchivo: !_enlace, enlace: enlace, peso: _archivo == null ? null : _peso);
    if (err != null) return setState(() => _error = err);
    setState(() {
      _enviando = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    final avisos = ScaffoldMessenger.of(context);
    try {
      await ref.read(documentosRepoProvider).crear(
            clienteId: _cliente,
            proyectoId: _proyecto,
            carpeta: _carpeta,
            estado: _estado,
            titulo: _titulo.text,
            visible: _visible,
            yo: yo,
            archivo: _enlace ? null : _archivo,
            nombreArchivo: _nombre,
            enlace: enlace,
          );
      ref.invalidate(documentosProvider);
      nav.pop();
      avisos.showSnackBar(const SnackBar(content: Text('Documento guardado')));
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
    final v = widget.datos;
    final proyectos = v.proyectos.where((p) => p.$3 == _cliente).toList();
    Widget rotulo(String s) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(mayus(s), style: RkType.mono11.copyWith(color: c.texto3)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!_enlace && _archivo == null) ...[
        Row(children: [
          for (final (clave, texto, icono) in [
            ('escanear', 'Escanear', Symbols.document_scanner_sharp),
            ('galeria', 'Galería', Symbols.photo_library_sharp),
            ('archivos', 'Archivos', Symbols.folder_sharp),
          ]) ...[
            if (clave != 'escanear') const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 72), padding: EdgeInsets.zero),
                onPressed: _enviando ? null : () => _elegir(clave),
                child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icono), const SizedBox(height: 4), Text(texto.toUpperCase(), style: RkType.mono11)]),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _enviando ? null : () => setState(() => _enlace = true),
          icon: const Icon(Symbols.link_sharp, size: 20),
          label: const Text('GUARDAR UN ENLACE'),
        ),
        const SizedBox(height: 16),
      ] else if (_archivo != null && !_enlace) ...[
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Row(children: [
            Icon(Symbols.description_sharp, color: c.texto2),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_nombre ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.bodyMedio.copyWith(color: c.texto)),
                Text('${pesoDocumento(_peso)} · ${_peso > maxDocumento ? 'muy pesado' : 'listo para subir'}', style: RkType.small.copyWith(color: c.texto2)),
              ]),
            ),
            IconButton(
              tooltip: 'Quitar archivo',
              onPressed: _enviando ? null : () => setState(() {
                _archivo = null;
                _error = null;
              }),
              icon: const Icon(Symbols.close_sharp),
            ),
          ]),
        ),
        const SizedBox(height: 16),
      ] else ...[
        rotulo('Link'),
        TextField(
          controller: _url,
          autofocus: true,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: 'https://drive.google.com/…',
            suffixIcon: IconButton(tooltip: 'Mejor subir un archivo', onPressed: () => setState(() => _enlace = false), icon: const Icon(Symbols.close_sharp)),
          ),
        ),
        const SizedBox(height: 4),
        Text('Drive, Docs, Figma, Vimeo… no ocupa espacio.', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 16),
      ],
      rotulo('Cliente *'),
      RkCampoElegible(
        texto: v.nombreCliente(_cliente) ?? '',
        onTap: _enviando
            ? null
            : () async {
                final x = await elegirEnHoja<String>(context, titulo: 'Cliente', opciones: [for (final cl in v.clientes) (cl.$1, cl.$2)], actual: _cliente);
                if (x != null && x != _cliente) setState(() => (_cliente = x, _proyecto = null));
              },
      ),
      const SizedBox(height: 12),
      rotulo('Proyecto'),
      RkCampoElegible(
        texto: _proyecto == null ? 'Sin proyecto' : v.nombreProyecto(_proyecto!) ?? 'Sin proyecto',
        vacio: _proyecto == null,
        onTap: _enviando || proyectos.isEmpty
            ? null
            : () async {
                final x = await elegirEnHoja<String>(context, titulo: 'Proyecto', opciones: [('', 'Sin proyecto'), for (final p in proyectos) (p.$1, p.$2)], actual: _proyecto ?? '');
                if (x != null) setState(() => _proyecto = x.isEmpty ? null : x);
              },
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            rotulo('Carpeta *'),
            RkCampoElegible(
              texto: carpetas[_carpeta]!,
              onTap: _enviando
                  ? null
                  : () async {
                      final x = await elegirEnHoja<String>(context, titulo: 'Carpeta', opciones: [for (final e in carpetas.entries) (e.key, e.value)], actual: _carpeta);
                      if (x != null) setState(() => _carpeta = x);
                    },
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            rotulo('Estado'),
            RkCampoElegible(
              texto: estadosDocumento[_estado] ?? '—',
              vacio: _estado == null,
              onTap: _enviando
                  ? null
                  : () async {
                      final x = await elegirEnHoja<String>(context, titulo: 'Estado', opciones: [('', '—'), for (final e in estadosDocumento.entries) (e.key, e.value)], actual: _estado ?? '');
                      if (x != null) setState(() => _estado = x.isEmpty ? null : x);
                    },
            ),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      rotulo('Nombre del documento *'),
      TextField(
        controller: _titulo,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Contrato de producción · comercial', counterText: ''),
      ),
      const SizedBox(height: 4),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _visible,
        onChanged: _enviando ? null : (x) => setState(() => _visible = x ?? true),
        title: Text('Lo ve el cliente en su portal', style: RkType.body.copyWith(color: c.texto)),
      ),
      Text('Máximo 25 MB · privado · se abre con un enlace de 5 minutos.', style: RkType.small.copyWith(color: c.texto2)),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Row(children: [Container(width: 6, height: 6, color: RkColors.rosa), const SizedBox(width: 8), Expanded(child: Text(_error!, style: RkType.small.copyWith(color: c.texto)))]),
      ],
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _enviando ? null : _guardar,
        child: Text(_enviando ? (_enlace ? 'GUARDANDO…' : 'SUBIENDO…') : 'GUARDAR DOCUMENTO'),
      ),
    ]);
  }
}
