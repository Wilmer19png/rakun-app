/// 00 · Hoy → lo del seguimiento de campañas (11 Métricas) asignado a mí (myFollowups, myFollowupsHTML y
/// myFollowupsBadge de app/admin-campanas.js).
library;

import '../../../core/utils/fechas.dart';
import '../../metricas/domain/campanas.dart';

class SeguimientoMio {
  const SeguimientoMio({this.tareas = const [], this.reglas = const [], this.leads = const []});

  /// Tareas (no reglas) con su fecha, de la más próxima a la sin fecha.
  final List<({Map<String, dynamic> f, DateTime? due})> tareas;
  final List<Map<String, dynamic>> reglas;
  final List<Map<String, dynamic>> leads;

  bool get vacio => tareas.isEmpty && reglas.isEmpty;
  int get total => tareas.length + reglas.length;

  static SeguimientoMio armar(List<Map<String, dynamic>> filas, Map<String, String> inicios, List<Map<String, dynamic>> leads) {
    final tareas = [
      for (final f in filas.where((f) => f['kind'] != 'regla')) (f: f, due: venceDe(f, inicios['${f['campaign']}'])),
    ];
    return SeguimientoMio(
      tareas: ordenEstable(tareas, (a, b) {
        if (a.due == null && b.due == null) return 0;
        if (a.due == null) return 1;
        if (b.due == null) return -1;
        return a.due!.compareTo(b.due!);
      }),
      reglas: filas.where((f) => f['kind'] == 'regla').toList(),
      leads: leads,
    );
  }

  DateTime _manana(DateTime ahora) => DateTime(ahora.year, ahora.month, ahora.day + 1);

  /// Lo que vence hoy o ya venció.
  List<({Map<String, dynamic> f, DateTime? due})> deHoy({DateTime? ahora}) {
    final m = _manana(ahora ?? reloj());
    return tareas.where((r) => r.due != null && r.due!.isBefore(m)).toList();
  }

  /// La línea «Hoy es la revisión día N de … Tienes N tareas atrasadas.» (o null).
  String? lineaHoy({DateTime? ahora}) {
    final now = ahora ?? reloj();
    final hoy = deHoy(ahora: now);
    final atrasadas = hoy.where((r) => r.due!.isBefore(now)).length;
    final rev = hoy.where((r) => r.f['kind'] == 'revision' && !r.due!.isBefore(now)).toList();
    if (rev.isEmpty && atrasadas == 0) return null;
    final p = StringBuffer();
    if (rev.isNotEmpty) {
      final f = rev.first.f;
      p.write('Hoy es la ${f['camp_day'] != null ? 'revisión día ${f['camp_day']}' : 'revisión'} de «${f['campaign'] ?? 'RAKÜN'}». ');
    }
    if (atrasadas > 0) p.write('Tienes $atrasadas ${atrasadas == 1 ? 'tarea atrasada' : 'tareas atrasadas'}.');
    return p.toString().trim();
  }

  /// myFollowupsBadge: lo de hoy + las reglas con leads esperando.
  int aviso({DateTime? ahora}) => deHoy(ahora: ahora).length + reglas.where((f) => estadoDeRegla(f, leads, ahora: ahora).n > 0).length;
}
