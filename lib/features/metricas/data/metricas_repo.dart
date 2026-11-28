import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../cotizaciones/domain/js.dart';
import '../domain/campanas.dart';
import '../domain/metas.dart';

/// Lo de la pestaña RAKÜN y Campañas (viewMetrics + loadAds de la web).
class DatosMetricas {
  const DatosMetricas({
    required this.resumen,
    required this.whatsapp,
    required this.anuncios,
    required this.leads,
    required this.leadsOcultos,
    required this.seguimiento,
    required this.seguimientoFalta,
    required this.metricas,
  });
  final Map<String, dynamic> resumen;
  final Map<String, dynamic>? whatsapp; // null: falta la fase 16
  final List<Map<String, dynamic>> anuncios, leads, seguimiento;
  final bool leadsOcultos, seguimientoFalta;
  final Map<String, Metrica> metricas; // con los rangos del admin

  bool get conPlata => resumen['money'] != false;
}

class MetricasRepo {
  MetricasRepo(this._sb);
  final SupabaseClient _sb;

  Future<DatosMetricas> leer(int dias) async {
    final resumen = Map<String, dynamic>.from(await _sb.rpc('metrics_summary', params: {'days': dias}) as Map);
    final since = DateTime.now().toUtc().subtract(Duration(days: dias)).toIso8601String();
    Future<Object?> seguro(Future<Object?> f) async {
      try {
        return await f;
      } catch (e) {
        return e;
      }
    }

    final r = await Future.wait([
      seguro(_sb.rpc('metrics_ads', params: {'days': dias})),
      seguro(
        _sb
            .from('leads')
            .select('id, name, plan, world, status, created_at, utm_source, utm_campaign, utm_content')
            .not('utm_source', 'is', null)
            .gte('created_at', since)
            .order('created_at', ascending: false)
            .limit(300),
      ),
      seguro(_sb.rpc('metrics_whatsapp', params: {'days': dias})),
      seguro(_sb.from('followups').select().isFilter('client_id', null).order('created_at', ascending: true)),
      seguro(_sb.from('app_settings').select('content').eq('id', 'metas').maybeSingle()),
    ]);
    final filas = r[0] is List ? mapas(r[0]) : mapas(resumen['ads']);
    final rows = unirFilas(filas);
    final ids = idsSinNombre(rows);
    var nombres = <Map<String, dynamic>>[];
    if (ids.isNotEmpty) {
      try {
        nombres = mapas(await _sb.from('meta_insights').select('ad_id, ad_name, campaign_name').inFilter('ad_id', ids).limit(ids.length * 60));
      } catch (_) {}
    }
    final leads = r[1] is List
        ? mapas(r[1]).where((x) => jsVerdad(x['utm_source']) && (jsVerdad(x['utm_campaign']) || jsVerdad(x['utm_content']))).toList()
        : <Map<String, dynamic>>[];
    final m = metricasBase();
    if (r[4] is Map) aplicarRangos(m, (r[4] as Map)['content']);
    return DatosMetricas(
      resumen: resumen,
      whatsapp: r[2] is Map ? Map<String, dynamic>.from(r[2] as Map) : null,
      anuncios: armarAnuncios(rows, nombres: nombres, leads: leads),
      leads: leads,
      leadsOcultos: r[1] is! List,
      seguimiento: r[3] is List ? mapas(r[3]) : [],
      seguimientoFalta: r[3] is! List,
      metricas: m,
    );
  }

  /// «Actualizar ahora»: la función meta-sync trae los datos de Meta con el token secreto (solo admin).
  Future<String> actualizarMeta({String? cuenta}) async {
    try {
      final res = await _sb.functions.invoke('meta-sync', body: {'days': 30, 'account_id': ?cuenta});
      final d = res.data is Map ? res.data as Map : const {};
      if (d['ok'] != true) return (d['error'] as String?) ?? 'Algo salió mal.';
      final cuentas = mapas(d['accounts']);
      if (cuentas.isEmpty) return 'No hay cuentas conectadas todavía.';
      final malas = cuentas.where((a) => jsVerdad(a['error'])).toList();
      if (malas.isNotEmpty) return 'Con errores: ${malas.map((a) => '${a['name']}: ${a['error']}').join(' · ')}';
      return '✓ Listo · ${cuentas.fold<num>(0, (s, a) => s + n0(a['rows']))} renglones traídos';
    } on FunctionException catch (e) {
      final d = e.details;
      return (d is Map ? d['error'] as String? : null) ?? 'No se pudo llamar la función meta-sync.';
    } catch (_) {
      return 'No se pudo llamar la función meta-sync.';
    }
  }

