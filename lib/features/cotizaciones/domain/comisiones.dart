/// Comisiones de un pago: app/comisiones.js de la web (con el arreglo H6 de la rama fase-19).
/// · planes de Redes → MENSUAL, una por cada mes pagado (venta + grabación a quien cubre «Venta» si la
///   cotización es suya; operación a quien cubre «Operación»).
/// · lo agregado a un plan y las ventas sueltas → ÚNICA, proporcional a lo que se pagó.
/// La comisión se calcula sobre el precio del plan SIN el descuento de la cotización (decisión de Wilmer, 2026-11-27).
library;

import 'calculo.dart';
import 'js.dart';
import 'pagos.dart';

String _mesDe(Object? d) => '${'$d'.length >= 7 ? '$d'.substring(0, 7) : '$d'}-01';

List<({Map<String, dynamic> b, Map<String, dynamic> l})> _lineasPlan(Map q) => [
      for (final b in mapas(q['blocks']))
        for (final l in mapas(b['lines']))
          if (b['world'] == 'marca' && l['source'] == 'plan') (b: b, l: l),
    ];

List<({String name, double amount})> _extrasDe(Map l) => [
      for (final a in mapas((l['pz'] as Map?)?['adds'])) (name: '${a['name']}', amount: n0(a['qty']) * n0(a['price'])),
    ];

/// planCommission: lo que el manager gana al mes por un plan de la cotización (con sus cambios, sin los extras).
Manager? comisionDePlan(Reglas reglas, Map l) {
  final p = planDeLinea(reglas.redes, l);
  if (p == null) return null;
  final precio = n0(l['price']) - _extrasDe(l).fold(0.0, (s, a) => s + a.amount);
  // «con grabación» pero se le quitó la grabación: ya es un plan sin grabación (el precio ya bajó)
  final partes = mapas((l['pz'] as Map?)?['parts']);
  final conGrabacion = p.conGrabacion && !partes.any((x) => x['k'] == 'grabacion' && jsVerdad(x['off']));
  return managerDePlan(reglas.pagos, reglas.redes, p.catKey, p.plan, conGrabacion, precio);
}

/// commissionRows: las filas de `commissions` para un pago. primero = es el primer pago de la cotización;
/// mensual = es el cobro de un mes de Redes (desde el mes 2): solo cuentan los planes.
List<Map<String, dynamic>> filasDeComision({
  required Map quote,
  required Map pago,
  required Reglas reglas,
  bool primero = false,
  bool mensual = false,
  String? proyectoId,
}) {
  final cover = (reglas.pagos['cover'] as Map?) ?? const {};
  final vendedor = jsVerdad(cover['venta']) ? cover['venta'] as String : null;
  final operador = jsVerdad(cover['operacion']) ? cover['operacion'] as String : null;
  final vendio = vendedor != null && quote['owner_id'] == vendedor;
  final filas = <Map<String, dynamic>>[];
  Map<String, dynamic> fila(String quien, Map<String, dynamic> extra) =>
      {'manager_id': quien, 'quote_id': quote['id'], 'payment_id': pago['id'], 'project_id': proyectoId, ...extra};

  if (primero || mensual) {
    for (final (b: _, :l) in _lineasPlan(quote)) {
      final c = comisionDePlan(reglas, l);
      if (c == null) continue;
      final periodo = _mesDe(pago['paid_on']);
      if (vendio && jsVerdad(c.venta + c.grabacion)) {
        filas.add(fila(vendedor, {
          'kind': 'mensual',
          'period': periodo,
          'concept': '${l['name']} · venta${jsVerdad(c.grabacion) ? ' + grabación' : ''}',
          'base': limpio(c.base),
          'pct': limpio(n0(c.pct['venta'])),
          'amount': limpio(c.venta + c.grabacion),
        }));
      }
      if (operador != null && jsVerdad(c.operacion)) {
        filas.add(fila(operador, {
          'kind': 'mensual',
          'period': periodo,
          'concept': '${l['name']} · operación',
          'base': limpio(c.opBase),
          'pct': limpio(n0(c.pct['operacion'])),
          'amount': limpio(c.operacion),
        }));
      }
    }
  }
  if (mensual) return filas;

  // ventas sueltas y lo agregado a un plan: proporcional a lo que se pagó
  final t = totales(quote);
  final parte = jsVerdad(t.total) ? _min1(n0(pago['amount']) / t.total) : 0.0;
  final acc = {
    'venta': (base: [0.0], amount: [0.0], names: <String>[]),
    'operacion': (base: [0.0], amount: [0.0], names: <String>[]),
  };
  void sumar(String nombre, double monto) {
    if (!jsVerdad(monto)) return;
    final m = managerUnaVez(reglas.pagos, nombre, monto * parte);
    if (jsVerdad(m.venta)) {
      acc['venta']!.base[0] += monto * parte;
      acc['venta']!.amount[0] += m.venta;
      acc['venta']!.names.add(nombre);
    }
    if (jsVerdad(m.operacion)) {
      acc['operacion']!.base[0] += monto * parte;
      acc['operacion']!.amount[0] += m.operacion;
      acc['operacion']!.names.add(nombre);
    }
  }

  for (final b in mapas(quote['blocks'])) {
    for (final l in mapas(b['lines'])) {
      if (b['world'] == 'marca' && l['source'] == 'plan') {
        for (final a in _extrasDe(l)) {
          sumar(a.name, a.amount);
        }
        continue;
      }
      sumar('${l['name']}'.replaceFirst(RegExp(r' adicional$'), ''), n0(l['qty']) * n0(l['price']));
    }
  }
  String concepto(List<String> n) => n.take(3).join(', ') + (n.length > 3 ? ' y ${n.length - 3} más' : '');
  final v = acc['venta']!, o = acc['operacion']!;
  if (vendio && jsVerdad(v.amount[0])) {
    filas.add(fila(vendedor, {
      'kind': 'unica',
      'period': null,
      'concept': '${concepto(v.names)} · venta',
      'base': limpio(jsRound(v.base[0])),
      'pct': limpio(jsRound(v.amount[0] / v.base[0] * 1000) / 10),
      'amount': limpio(jsRound(v.amount[0])),
    }));
  }
  if (operador != null && jsVerdad(o.amount[0])) {
    filas.add(fila(operador, {
      'kind': 'unica',
      'period': null,
      'concept': '${concepto(o.names)} · operación',
      'base': limpio(jsRound(o.base[0])),
      'pct': limpio(jsRound(o.amount[0] / o.base[0] * 1000) / 10),
      'amount': limpio(jsRound(o.amount[0])),
    }));
  }
  return filas;
}

double _min1(double v) => v < 1 ? v : 1;
