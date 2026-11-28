import 'dart:convert';
import 'dart:io';

import 'package:app/features/cotizaciones/domain/js.dart';
import 'package:app/features/hoy/domain/seguimiento_mio.dart';
import 'package:app/features/metricas/domain/campanas.dart';
import 'package:app/features/metricas/domain/metas.dart';
import 'package:flutter_test/flutter_test.dart';

/// Paridad con metas.js, admin-meta.js (loadAds) y admin-campanas.js de la web
/// (test/paridad/metricas.json; regenerar con `node test/paridad/generar_metricas.mjs`).
/// El generador usa la hora de Colombia: esta prueba también (el equipo trabaja en Colombia).
void main() {
  final j = jsonDecode(File('test/paridad/metricas.json').readAsStringSync()) as Map<String, dynamic>;
  final ahora = DateTime.parse(j['ahora'] as String).toLocal();

  test('la máquina está en la hora de Colombia (si no, las fechas de esta prueba no cuadran)', () {
    expect(ahora.timeZoneOffset, const Duration(hours: -5));
  });

  test('compute, status y val', () {
    final m = metricasBase();
    for (final c in mapas(j['calc'])) {
      final v = calcular(c['t'] as Map);
      expect({for (final e in v.entries) e.key: e.value == null ? null : limpio(e.value!)}, c['v'], reason: '${c['t']}');
      expect({for (final k in v.keys) k: semaforo(m, k, v[k])}, c['st'], reason: '${c['t']}');
      expect({for (final k in v.keys) k: valor(m, k, v[k])}, c['val'], reason: '${c['t']}');
    }
  });

  test('formatos es-CO (cop, % y decimal)', () {
    final m = metricasBase();
    for (final f in (j['formatos'] as List).cast<List>()) {
      expect(m[f[0]]!.fmt(f[1] as num), f[2], reason: '${f[0]} ${f[1]}');
    }
  });

  test('rangos guardados por el admin', () {
    final m = metricasBase();
    aplicarRangos(m, j['guardados']);
    expect({for (final e in m.entries) e.key: [limpio(e.value.good), limpio(e.value.bad)]}, j['rangos']);
    final calc = mapas(j['calc']);
    for (var i = 0; i < calc.length; i++) {
      final v = calcular(calc[i]['t'] as Map);
      expect({for (final k in v.keys) k: semaforo(m, k, v[k])}, (j['conRangos'] as List)[i]);
    }
  });

  List<Map<String, dynamic>> anuncios() {
    final rows = unirFilas(mapas(j['filas']));
    return armarAnuncios(rows, nombres: mapas(j['nombres']), leads: mapas(j['leads']));
  }

  test('loadAds: une repetidos, traduce IDs, une lo que no cruzó y agrega las solicitudes', () {
    final ads = anuncios();
    final esperado = mapas(j['ads']);
    expect(ads.length, esperado.length);
    for (var i = 0; i < ads.length; i++) {
      final a = {...ads[i], 'list': [for (final x in ads[i]['list'] as List) (x as Map)['id']]};
      expect(a, esperado[i], reason: 'anuncio $i');
    }
  });

  test('groupCampaigns, día y estado de cada campaña', () {
    final gs = agrupar(anuncios());
    final esperado = mapas(j['grupos']);
    expect(gs.map((c) => c.nombre).toList(), esperado.map((c) => c['name']).toList());
    for (var i = 0; i < gs.length; i++) {
      final c = gs[i], e = esperado[i];
      expect(c.t, e['t'], reason: c.nombre);
      expect([c.primero, c.ultimo], [e['first'], e['last']], reason: c.nombre);
      expect(c.anuncios.map((a) => a['_i']).toList(), e['ads']);
      expect([for (final s in c.conjuntos.values) {'name': s.nombre, 't': s.t, 'ads': s.anuncios.map((a) => a['_i']).toList()}], e['sets']);
      expect(diaDeCampana(c, ahora: ahora), e['day'], reason: c.nombre);
      expect(estadoDeCampana(c, ahora: ahora), e['state'], reason: c.nombre);
    }
  });

  test('orden de las campañas (y las fijadas primero)', () {
    final gs = agrupar(anuncios());
    for (final e in (j['ordenes'] as Map).entries) {
      final k = e.key as String;
      final por = k.substring(0, k.indexOf('|')), pins = k.substring(k.indexOf('|') + 1);
      final fijadas = pins.isEmpty ? <String>[] : pins.split(',');
      expect(ordenarCampanas(gs, por, fijadas, ahora: ahora).map((c) => c.nombre).toList(), e.value, reason: e.key as String);
    }
  });

  test('seguimiento: vencimiento, etiqueta, grupo, regla de los leads y pista de la revisión', () {
    final gs = agrupar(anuncios());
    final camp = gs.firstWhere((c) => c.nombre == 'RAKÜN | Leads');
    final m = metricasBase();
    final tareas = mapas(j['tareas']);
    final leads = mapas(j['leads']);
    final seg = mapas(j['seg']);
    for (var i = 0; i < tareas.length; i++) {
      final f = tareas[i], e = seg[i];
      final due = venceDe(f, camp.primero);
      expect(due?.toUtc().toIso8601String(), e['due'] == null ? null : DateTime.parse(e['due'] as String).toUtc().toIso8601String(), reason: f['id'] as String);
      final (big, _, cls) = etiquetaVenceTarea(due, f['done_at'], ahora: ahora);
      expect([big, cls], [e['big'], e['cls']], reason: f['id'] as String);
      expect(grupoDe(f, due, ahora: ahora), e['bucket'], reason: f['id'] as String);
      if (f['kind'] == 'regla') {
        final r = estadoDeRegla(f, leads, ahora: ahora);
        expect({'n': r.n, 'text': r.texto, 'due': [r.due.$1, r.due.$3]}, e['rule'], reason: f['id'] as String);
      }
      final p = pistaDe(f, camp, m, ahora: ahora);
      final pista = p == null ? null : [for (final (n, g) in p.sinFormularios) [n, pesosCO(g)], for (final n in p.enAlerta) [n, null]];
      expect(pista, e['hint'], reason: f['id'] as String);
    }
    expect(pendientes(tareas), j['pend']);
  });

  test('00 · Hoy: el seguimiento asignado a mí (orden, aviso y la línea «Hoy»)', () {
    final mio = j['mio'] as Map;
    final abiertas = mapas(j['tareas']).where((f) => f['done_at'] == null).toList();
    final inicios = <String, String>{};
    for (final x in mapas(mio['inicios'])) {
      inicios.putIfAbsent('${x['campaign_name']}', () => '${x['day']}');
    }
    final s = SeguimientoMio.armar(abiertas, inicios, mapas(j['leads']));
    expect([for (final r in s.tareas) [r.f['id'], r.due?.toUtc().toIso8601String()]],
        [for (final e in mio['list'] as List) [e[0], e[1] == null ? null : DateTime.parse(e[1] as String).toUtc().toIso8601String()]]);
    expect([for (final f in s.reglas) f['id']], mio['rules']);
    expect(s.aviso(ahora: ahora), mio['badge']);
    expect(s.lineaHoy(ahora: ahora), mio['hoy']);
  });
}

String pesosCO(double v) => copM(v);
