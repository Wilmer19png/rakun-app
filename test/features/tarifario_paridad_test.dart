import 'dart:convert';
import 'dart:io';

import 'package:app/features/cotizaciones/domain/js.dart';
import 'package:app/features/cotizaciones/domain/pagos.dart';
import 'package:app/features/cotizaciones/domain/piezas.dart';
import 'package:app/features/tarifario/domain/tarifario.dart';
import 'package:flutter_test/flutter_test.dart';

/// Paridad con loadProducts (pagos.js), «Tu pago» (admin-tarifario.js) y planChecks (admin-piezas.js) de la web
/// (test/paridad/tarifario.json; regenerar con `node test/paridad/generar_tarifario.mjs`).
void main() {
  final j = jsonDecode(File('test/paridad/tarifario.json').readAsStringSync()) as Map<String, dynamic>;

  test('loadProducts de fábrica y con lo publicado', () {
    expect([for (final g in productos()) g.aJson()], j['fabrica']);
    final e = j['entrada'] as Map;
    expect([for (final g in productos(marca: e['marca'], web: e['web'], produccion: e['produccion'])) g.aJson()], j['publicados']);
  });

  test('«Tu pago» para el admin y para quien cubre cada parte', () {
    final fab = productos();
    for (final t in mapas(j['tuPago'])) {
      final r = Reglas.desde(pagosGuardados: (t['pagos'] as Map)['v'] == 2 && (t['pagos'] as Map)['cover'] is Map && ((t['pagos'] as Map)['cover'] as Map).isNotEmpty ? t['pagos'] : null);
      // las reglas del generador ya vienen unidas: se usan tal cual
      final reglas = Reglas(pagos: Map<String, dynamic>.from(t['pagos'] as Map), piezas: r.piezas, redes: r.redes);
      final p = partesQueCubre(reglas.pagos, yo: t['yo'] as String, esAdmin: t['isAdmin'] as bool);
      expect([p.mias, p.admin], [t['mine'], t['admin']], reason: '${t['yo']}');
      final planes = [
        for (final g in fab.where((g) => g.tipo == 'plan'))
          for (final it in g.items)
            [
              for (final grab in [false, true]) [for (final (k, v) in pagoDePlan(reglas, p.mias, '${it['catKey']}', '${it['name']}', grab)) [k, limpio(v)]],
            ],
      ];
      expect(planes, t['planes'], reason: 'planes de ${t['yo']}');
      final items = [
        for (final g in fab.where((g) => g.tipo != 'plan'))
          for (final it in g.items)
            () {
              final x = pagoDeItem(reglas, p.mias, it);
              return x == null ? null : {'total': limpio(x.total), 'parts': [for (final (k, v, pc) in x.partes) [k, limpio(v), limpio(pc)]]};
            }(),
      ];
      expect(items, t['items'], reason: 'sueltos de ${t['yo']}');
    }
  });

  test('piezas de cada plan: si la suma cuadra con lo publicado', () {
    final casos = [
      (unirPiezas(null), Reglas.desde().redes),
      (Map<String, dynamic>.from(j['piezasPub'] as Map), Map<String, dynamic>.from((j['entrada'] as Map)['marca'] as Map)),
    ];
    for (var i = 0; i < casos.length; i++) {
      final cs = chequeosPiezas(casos[i].$1, casos[i].$2);
      expect(
        [
          for (final x in cs)
            {
              'key': claveDePlan('${x.categoria['key']}', '${x.plan['name']}'),
              'parts': x.partes,
              'rows': x.definido,
              'sum': limpio(x.suma),
              'ed': limpio(x.ed),
              'rec': limpio(x.rec),
              'ok': x.cuadra,
            },
        ],
        (j['chequeos'] as List)[i],
        reason: 'caso $i',
      );
    }
  });
}
