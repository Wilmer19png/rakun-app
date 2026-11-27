import 'package:app/features/cotizaciones/domain/comisiones.dart';
import 'package:app/features/cotizaciones/domain/fuentes.dart';
import 'package:app/features/cotizaciones/domain/pagos.dart';
import 'package:app/features/proyectos/domain/dinero.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dinero del proyecto (moneyPanel de admin-dinero.js). Las piezas (planTeam, planCommission, totales)
/// ya tienen paridad con el JS original; aquí se prueba cómo se juntan.
void main() {
  final fu = armarFuentes();
  final reglas = Reglas.desde();
  final plan = fu.pestanas['marca']![0].$2.firstWhere((i) => i.nombre == 'Solo contenido · Equilibrio · con grabación');
  final linea = plan.comoLinea();
  Map<String, dynamic> quote({num discount = 0, List<Map<String, dynamic>> otros = const []}) => {
        'id': 'q1',
        'blocks': [
          {'world': 'marca', 'lines': [linea]},
          ...otros,
        ],
        'discount': discount,
        'iva': false,
        'split': [50, 50],
      };

  test('Redes: cobra el plan del mes; cuenta solo tareas y comisiones de este mes', () {
    final r = resumenDinero(
      mundo: 'marca',
      quote: quote(),
      tareas: [
        {'kind': 'edicion', 'assignee_id': 'A', 'pay_amount': 400000, 'due_at': '2026-11-20T23:00:00+00:00'},
        {'kind': 'guion', 'assignee_id': 'B', 'pay_amount': 100000, 'due_at': '2026-10-20T23:00:00+00:00'}, // mes pasado
        {'kind': 'grabacion', 'assignee_id': 'A', 'pay_amount': null, 'due_at': null},
      ],
      pagos: [
        {'amount': 1990000, 'note': null},
        {'amount': 1990000, 'note': 'Mes 2'},
      ],
      comisiones: [
        {'kind': 'mensual', 'period': '2026-11-01', 'amount': 50000},
        {'kind': 'mensual', 'period': '2026-10-01', 'amount': 50000},
        {'kind': 'unica', 'period': null, 'amount': 9000},
      ],
      reglas: reglas,
      mes: '2026-11-01',
    );
    expect(r.mensual, isTrue);
    expect(r.cobra, 1990000);
    expect(r.pagosEquipo, 400000);
    expect(r.personas, 2);
    expect(r.comisionAhora, 50000);
    expect(r.queda, 1990000 - 400000 - 50000);
    expect(r.pagado, 3980000);
    expect(r.pct(r.pagosEquipo), 20);
    // lo sugerido sale de planTeam y planCommission (con paridad)
    final eq = equipoDePlan(reglas.pagos, reglas.piezas, [for (final x in (linea['pz'] as Map)['parts'] as List) Map<String, dynamic>.from(x as Map)]);
    expect(r.paraTipo['edicion'], eq['editor']);
    expect(r.paraTipo['grabacion'], eq['camara']);
    expect(r.sugeridos.first, ('Manager', comisionDePlan(reglas, linea)!.total));
    expect(siguienteMes([{'note': 'Mes 2'}, {'note': null}, {'note': 'Mes 3'}]), 4);
  });

  test('Redes con descuento: el cobro del mes lleva el descuento proporcional', () {
    final r = resumenDinero(
      mundo: 'marca',
      quote: quote(discount: 300000, otros: [
        {'world': 'web', 'lines': [{'name': 'Web', 'qty': 1, 'price': 1990000, 'source': 'plan'}]},
      ]),
      tareas: const [],
      pagos: const [],
      comisiones: const [],
      reglas: reglas,
      mes: '2026-11-01',
    );
    expect(r.cobra, 1990000 - 150000); // la mitad del descuento le toca a Redes
  });

  test('Producción: cobra el bloque una vez, todas las tareas y comisiones cuentan', () {
    final r = resumenDinero(
      mundo: 'produccion',
      quote: {
        'blocks': [
          {'world': 'produccion', 'lines': [{'name': 'Director', 'qty': 2, 'price': 800000, 'source': 'Rodaje'}]},
        ],
        'discount': 0,
      },
      tareas: [
        {'kind': 'grabacion', 'assignee_id': 'A', 'pay_amount': 300000, 'due_at': '2020-01-01T00:00:00Z'},
      ],
      pagos: const [],
      comisiones: [
        {'kind': 'unica', 'amount': 80000},
      ],
      reglas: reglas,
      mes: '2026-11-01',
    );
    expect(r.mensual, isFalse);
    expect(r.cobra, 1600000);
    expect(r.pagosEquipo, 300000);
    expect(r.comisionAhora, 80000);
    expect(r.unaVez!.pv, 5); // «otros» 5 % de fábrica
    expect(r.sugeridos, isEmpty);
  });

  test('sin cotización: nada que cobrar', () {
    final r = resumenDinero(mundo: 'web', quote: null, tareas: const [], pagos: const [], comisiones: const [], reglas: reglas, mes: '2026-11-01');
    expect(r.cobra, 0);
    expect(r.pct(10), isNull);
    expect(inicioDeMes('2026-11-27'), '2026-11-01');
  });
}
