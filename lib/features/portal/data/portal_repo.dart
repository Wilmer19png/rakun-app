import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../agenda/domain/agenda.dart';
import '../../documentos/domain/documento.dart';
import '../../parrillas/domain/pieza.dart';
import '../domain/portal.dart';

/// Las mismas consultas y acciones de rakun-web/app/portal.js. No se filtra «a mano» por
/// cliente: la base de datos (RLS) solo le devuelve al cliente lo suyo.
class PortalRepo {
  PortalRepo(this._sb);
  final SupabaseClient _sb;

  List<Map<String, dynamic>> _filas(Object? x) => [for (final f in (x as List? ?? const [])) Map<String, dynamic>.from(f as Map)];

  /// Su ficha de cliente (para pedir reuniones y subir material). null = cuenta sin ligar.
  Future<Map<String, dynamic>?> miCliente(String yo) async {
    final f = await _sb.from('clients').select('id, name, company').eq('user_id', yo).maybeSingle();
    return f == null ? null : Map<String, dynamic>.from(f);
  }

  Future<List<Map<String, dynamic>>> proyectos() async => _filas(await _sb
      .from('projects')
      .select('id, name, world, plan, stage, status, end_date, owner_id')
      .neq('status', 'terminado')
      .order('created_at', ascending: false));

  /// Nombre, área y color de quienes trabajan en lo suyo (RPC team_members).
  Future<List<Map<String, dynamic>>> equipo() async => _filas(await _sb.rpc('team_members'));

  Future<List<Map<String, dynamic>>> porAprobar() async =>
      _filas(await _sb.from('posts').select().eq('status', 'por_aprobar').order('publish_at', ascending: true));

  Future<List<Map<String, dynamic>>> piezasDelMes(String proyectoId, DateTime mes) async => _filas(await _sb
      .from('posts')
      .select()
      .eq('project_id', proyectoId)
      .gte('publish_at', inicioDeMes(mes).toUtc().toIso8601String())
      .lt('publish_at', sumarMeses(inicioDeMes(mes), 1).toUtc().toIso8601String())
      .order('publish_at', ascending: true));

  Future<List<Map<String, dynamic>>> grabaciones() async => _filas(await _sb.from('shoots').select().order('starts_at', ascending: true));

  Future<List<Map<String, dynamic>>> reuniones() async =>
      _filas(await _sb.from('meetings').select().order('starts_at', ascending: true, nullsFirst: true));

  Future<List<Map<String, dynamic>>> documentos() async =>
      _filas(await _sb.from('documents').select().order('created_at', ascending: false));

  /// Aprobar o pedir cambio (RPC review_post: valida dueño y estado en la base de datos).
  Future<void> revisar(String piezaId, String decision, String nota) =>
      _sb.rpc('review_post', params: {'post_id': piezaId, 'decision': decision, 'note': nota});

  /// Confirmar o pedir otra fecha (RPC respond_shoot).
  Future<void> responder(String grabacionId, String respuesta, {String? nota}) =>
      _sb.rpc('respond_shoot', params: {'shoot_id': grabacionId, 'response': respuesta, 'note': nota});

  /// Pedir una reunión (como el formulario de portal.js).
  Future<void> pedirReunion({required String clienteId, required String yo, required String titulo, String? nota}) => _sb.from('meetings').insert({
        'client_id': clienteId,
        'title': titulo.trim(),
        'kind': 'dudas',
        'status': 'solicitada',
        'requested_by': yo,
        'client_note': (nota ?? '').trim().isEmpty ? null : nota!.trim(),
      });
}

final portalRepoProvider = Provider<PortalRepo>((ref) => PortalRepo(ref.watch(supabaseProvider)));

/// Ficha del cliente con sesión: (id, nombre, empresa) o null si la cuenta aún no está ligada.
final miClienteProvider = FutureProvider<({String id, String nombre, String? empresa})?>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['clients'] ?? 0));
  final yo = ref.watch(sesionProvider.select((s) => s.value?.user.id));
  if (yo == null) return null;
  final d = await conCache<Map<String, dynamic>?>(ref, 'portal-cliente', () => ref.read(portalRepoProvider).miCliente(yo),
      (crudo) => crudo is Map && crudo.isNotEmpty ? Map<String, dynamic>.from(crudo) : null);
  final f = d.valor;
  return f == null ? null : (id: f['id'] as String, nombre: (f['name'] as String?) ?? '', empresa: f['company'] as String?);
});

final portalProyectosProvider = FutureProvider<Datos<List<ProyectoCliente>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['projects'] ?? 0));
  return conCache<List<ProyectoCliente>>(ref, 'portal-proyectos', ref.read(portalRepoProvider).proyectos,
      (crudo) => [for (final f in (crudo as List? ?? const [])) ProyectoCliente.desdeFila(Map<String, dynamic>.from(f as Map))]);
});

final portalEquipoProvider = FutureProvider<Map<String, PersonaEquipo>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['profiles'] ?? 0));
  final d = await conCache<List<PersonaEquipo>>(ref, 'portal-equipo', ref.read(portalRepoProvider).equipo,
      (crudo) => [for (final f in (crudo as List? ?? const [])) PersonaEquipo.desdeFila(Map<String, dynamic>.from(f as Map))]);
  return {for (final p in d.valor) p.id: p};
});

final portalPorAprobarProvider = FutureProvider<List<Pieza>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['posts'] ?? 0));
  final d = await conCache<List<Pieza>>(ref, 'portal-por-aprobar', ref.read(portalRepoProvider).porAprobar,
      (crudo) => [for (final f in (crudo as List? ?? const [])) Pieza.desdeFila(Map<String, dynamic>.from(f as Map))]);
  return d.valor;
});

final portalGrabacionesProvider = FutureProvider<Datos<List<Grabacion>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['shoots'] ?? 0));
  return conCache<List<Grabacion>>(ref, 'portal-grabaciones', ref.read(portalRepoProvider).grabaciones,
      (crudo) => [for (final f in (crudo as List? ?? const [])) Grabacion.desdeFila(Map<String, dynamic>.from(f as Map))]);
});

final portalReunionesProvider = FutureProvider<Datos<List<Reunion>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['meetings'] ?? 0));
  return conCache<List<Reunion>>(ref, 'portal-reuniones', ref.read(portalRepoProvider).reuniones,
      (crudo) => [for (final f in (crudo as List? ?? const [])) Reunion.desdeFila(Map<String, dynamic>.from(f as Map))]);
});

final portalDocumentosProvider = FutureProvider<Datos<List<Documento>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['documents'] ?? 0));
  return conCache<List<Documento>>(ref, 'portal-documentos', ref.read(portalRepoProvider).documentos,
      (crudo) => [for (final f in (crudo as List? ?? const [])) Documento.desdeFila(Map<String, dynamic>.from(f as Map))]);
});

/// Piezas de un proyecto en un mes (la parrilla del portal).
final portalParrillaProvider = FutureProvider.family<Datos<List<Pieza>>, (String, DateTime)>((ref, k) async {
  ref.watch(revisionesProvider.select((r) => r['posts'] ?? 0));
  final (proyectoId, mes) = k;
  return conCache<List<Pieza>>(ref, 'portal-parrilla:$proyectoId:${mes.year}-${mes.month}', () => ref.read(portalRepoProvider).piezasDelMes(proyectoId, mes),
      (crudo) => [for (final f in (crudo as List? ?? const [])) Pieza.desdeFila(Map<String, dynamic>.from(f as Map))]);
});
