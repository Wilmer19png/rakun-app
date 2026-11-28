/// 10 · Equipo: carga de trabajo (teamLoad de admin-entregables.js), pagos y comisiones (viewPayouts de
/// admin-equipo.js) y los cambios de permisos (openPerms). Misma lógica que la web.
library;

import '../../../core/permisos/permisos.dart';
import '../../cotizaciones/domain/js.dart';
import '../../proyectos/domain/proyecto.dart';

/* ---------- Carga de trabajo ---------- */

/// Una columna: la persona (null = «Sin asignar») y lo pendiente suyo, por fecha.
class Columna {
  const Columna({required this.persona, required this.items, required this.vencidos});
  final Perfil? persona;
  final List<Map<String, dynamic>> items; // filas de deliverables con projects(name, world)
  final int vencidos;

  String get id => persona?.id ?? '';
  String get resumen => vencidos > 0 ? '$vencidos ${vencidos == 1 ? 'vencido' : 'vencidos'}' : (items.isNotEmpty ? 'al día' : 'libre');
  String get cuenta => '${items.length} ${items.length == 1 ? 'pendiente' : 'pendientes'}';
}

bool vencido(Map<String, dynamic> d, {DateTime? ahora}) => plazoDe(Entregable.desdeFila(d), ahora: ahora) == Plazo.vencido;

/// people de teamLoad: todo el equipo y, si hay algo sin asignar, una columna más al final.
({List<Columna> columnas, int max}) cargaDeTrabajo(List<Map<String, dynamic>> filas, List<Perfil> equipo, {DateTime? ahora}) {
  final personas = <Perfil?>[...equipo, if (filas.any((d) => d['assignee_id'] == null)) null];
  final cols = [
    for (final p in personas)
      () {
        final mias = filas.where((d) => (d['assignee_id'] ?? '') == (p?.id ?? '')).toList();
        return Columna(persona: p, items: mias, vencidos: mias.where((d) => vencido(d, ahora: ahora)).length);
      }(),
  ];
  var max = 1;
  for (final c in cols) {
    if (c.items.length > max) max = c.items.length;
  }
  return (columnas: cols, max: max);
}

/* ---------- Pagos y comisiones ---------- */

class Deuda {
  const Deuda({required this.persona, required this.tareas, required this.comisiones, required this.total, required this.enCurso});
  final Perfil persona;
  final List<Map<String, dynamic>> tareas, comisiones;
  final double total; // tareas aprobadas + comisiones causadas
  final double enCurso; // tareas con valor que aún no se aprueban
}

/// people de viewPayouts: lo que se le debe a cada quien (solo quien tiene algo).
List<Deuda> deudas(List<Map<String, dynamic>> tareas, List<Map<String, dynamic>> comisiones, List<Perfil> equipo) => [
      for (final p in equipo)
        () {
          final t = tareas.where((x) => x['assignee_id'] == p.id).toList();
          final c = comisiones.where((x) => x['manager_id'] == p.id).toList();
          return Deuda(
            persona: p,
            tareas: t,
            comisiones: c,
            total: t.where((x) => x['status'] == 'aprobado').fold<double>(0, (s, x) => s + n0(x['pay_amount'])) +
                c.fold<double>(0, (s, x) => s + n0(x['amount'])),
            enCurso: t.where((x) => x['status'] != 'aprobado').fold<double>(0, (s, x) => s + n0(x['pay_amount'])),
          );
        }(),
    ].where((d) => d.tareas.isNotEmpty || d.comisiones.isNotEmpty).toList();

const _meses = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

/// «noviembre de 2026» (toLocaleDateString es-CO con month long y year numeric).
String mesDe(String periodo) {
  final d = DateTime.parse('${periodo.substring(0, 10)}T12:00:00');
  return '${_meses[d.month - 1]} de ${d.year}';
}

/* ---------- Permisos (openPerms) ---------- */

/// Marcar o desmarcar «Ver» de una sección.
Map<String, String> conVer(Map<String, String> perms, String k, bool si) {
  final p = Map<String, String>.from(perms);
  if (si) {
    p[k] = p[k] ?? 'ver';
  } else {
    p.remove(k);
  }
  return p;
}

/// Marcar o desmarcar «Editar»: al quitarlo queda en «ver».
Map<String, String> conEditar(Map<String, String> perms, String k, bool si) {
  final p = Map<String, String>.from(perms);
  if (si) {
    p[k] = 'editar';
  } else if (p.containsKey(k)) {
    p[k] = 'ver';
  }
  return p;
}

Map<String, String> conDinero(Map<String, String> perms, bool si) {
  final p = Map<String, String>.from(perms);
  if (si) {
    p['dinero'] = 'ver';
  } else {
    p.remove('dinero');
  }
  return p;
}

/// El nombre corto del rol listo («Manager comercial», «Personalizado»…).
String nombreRolListo(Map<String, String>? perms) {
  final k = rolListoDe(perms);
  return (presets[k]?.nombre ?? 'Personalizado').split(' (').first;
}
