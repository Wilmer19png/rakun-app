import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../cotizaciones/domain/pagos.dart';
import '../domain/planes.dart';

class DatosPlanes {
  const DatosPlanes({required this.recibo, required this.sitio, required this.reglas, this.cobro, this.pagosGuardados, this.fechas = const {}});
  final Map<String, dynamic> recibo;
  final Map<String, dynamic> sitio;
  final Reglas reglas; // pagos unidos, piezas y redes publicados
  final Map<String, dynamic>? cobro; // solo admin
  final Map<String, dynamic>? pagosGuardados; // lo guardado tal cual (null = nunca, o la versión vieja)
  final Map<String, String> fechas; // updated_at por id
}

/// 09: las mismas lecturas que viewPlans (plan_catalog y, para el admin, app_settings).
class PlanesRepo {
  PlanesRepo(this._sb);
  final SupabaseClient _sb;

  Future<DatosPlanes> leer({required bool admin}) async {
    final r = await Future.wait([
      _sb.from('plan_catalog').select('id, content, updated_at').inFilter('id', ['marca', 'recibo', 'sitio']),
      if (admin) _sb.from('app_settings').select('id, content, updated_at').inFilter('id', ['pagos', 'piezas', 'cobro']),
    ]);
    final cat = {for (final f in r[0]) f['id'] as String: f};
    final set = admin ? {for (final f in r[1]) f['id'] as String: f} : <String, dynamic>{};
    final pagos = set['pagos']?['content'];
    return DatosPlanes(
      recibo: reciboDe(cat['recibo']?['content']),
      sitio: Map<String, dynamic>.from((cat['sitio']?['content'] as Map?) ?? const {'testimonios': true}),
      reglas: Reglas.desde(pagosGuardados: pagos, piezasGuardadas: set['piezas']?['content'], marca: cat['marca']?['content']),
      cobro: admin ? {...cobroBase, ...Map<String, dynamic>.from((set['cobro']?['content'] as Map?) ?? const {})} : null,
      pagosGuardados: pagos is Map && pagos['v'] == 2 ? Map<String, dynamic>.from(pagos) : null,
      fechas: {for (final e in {...cat, ...set}.entries) e.key: '${e.value['updated_at'] ?? ''}'},
    );
  }

  /// Guardar Tarifas y pagos (privado, app_settings 'pagos'): aplica a las ventas nuevas.
  Future<void> guardarPagos(Map<String, dynamic> pagos, String yo) =>
      _sb.from('app_settings').upsert({'id': 'pagos', 'content': pagos, 'updated_by': yo, 'updated_at': DateTime.now().toUtc().toIso8601String()});

  /// Publicar el Inicio (plan_catalog 'sitio'): se ve en la página de una vez.
  Future<void> publicarSitio(Map<String, dynamic> sitio, String yo) =>
      _sb.from('plan_catalog').upsert({'id': 'sitio', 'content': sitio, 'updated_by': yo, 'updated_at': DateTime.now().toUtc().toIso8601String()});
}

final planesRepoProvider = Provider<PlanesRepo>((ref) => PlanesRepo(ref.watch(supabaseProvider)));

final planesProvider = FutureProvider<DatosPlanes>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['plan_catalog'] ?? 0));
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !puede(perfil, 'planes')) throw const SinPermiso();
  return ref.watch(planesRepoProvider).leer(admin: perfil.esAdmin);
});
