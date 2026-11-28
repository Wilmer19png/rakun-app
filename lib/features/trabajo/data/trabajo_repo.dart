import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../domain/trabajo.dart';

/// 08 · Nuestro trabajo: las mismas consultas de admin-trabajo.js (tabla works, carpeta pública «trabajo»).
class TrabajoRepo {
  TrabajoRepo(this._sb);
  final SupabaseClient _sb;

  Future<List<Map<String, dynamic>>> listar() async =>
      List<Map<String, dynamic>>.from(await _sb.from('works').select().order('sort', ascending: true).order('created_at', ascending: false));

  Future<Map<String, dynamic>> uno(String id) async => Map<String, dynamic>.from(await _sb.from('works').select().eq('id', id).single());

  Future<void> cambiar(String id, Map<String, Object?> patch) =>
      _sb.from('works').update({...patch, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  Future<void> ordenar(Map<String, int> cambios) => Future.wait([for (final e in cambios.entries) _sb.from('works').update({'sort': e.value}).eq('id', e.key)]);

  /// Cuántos videos publicados tienen ★ (sin contar este).
  Future<int> destacadosMenos(String? id) async {
    final r = await _sb
        .from('works')
        .select('id')
        .eq('featured', true)
        .eq('kind', 'video')
        .eq('status', 'publicado')
        .neq('id', id ?? '00000000-0000-0000-0000-000000000000')
        .count(CountOption.exact);
    return r.count;
  }

  /// Guardar: si es nuevo, dirección libre y va de primero (sort = el menor − 1), como la web.
  Future<void> guardar(Map<String, Object?> fila, {String? id}) async {
    final ahora = DateTime.now().toUtc().toIso8601String();
    if (id != null) {
      await _sb.from('works').update({...fila, 'updated_at': ahora}).eq('id', id);
      return;
    }
    final base = slugify('${fila['title']}');
    final tomados = await _sb.from('works').select('slug').like('slug', '$base%');
    final slug = slugLibre(base, [for (final x in tomados) '${x['slug']}']);
    final primero = await _sb.from('works').select('sort').order('sort', ascending: true).limit(1);
    final sort = (primero.isEmpty ? 1 : ((primero.first['sort'] as num?)?.toInt() ?? 1)) - 1;
    await _sb.from('works').insert({
      ...fila,
      'slug': slug,
      'sort': sort,
      'pieces': const [],
      'bts': const [],
      'pages': const [],
      'reels': const [],
      'palette': const [],
      'updated_at': ahora,
    });
  }

  /// Primero los archivos, luego la fila (igual que la web).
  Future<void> eliminar(Map<String, dynamic> w) async {
    final rutas = archivosDe(w);
    if (rutas.isNotEmpty) await _sb.storage.from(bucketTrabajo).remove(rutas);
    await _sb.from('works').delete().eq('id', w['id'] as String);
  }

  Future<void> borrarArchivo(String? url) async {
    final r = rutaDe(url);
    if (r != null) await _sb.storage.from(bucketTrabajo).remove([r]);
  }

  /// shrink de la web: imagen → WebP de máx. 2000 px de ancho (si queda más liviana), y sube a la carpeta pública.
  Future<String> subirImagen(String carpeta, Uint8List bytes, String nombre) async {
    var datos = bytes;
    var nom = nombre;
    var tipo = _tipo(nombre);
    if (RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(nombre)) {
      final w = await FlutterImageCompress.compressWithList(bytes, minWidth: 2000, minHeight: 1, quality: 85, format: CompressFormat.webp, keepExif: false);
      if (w.isNotEmpty && w.length < bytes.length) {
        datos = w;
        nom = nombre.replaceAll(RegExp(r'\.\w+$'), '.webp');
        tipo = 'image/webp';
      }
    }
    final ruta = rutaSubida(carpeta, nom, ms: DateTime.now().millisecondsSinceEpoch);
    await _sb.storage.from(bucketTrabajo).uploadBinary(ruta, datos, fileOptions: FileOptions(contentType: tipo, upsert: false, cacheControl: '31536000'));
    return _sb.storage.from(bucketTrabajo).getPublicUrl(ruta);
  }

  String _tipo(String n) {
    final e = n.split('.').last.toLowerCase();
    return switch (e) { 'png' => 'image/png', 'webp' => 'image/webp', 'gif' => 'image/gif', _ => 'image/jpeg' };
  }
}

final trabajoRepoProvider = Provider<TrabajoRepo>((ref) => TrabajoRepo(ref.watch(supabaseProvider)));

final trabajosProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['works'] ?? 0));
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !puede(perfil, 'trabajo')) throw const SinPermiso();
  return ref.watch(trabajoRepoProvider).listar();
});
