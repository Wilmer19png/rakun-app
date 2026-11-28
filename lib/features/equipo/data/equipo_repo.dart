import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/fechas.dart';

/// 10 · Equipo: las mismas consultas que viewTeam (admin.js), teamLoad (admin-entregables.js) y
/// viewPayouts / openPerms (admin-equipo.js).
class EquipoRepo {
  EquipoRepo(this._sb);
  final SupabaseClient _sb;

  Future<void> cambiarArea(String id, String area) => _sb.from('profiles').update({'area': area.trim().isEmpty ? null : area.trim()}).eq('id', id);

  Future<void> guardarPermisos(String id, Map<String, String>? perms) => _sb.from('profiles').update({'perms': perms}).eq('id', id);

  Future<List<Map<String, dynamic>>> carga() async => List<Map<String, dynamic>>.from(await _sb
      .from('deliverables')
      .select('id, title, kind, due_at, status, assignee_id, project_id, projects(name, world)')
      .neq('status', 'aprobado')
      .order('due_at', ascending: true, nullsFirst: false));

  Future<void> reasignar(String entregable, String? persona) => _sb.from('deliverables').update({'assignee_id': persona}).eq('id', entregable);

  Future<({List<Map<String, dynamic>> tareas, List<Map<String, dynamic>> comisiones})> pagos() async {
    final r = await Future.wait([
      _sb
          .from('deliverables')
          .select('id, title, pay_amount, pay_note, paid_at, status, assignee_id, projects(name)')
          .not('pay_amount', 'is', null)
          .isFilter('paid_at', null)
          .order('due_at', ascending: true),
      _sb.from('commissions').select('*, projects(name)').eq('status', 'por_pagar').order('created_at', ascending: true),
    ]);
    return (tareas: List<Map<String, dynamic>>.from(r[0]), comisiones: List<Map<String, dynamic>>.from(r[1]));
  }

  /// La fecha de pago es la de Colombia (todayCO de la web).
  Future<void> tareaPagada(String id) => _sb.from('deliverables').update({'paid_at': hoyColombia()}).eq('id', id);
  Future<void> comisionPagada(String id) => _sb.from('commissions').update({'status': 'pagada', 'paid_at': hoyColombia()}).eq('id', id);
}

final equipoRepoProvider = Provider<EquipoRepo>((ref) => EquipoRepo(ref.watch(supabaseProvider)));

final cargaProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => r['deliverables'] ?? 0));
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !puede(perfil, 'equipo')) throw const SinPermiso();
  return ref.watch(equipoRepoProvider).carga();
});

final pagosEquipoProvider = FutureProvider<({List<Map<String, dynamic>> tareas, List<Map<String, dynamic>> comisiones})>((ref) async {
  ref.watch(revisionesProvider.select((r) => (r['deliverables'] ?? 0) + (r['commissions'] ?? 0)));
  final perfil = await ref.watch(perfilProvider.future);
  if (perfil == null || !perfil.esAdmin) throw const SinPermiso();
  return ref.watch(equipoRepoProvider).pagos();
});
