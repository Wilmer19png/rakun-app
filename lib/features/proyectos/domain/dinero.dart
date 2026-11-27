/// Dinero del proyecto (moneyPanel de app/admin-dinero.js): lo que cobra el cliente, lo que gana cada quien
/// por tarea, la comisión del manager y lo que queda para RAKÜN. Usa las cuentas portadas con paridad.
library;

import '../../cotizaciones/domain/calculo.dart';
import '../../cotizaciones/domain/comisiones.dart';
import '../../cotizaciones/domain/js.dart';
import '../../cotizaciones/domain/pagos.dart';

class ResumenDinero {
  const ResumenDinero({
    required this.mensual,
    required this.cobra,
    required this.pagosEquipo,
    required this.personas,
    required this.comisionAhora,
    required this.pagado,
    required this.manager,
    required this.unaVez,
    required this.equipo,
    required this.sugeridos,
    required this.paraTipo,
  });

  final bool mensual; // Redes: se cobra cada mes
  final double cobra, pagosEquipo, comisionAhora, pagado;
  final int personas;
  final Manager? manager;
  final ({double venta, double operacion, double pv, double po})? unaVez;
  final Map<String, Object>? equipo; // planTeam
  final List<(String, double)> sugeridos; // [('Manager', $), ('Edición', $)…] sin los ceros
  final Map<String, double> paraTipo; // FOR_KIND: tipo de tarea → pago sugerido

  double get queda => cobra - pagosEquipo - comisionAhora;
  double get sugeridoTotal => sugeridos.fold(0.0, (s, x) => s + x.$2);
  double get ronda => n0(equipo?['ronda']);

  /// `Math.round(a / b * 100)` (o null si no hay cobro).
  int? pct(double a) => cobra == 0 ? null : jsRound(a / cobra * 100).toInt();
}

/// "2026-11-01": el mes en curso en Colombia (monthStart de la web).
String inicioDeMes(String hoyCO) => '${hoyCO.substring(0, 7)}-01';

/// ¿La tarea cuenta este mes? En Redes, solo las que vencen desde el día 1 (o sin fecha).
bool enElMes({required bool mensual, required Object? vence, required String mes}) => !mensual || vence == null || '$vence'.compareTo(mes) >= 0;

ResumenDinero resumenDinero({
  required String mundo,
  required Map<String, dynamic>? quote,
  required List<Map<String, dynamic>> tareas,
  required List<Map<String, dynamic>> pagos,
  required List<Map<String, dynamic>> comisiones,
  required Reglas reglas,
  required String mes,
}) {
  final mensual = mundo == 'marca';
  final q = quote;
  final bloque = q == null ? null : mapas(q['blocks']).where((b) => b['world'] == mundo).firstOrNull;
  final cobra = mensual
      ? (() {
          final v = bloque != null ? mensualBloque(q!, bloque) : 0.0;
          return v != 0 ? v : (q != null ? totales(q).mensual : 0.0);
        })()
      : (bloque != null ? totalBloque(bloque) : 0.0);
  final pagosEquipo = tareas.where((t) => enElMes(mensual: mensual, vence: t['due_at'], mes: mes)).fold(0.0, (s, t) => s + n0(t['pay_amount']));
  final comisionAhora = comisiones.where((c) => !mensual || (c['kind'] == 'mensual' && '${c['period']}'.startsWith(mes))).fold(0.0, (s, c) => s + n0(c['amount']));
  final pagado = pagos.fold(0.0, (s, x) => s + n0(x['amount']));
  final lineaPlan = bloque == null ? null : mapas(bloque['lines']).where((l) => l['source'] == 'plan').firstOrNull;
  final pl = lineaPlan == null ? null : planDeLinea(reglas.redes, lineaPlan);
  final mgr = lineaPlan == null ? null : comisionDePlan(reglas, lineaPlan);
  final pzl = lineaPlan?['pz'] as Map?;
  final equipo = pl == null
      ? null
      : equipoDePlan(
          reglas.pagos,
          reglas.piezas,
          pzl?['parts'] != null ? mapas(pzl!['parts']) : partesDePlan(reglas.piezas, reglas.redes, pl.catKey, pl.plan, pl.conGrabacion),
          pzl?['adds'] != null ? mapas(pzl!['adds']) : const [],
        );
  final unaVez = !mensual && cobra != 0 ? managerUnaVez(reglas.pagos, '', cobra) : null;
  final sugeridos = equipo == null
      ? const <(String, double)>[]
      : [
          ('Manager', mgr?.total ?? 0.0),
          ('Edición', n0(equipo['editor'])),
          ('Grabación', n0(equipo['camara'])),
          ('Diseño', n0(equipo['diseno'])),
        ].where((x) => x.$2 != 0).toList();
  final paraTipo = equipo == null
      ? const <String, double>{}
      : {
          'edicion': n0(equipo['editor']),
          'grabacion': n0(equipo['camara']),
          'guion': n0(equipo['guiones']),
          'estrategia': n0(equipo['parrilla']),
          'diseno': n0(equipo['carruseles']),
        };
  return ResumenDinero(
    mensual: mensual,
    cobra: cobra,
    pagosEquipo: pagosEquipo,
    personas: {for (final t in tareas) if (jsVerdad(t['pay_amount'])) t['assignee_id']}.length,
    comisionAhora: comisionAhora,
    pagado: pagado,
    manager: mgr,
    unaVez: unaVez,
    equipo: equipo,
    sugeridos: sugeridos,
    paraTipo: paraTipo,
  );
}

/// El número del próximo «Pago del mes N» (los anotados como «Mes N» + 2, como la web).
int siguienteMes(List<Map<String, dynamic>> pagos) => pagos.where((x) => RegExp(r'^Mes \d+').hasMatch('${x['note'] ?? ''}')).length + 2;
