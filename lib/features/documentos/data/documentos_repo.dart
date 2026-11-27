import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../domain/documento.dart';

/// Lo que necesita la pantalla: documentos y los nombres de clientes y proyectos (como viewDocuments).
class DatosDocumentos {
  const DatosDocumentos({required this.docs, required this.clientes, required this.proyectos});
  final List<Documento> docs;
  final List<(String id, String nombre)> clientes; // por nombre
  final List<(String id, String nombre, String clienteId)> proyectos; // más recientes primero

  String? nombreCliente(String id) => clientes.where((c) => c.$1 == id).firstOrNull?.$2;
  String? nombreProyecto(String id) => proyectos.where((p) => p.$1 == id).firstOrNull?.$2;
}

/// Mismas consultas que admin-documentos.js y content.js. RLS (`can('documentos')`) decide lo demás.
class DocumentosRepo {
  DocumentosRepo(this._sb);
  final SupabaseClient _sb;

  Future<Map<String, Object?>> leer() async {
    final r = await Future.wait([
      _sb.from('documents').select().order('created_at', ascending: false).limit(500),
      _sb.from('clients').select('id, name').order('name', ascending: true),
      _sb.from('projects').select('id, name, client_id').order('created_at', ascending: false),
    ]);
    return {'docs': r[0], 'clients': r[1], 'projects': r[2]};
  }

  /// openDocument: un link se abre tal cual; un archivo, con un enlace temporal de 5 minutos.
  Future<String> enlace(Documento d) async {
    if (!d.esArchivo) return d.url ?? '';
    return _sb.storage.from('documentos').createSignedUrl(d.ruta!, 300);
  }

  Future<void> cambiarEstado(String id, String? estado) => _sb.from('documents').update({'status': estado}).eq('id', id);

  Future<void> cambiarVisible(String id, bool visible) => _sb.from('documents').update({'visible': visible}).eq('id', id);

  /// Como la web: primero el archivo (si falla, igual se borra la fila) y luego el registro.
  Future<void> eliminar(Documento d) async {
    if (d.esArchivo && d.ruta != null) {
      try {
        await _sb.storage.from('documentos').remove([d.ruta!]);
      } catch (_) {}
    }
    await _sb.from('documents').delete().eq('id', d.id);
  }

  /// Sube el archivo a `documentos/<cliente>/<8 letras>-<nombre seguro>` y guarda la fila.
  Future<void> crear({
    required String clienteId,
    String? proyectoId,
    required String carpeta,
    String? estado,
    required String titulo,
    required bool visible,
    required String yo,
    File? archivo,
    String? nombreArchivo,
    String? enlace,
  }) async {
    final fila = <String, Object?>{
      'client_id': clienteId,
      'project_id': proyectoId,
      'category': carpeta,
      'title': titulo.trim(),
      'kind': archivo == null ? 'link' : 'file',
      'status': estado,
      'visible': visible,
      'uploaded_by': yo,
    };
    if (archivo == null) {
      fila['url'] = enlace;
    } else {
      final nombre = nombreArchivo ?? archivo.path.split(Platform.pathSeparator).last;
      final ruta = rutaDocumento(clienteId, nombre);
      await _sb.storage.from('documentos').upload(ruta, archivo, fileOptions: const FileOptions(upsert: false));
      fila.addAll({'storage_path': ruta, 'file_name': nombre, 'file_size': await archivo.length()});
    }
    await _sb.from('documents').insert(fila);
  }
}

/// `${clientId}/${crypto.randomUUID().slice(0, 8)}-${safeFileName(file.name)}`
String rutaDocumento(String clienteId, String nombre, {Random? azar}) {
  final r = azar ?? Random.secure();
  final hex = List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join();
  return '$clienteId/$hex-${nombreSeguro(nombre)}';
}

final documentosRepoProvider = Provider<DocumentosRepo>((ref) => DocumentosRepo(ref.watch(supabaseProvider)));

/// Se vuelve a pedir cuando `documents`, `clients` o `projects` cambian en vivo.
final documentosProvider = FutureProvider<Datos<DatosDocumentos>>((ref) async {
  ref.watch(revisionesProvider.select((r) => (r['documents'] ?? 0) + (r['clients'] ?? 0) + (r['projects'] ?? 0)));
  final perfil = await ref.watch(perfilProvider.future);
  if (!puede(perfil, 'documentos')) throw const SinPermiso();
  return conCache<DatosDocumentos>(ref, 'documents', ref.watch(documentosRepoProvider).leer, leerDatosDocumentos);
});

DatosDocumentos leerDatosDocumentos(Object? crudo) {
  final m = Map<String, Object?>.from(crudo as Map? ?? const {});
  List<Map<String, dynamic>> filas(String k) => [for (final f in (m[k] as List? ?? const [])) Map<String, dynamic>.from(f as Map)];
  return DatosDocumentos(
    docs: [for (final f in filas('docs')) Documento.desdeFila(f)],
    clientes: [for (final f in filas('clients')) (f['id'] as String, (f['name'] as String?) ?? '')],
    proyectos: [for (final f in filas('projects')) (f['id'] as String, (f['name'] as String?) ?? '', (f['client_id'] as String?) ?? '')],
  );
}
