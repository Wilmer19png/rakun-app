import 'package:app/core/permisos/permisos.dart';
import 'package:app/features/equipo/domain/equipo.dart';
import 'package:flutter_test/flutter_test.dart';

/// 10 · Equipo: mismas reglas que teamLoad, viewPayouts y openPerms de la web.
void main() {
  const a = Perfil(id: 'a', rol: 'admin', nombre: 'Ana');
  const b = Perfil(id: 'b', rol: 'equipo', nombre: 'Beto', perms: {'pendientes': 'editar'});
  final ahora = DateTime(2026, 11, 28, 10);

  Map<String, dynamic> d(String id, String? quien, String? vence, [String status = 'por_hacer']) =>
      {'id': id, 'project_id': 'p', 'title': id, 'kind': 'otro', 'status': status, 'assignee_id': quien, 'due_at': vence};

  test('carga: una columna por persona y «Sin asignar» solo si hay algo sin dueño', () {
    final sin = cargaDeTrabajo([d('1', 'a', null)], [a, b], ahora: ahora);
    expect(sin.columnas.map((c) => c.id), ['a', 'b']);
    expect(sin.columnas[1].resumen, 'libre');
    final con = cargaDeTrabajo([
      d('1', 'a', DateTime(2026, 11, 27, 18).toUtc().toIso8601String()),
      d('2', 'a', DateTime(2026, 11, 30, 18).toUtc().toIso8601String()),
      d('3', null, null),
    ], [a, b], ahora: ahora);
    expect(con.columnas.map((c) => c.id), ['a', 'b', '']);
    expect(con.columnas[0].vencidos, 1);
    expect(con.columnas[0].cuenta, '2 pendientes');
    expect(con.columnas[0].resumen, '1 vencido');
    expect(con.columnas[2].resumen, 'al día');
    expect(con.max, 2);
  });

  test('pagos: lo aprobado + comisiones se debe; lo en curso va aparte; quien no tiene nada no sale', () {
    final r = deudas(
      [
        {'assignee_id': 'b', 'status': 'aprobado', 'pay_amount': '420000'},
        {'assignee_id': 'b', 'status': 'en_curso', 'pay_amount': 100000},
      ],
      [
        {'manager_id': 'b', 'amount': '50000.5'},
      ],
      [a, b],
    );
    expect(r.length, 1);
    expect(r.single.persona.id, 'b');
    expect(r.single.total, 470000.5);
    expect(r.single.enCurso, 100000);
    expect(mesDe('2026-11-01'), 'noviembre de 2026');
  });

  test('permisos: ver, editar (al quitarlo queda en ver) y plata; el rol listo se reconoce', () {
    var p = <String, String>{'pendientes': 'editar'};
    p = conVer(p, 'clientes', true);
    expect(p['clientes'], 'ver');
    p = conEditar(p, 'clientes', true);
    expect(p['clientes'], 'editar');
    p = conVer(p, 'clientes', true);
    expect(p['clientes'], 'editar'); // ya tenía editar: se queda
    p = conEditar(p, 'clientes', false);
    expect(p['clientes'], 'ver');
    p = conEditar(p, 'documentos', false);
    expect(p.containsKey('documentos'), false);
    p = conVer(p, 'clientes', false);
    expect(p.containsKey('clientes'), false);
    expect(nombreRolListo(p), 'Personalizado');
    p = conVer(p, 'equipo', true);
    expect(nombreRolListo(p), 'Editor/a');
    expect(conDinero(p, true)['dinero'], 'ver');
    expect(nombreRolListo(null), 'Todo');
  });
}