  /* ---------- seguimiento (followups) ---------- */
  Future<Map<String, dynamic>> guardarTarea(Map<String, Object?> fila, {String? id}) async => Map<String, dynamic>.from(
    id == null ? await _sb.from('followups').insert(fila).select().single() : await _sb.from('followups').update(fila).eq('id', id).select().single(),
  );
  Future<void> cambiarTarea(String id, Map<String, Object?> campos) => _sb.from('followups').update(campos).eq('id', id);
  Future<void> borrarTarea(String id) => _sb.from('followups').delete().eq('id', id);
  Future<void> crearTareas(List<Map<String, Object?>> filas) => _sb.from('followups').insert(filas);

  /// Los rangos del glosario (solo admin): app_settings 'metas'.
  Future<void> guardarRangos(Map<String, Map<String, double>> rangos, String yo) =>
      _sb.from('app_settings').upsert({'id': 'metas', 'content': rangos, 'updated_at': DateTime.now().toUtc().toIso8601String(), 'updated_by': yo});

  /* ---------- clientes: sus cuentas de Meta ---------- */
  /// Las cuentas conectadas (sin tokens: la app nunca lee meta_tokens).
  Future<List<Map<String, dynamic>>> cuentasClientes() async => mapas(
    await _sb
        .from('meta_accounts')
        .select('id, name, client_id, ad_account_id, pixel_id, page_name, show_in_portal, last_sync, last_error')
        .not('client_id', 'is', null)
        .order('name', ascending: true),
  );

  Future<Map<String, dynamic>> resumenCliente(String cuenta, int dias) async =>
      Map<String, dynamic>.from(await _sb.rpc('meta_client_summary', params: {'account': cuenta, 'days': dias}) as Map);
}

final metricasRepoProvider = Provider<MetricasRepo>((ref) => MetricasRepo(ref.watch(supabaseProvider)));

/// El periodo elegido (7, 30 o 365 días), compartido entre las pestañas como en la web.
final diasMetricasProvider = NotifierProvider<_Dias, int>(_Dias.new);

class _Dias extends Notifier<int> {
  @override
  int build() => 30;
  void poner(int d) => state = d;
}

final metricasProvider = FutureProvider<DatosMetricas>((ref) async {
  ref.watch(revisionesProvider.select((r) => (r['leads'] ?? 0) + (r['followups'] ?? 0) + (r['quotes'] ?? 0)));
  final perfil = await ref.watch(perfilProvider.future);
  if (!puede(perfil, 'metricas')) throw const SinPermiso();
  return ref.watch(metricasRepoProvider).leer(ref.watch(diasMetricasProvider));
});

final cuentasClientesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) => ref.watch(metricasRepoProvider).cuentasClientes());

final resumenClienteProvider = FutureProvider.family<Map<String, dynamic>, String>(
  (ref, cuenta) => ref.watch(metricasRepoProvider).resumenCliente(cuenta, ref.watch(diasMetricasProvider)),
);

/// Orden y campañas fijadas: se guardan en el celular (en la web, en el navegador).
class PrefsCampanas {
  PrefsCampanas(this._p);
  final SharedPreferences _p;
  String get orden => _p.getString('rakun:cp:sort') ?? 'recientes';
  Future<void> ponerOrden(String v) => _p.setString('rakun:cp:sort', v);
  List<String> fijadas(String scope) => _p.getStringList('rakun:cp:pins:$scope') ?? const [];
  Future<void> ponerFijadas(String scope, List<String> v) => _p.setStringList('rakun:cp:pins:$scope', v);
}

final prefsCampanasProvider = FutureProvider<PrefsCampanas>((ref) async => PrefsCampanas(await SharedPreferences.getInstance()));
