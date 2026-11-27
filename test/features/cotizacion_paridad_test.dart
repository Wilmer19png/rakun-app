import 'dart:convert';
import 'dart:io';

import 'package:app/features/cotizaciones/domain/calculo.dart';
import 'package:app/features/cotizaciones/domain/comisiones.dart';
import 'package:app/features/cotizaciones/domain/fuentes.dart';
import 'package:app/features/cotizaciones/domain/js.dart';
import 'package:app/features/cotizaciones/domain/pagos.dart';
import 'package:app/features/cotizaciones/domain/piezas.dart';
import 'package:flutter_test/flutter_test.dart';

/// Paridad con el JS ORIGINAL de la web (test/paridad/cotizaciones.json; regenerar con
/// `node test/paridad/generar_cotizaciones.mjs`). Mismas cifras, incluidos los redondeos.
void main() {
  final j = jsonDecode(File('test/paridad/cotizaciones.json').readAsStringSync()) as Map<String, dynamic>;
  final fab = armarFuentes();
  final pz = fab.piezas;

  group('fuentes (loadSources)', () {
    for (final f in mapas(j['fuentes'])) {
      test(f['caso'] as String, () {
        final e = f['entrada'] as Map;
        final s = armarFuentes(marca: e['marca'], web: e['web'], produccion: e['produccion'], recibo: e['recibo'], piezasGuardadas: e['piezas']);
        final tabs = f['tabs'] as Map;
        for (final mundo in tabs.keys) {
          final esperado = tabs[mundo] as List;
          final mio = s.pestanas[mundo]!;
          expect([for (final t in mio) t.$1], [for (final t in esperado) t[0]], reason: 'pestañas de $mundo');
          for (var i = 0; i < mio.length; i++) {
            final items = esperado[i][1] as List;
            expect(mio[i].$2.length, items.length, reason: '$mundo · ${mio[i].$1}');
            for (var k = 0; k < items.length; k++) {
              expect(mio[i].$2[k].aJson(), items[k], reason: '$mundo · ${mio[i].$1} · $k');
            }
          }
        }
        expect(s.recibo, f['recibo']);
        expect(s.piezas, f['piezas']);
      });
    }
  });

  test('cambios al plan (quote-plan + piezas)', () {
    final planes = fab.pestanas['marca']![0].$2;
    for (final e in mapas(j['escenarios'])) {
      final l = planes[e['plan'] as int].comoLinea();
      for (final op in mapas(e['pasos'])) {
        final k = op['k'] as int?;
        switch (op['op']) {
          case 'key':
            cambiarPieza(l, k!, op['v'] as String, pz);
          case 'qty':
            cambiarCantidad(l, k!, op['v'], pz);
          case 'off':
            quitarPieza(l, k!, pz);
          case 'undo':
            deshacerPieza(l, k!, pz);
          case 'add':
            final c = fab.carta[op['v'] as int];
            agregarExtra(l, {'name': c.nombre, 'price': limpio(c.precio)}, pz);
          case 'aqty':
            cantidadExtra(l, op['a'] as int, op['v'], pz);
          case 'adel':
            quitarExtra(l, op['a'] as int, pz);
        }
      }
      expect(l, e['linea'], reason: 'plan ${e['plan']} · ${e['pasos']}');
    }
  });

  final reglas = [
    Reglas.desde(),
    Reglas.desde(pagosGuardados: {'v': 2, 'cover': {'venta': 'U1', 'operacion': 'U2'}, 'manager': {'video': 9}}),
    Reglas.desde(pagosGuardados: {'cover': {'manager': 'U1', 'estrategia': 'U3'}}),
  ];

  test('totales, cuotas, mensualidad con descuento proporcional', () {
    for (final c in mapas(j['calculos'])) {
      final q = c['q'] as Map<String, dynamic>;
      expect(totales(q).aJson(), c['totals'], reason: q['id'] as String);
      expect(totales(q['split'] == null ? ({...q}..remove('split')) : q).aJson(), c['totalsSinSplit'], reason: '${q['id']} sin split');
      expect(limpio(mensual(q)), c['monthly'], reason: q['id'] as String);
      expect([for (final b in mapas(q['blocks'])) limpio(mensualBloque(q, b))], c['blockMonthly'], reason: q['id'] as String);
    }
  });

  test('comisiones (commissionRows) con 3 juegos de reglas, primer pago y mensuales', () {
    var n = 0;
    for (final c in mapas(j['calculos'])) {
      final q = c['q'] as Map<String, dynamic>;
      final esperado = c['comisiones'] as List;
      for (var r = 0; r < reglas.length; r++) {
        final juegos = esperado[r] as List;
        final t = totales(q).total;
        final montos = [jsRound(t / 2), t, 1.0, jsRound(t * 0.37) == 0 ? 1.0 : jsRound(t * 0.37)];
        for (var i = 0; i < montos.length; i++) {
          final unico = filasDeComision(quote: q, pago: {'id': 'p$i', 'amount': limpio(montos[i]), 'paid_on': '2026-11-27'}, reglas: reglas[r], primero: i == 0);
          final mes = filasDeComision(quote: q, pago: {'id': 'm$i', 'amount': limpio(montos[i]), 'paid_on': '2026-12-03'}, reglas: reglas[r], mensual: true, proyectoId: 'P1');
          expect(unico, juegos[i * 2], reason: '${q['id']} · reglas $r · pago $i');
          expect(mes, juegos[i * 2 + 1], reason: '${q['id']} · reglas $r · mes $i');
          n += 2;
        }
      }
      final planC = c['planCommission'] as List;
      final lineas = [
        for (final b in mapas(q['blocks']))
          for (final l in mapas(b['lines']))
            if (b['world'] == 'marca' && l['source'] == 'plan') l,
      ];
      for (var i = 0; i < lineas.length; i++) {
        final m = comisionDePlan(reglas[1], lineas[i]);
        final e = planC[i] as Map?;
        expect(m == null, e == null, reason: '${q['id']} planCommission $i');
        if (m != null) expect(m.aJson(), {for (final k in m.aJson().keys) k: e![k]}, reason: '${q['id']} planCommission $i');
      }
    }
    expect(n, greaterThan(900));
  });

  test('planManager', () {
    for (final m in mapas(j['managers'])) {
      final r = managerDePlan(reglas[1].pagos, reglas[1].redes, m['cat'] as String, m['plan'] as String, m['rec'] as bool, (m['price'] as num?)?.toDouble());
      final e = m['r'] as Map?;
      expect(r == null, e == null, reason: '${m['plan']}');
      if (r != null) expect(r.aJson(), {for (final k in r.aJson().keys) k: e![k]}, reason: '${m['cat']} ${m['plan']} ${m['rec']} ${m['price']}');
    }
  });

  test('oneTimeManager', () {
    for (final u in mapas(j['unaVez'])) {
      final r = managerUnaVez(reglas[1].pagos, u['name'] as String, (u['amount'] as num).toDouble());
      final e = u['r'] as Map;
      expect([limpio(r.venta), limpio(r.operacion), limpio(r.pv), limpio(r.po)], [e['venta'], e['operacion'], e['pv'], e['po']], reason: '${u['name']} ${u['amount']}');
    }
  });

  test('planTeam y partsForPlan', () {
    for (final e in mapas(j['equipos'])) {
      final partes = partesDePlan(reglas[0].piezas, reglas[0].redes, e['cat'] as String, e['plan'] as String, e['rec'] as bool);
      expect(partes, e['parts'], reason: '${e['plan']} partes');
      expect(equipoDePlan(reglas[1].pagos, reglas[0].piezas, partes, mapas(e['adds'])), e['r'], reason: '${e['plan']} ${e['rec']}');
    }
  });

  test('planOfLine, mergePagos, partLabel, nombres y precios de piezas', () {
    for (final l in mapas(j['lineas'])) {
      final r = planDeLinea(reglas[0].redes, {'name': l['name']});
      final e = l['r'] as Map?;
      expect(r == null ? null : {'catKey': r.catKey, 'planName': r.plan, 'withRec': r.conGrabacion}, e, reason: '${l['name']}');
    }
    for (final u in mapas(j['unir'])) {
      expect(unirPagos(u['g']), u['r'], reason: '${u['g']}');
    }
    for (final e in (j['etiquetas'] as List).cast<List>()) {
      expect(nombreCuota(e[0] as int, e[1] as int), e[2]);
    }
    for (final e in (j['nombres'] as List).cast<List>()) {
      final k = e[0] as String;
      expect([nombrePieza(pz, k), limpio(precioPieza(pz, k)), alternativas(pz, k), esContable(pz, k)], [e[1], e[2], e[3], e[4]], reason: k);
    }
  });
}
