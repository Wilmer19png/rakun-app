/// Cuánto se lleva cada quien: app/pagos.js de la web (gestor 09 → Tarifas y pagos, versión 2).
/// Incluye el arreglo H6 (rama fase-19): un plan «con grabación» al que se le quitó la grabación se cobra
/// como plan sin grabación.
library;

import '../../../core/datos/catalogo_web.dart';
import 'fuentes.dart';
import 'js.dart';
import 'piezas.dart';

const niveles3 = ['Ritmo', 'Equilibrio', 'Impacto'];
const _extras = ['Campaña extra', 'Retargeting extra'];
const _videos = {'Video ágil': 'agil', 'Video Pro': 'pro', 'Video Premium': 'premium', 'Video horizontal Pro': 'horizontal', 'Recorte vertical': 'recorte'};

/// Las reglas para cobrar: los % y pagos, las piezas y los precios publicados (loadPayRules).
class Reglas {
  const Reglas({required this.pagos, required this.piezas, required this.redes});
  final Map<String, dynamic> pagos, piezas, redes;

  factory Reglas.desde({Object? pagosGuardados, Object? piezasGuardadas, Object? marca}) =>
      Reglas(pagos: unirPagos(pagosGuardados), piezas: unirPiezas(piezasGuardadas), redes: redesDe(marca));
}

/// mergePagos: lo guardado por el admin (la versión 1, de % por rol, se reemplaza por esta).
Map<String, dynamic> unirPagos(Object? guardado) {
  final base = clonar(Map<String, dynamic>.from(catalogoWeb['PAGOS_BASE'] as Map));
  if (!jsVerdad(guardado) || guardado is! Map) return base;
  if (guardado['v'] != 2) {
    final c = (guardado['cover'] as Map?) ?? const {};
    Object? o(Object? v) => jsVerdad(v) ? v : null;
    base['cover'] = {
      'venta': o(c['manager']),
      'operacion': o(c['manager']),
      'edicion': o(c['edicion']),
      'camara': o(c['camara']),
      'diseno': o(jsVerdad(c['diseno']) ? c['diseno'] : c['estrategia']),
    };
    return base;
  }
  Map<String, dynamic> m(String k) => {...base[k] as Map<String, dynamic>, ...Map<String, dynamic>.from((guardado[k] as Map?) ?? const {})};
  return {...base, ...Map<String, dynamic>.from(guardado), 'manager': m('manager'), 'editor': m('editor'), 'camara': m('camara'), 'diseno': m('diseno')};
}

String? _nivel(String nombre) => niveles3.where((l) => nombre.toLowerCase().contains(l.toLowerCase())).firstOrNull;

Map? _plan(Map redes, String catKey, String nombre) {
  final cat = mapas(redes['cats']).where((c) => c['key'] == catKey).firstOrNull;
  return cat == null ? null : mapas(cat['plans']).where((p) => p['name'] == nombre).firstOrNull;
}

class Manager {
  const Manager({required this.nivel, required this.base, required this.opBase, required this.recExtra, required this.pct, required this.venta, required this.operacion, required this.grabacion});
  final String nivel;
  final double base, opBase, recExtra, venta, operacion, grabacion;
  final Map pct;
  double get total => venta + operacion + grabacion;

  Map<String, Object> aJson() => {
        'level': nivel,
        'base': limpio(base),
        'opBase': limpio(opBase),
        'recExtra': limpio(recExtra),
        'venta': limpio(venta),
        'operacion': limpio(operacion),
        'grabacion': limpio(grabacion),
        'total': limpio(total),
      };
}

/// planManager: el manager en un plan de Redes, al mes. precio = lo que paga el cliente por el plan
/// (si se personalizó, el plan con sus cambios sin los extras).
Manager? managerDePlan(Map pagos, Map redes, String catKey, String planNombre, bool conGrabacion, [double? precio]) {
  final lv = _nivel(planNombre);
  final pl = _plan(redes, catKey, planNombre);
  if (lv == null || pl == null) return null;
  final pc = (((pagos['manager'] as Map)[catKey == 'gestion' ? 'gestion' : 'contenido'] as Map?)?[lv] as Map?) ?? const {};
  final ed = nPagos(pl['ed']), rec = nPagos(pl['rec']);
  final base = (precio ?? (conGrabacion ? rec : ed)) - (conGrabacion ? rec - ed : 0);
  final contenido = _plan(redes, 'contenido', planNombre);
  final opBase = catKey == 'gestion' && contenido != null ? _max0(ed - nPagos(contenido['ed'])) : 0.0;
  final recExtra = conGrabacion ? _max0(rec - ed) : 0.0;
  return Manager(
    nivel: lv,
    base: base,
    opBase: opBase,
    recExtra: recExtra,
    pct: pc,
    venta: r100(base * nPagos(pc['venta']) / 100),
    operacion: r100(opBase * nPagos(pc['operacion']) / 100),
    grabacion: r100(recExtra * nPagos(pc['grabacion']) / 100),
  );
}

double _max0(double v) => v > 0 ? v : 0;

/// oneTimeManager: el manager en una venta suelta (carta del club, web, producción), una sola vez.
({double venta, double operacion, double pv, double po}) managerUnaVez(Map pagos, String nombre, double monto) {
  final m = pagos['manager'] as Map;
  if (_extras.contains(nombre)) {
    final e = m['extras'] as Map;
    return (venta: r100(monto * nPagos(e['venta']) / 100), operacion: r100(monto * nPagos(e['operacion']) / 100), pv: nPagos(e['venta']), po: nPagos(e['operacion']));
  }
  final pv = _videos.containsKey(nombre) ? nPagos(m['video']) : nPagos(m['otros']);
  return (venta: r100(monto * pv / 100), operacion: 0.0, pv: pv, po: 0.0);
}

/// planOfLine: una línea de plan de una cotización → catKey, nombre del plan y si va con grabación.
({String catKey, String plan, bool conGrabacion})? planDeLinea(Map redes, Map linea) {
  final partes = '${linea['name']}'.split(' · ');
  final cat = mapas(redes['cats']).where((c) => c['name'] == partes[0]).firstOrNull;
  if (cat == null || partes.length < 2 || partes[1].isEmpty) return null;
  return (catKey: cat['key'] as String, plan: partes[1], conGrabacion: RegExp('grabaci', caseSensitive: false).hasMatch(partes.length > 2 ? partes[2] : ''));
}

/// planTeam: el equipo en un plan (editor, quien graba y diseñadora), según sus piezas.
Map<String, Object> equipoDePlan(Map pagos, Map piezas, List<Map<String, dynamic>> partes, [List<Map<String, dynamic>> extras = const []]) {
  final cuenta = <String, double>{};
  var recExtra = 0.0;
  for (final x in partes.where((p) => !jsVerdad(p['off']))) {
    final k = '${x['k']}';
    if (k.startsWith('pack:')) {
      final pk = mapas(piezas['packs']).where((p) => 'pack:${p['key']}' == k).firstOrNull;
      for (final e in ((pk?['has'] as Map?) ?? const {}).entries) {
        cuenta[e.key as String] = (cuenta[e.key] ?? 0) + n0(e.value) * (jsVerdad(x['q']) ? n0(x['q']) : 1);
      }
    } else if (k == 'grabacion') {
      recExtra += n0(x['q']) * n0(x['p']);
    } else {
      cuenta[k] = (cuenta[k] ?? 0) + n0(x['q']);
    }
  }
  for (final a in extras) {
    final k = _videos[a['name']];
    if (k != null) cuenta[k] = (cuenta[k] ?? 0) + nPagos(a['qty']);
  }
  double lista(String k) => nPagos(((piezas['items'] as Map)[k] as Map?)?['price']);
  final vids = ['agil', 'pro', 'premium', 'horizontal', 'recorte'].where((k) => jsVerdad(cuenta[k])).toList();
  final ed = pagos['editor'] as Map;
  final editor = r100(vids.fold<double>(0.0, (s, k) => s + cuenta[k]! * lista(k) * nPagos(ed['pct']) / 100));
  final top = vids.reversed.where((k) => const ['premium', 'pro', 'agil'].contains(k)).firstOrNull ?? vids.firstOrNull;
  final ronda = top != null ? r100(lista(top) * nPagos(ed['ronda']) / 100) : 0.0;
  final camara = r100(recExtra * nPagos((pagos['camara'] as Map)['pct']) / 100);
  final d = pagos['diseno'] as Map;
  final guiones = (cuenta['guion'] ?? 0) * nPagos(d['guion']);
  final carruseles = (cuenta['carrusel'] ?? 0) * nPagos(d['carrusel']);
  final parrilla = jsVerdad(cuenta['parrilla']) ? nPagos(d['parrilla']) : 0.0;
  return {
    'count': {for (final e in cuenta.entries) e.key: limpio(e.value)},
    'vids': vids,
    'editor': limpio(editor),
    'ronda': limpio(ronda),
    'camara': limpio(camara),
    'guiones': limpio(guiones),
    'carruseles': limpio(carruseles),
    'parrilla': limpio(parrilla),
    'diseno': limpio(guiones + carruseles + parrilla),
  };
}

/// partsForPlan: las piezas de un plan publicado (sin personalizar).
List<Map<String, dynamic>> partesDePlan(Map piezas, Map redes, String catKey, String planNombre, bool conGrabacion) {
  final pl = _plan(redes, catKey, planNombre);
  final filas = ((piezas['plans'] as Map)[claveDePlan(catKey, planNombre)] as List?) ?? const [];
  final partes = [for (final f in filas.cast<List>()) <String, dynamic>{'k': f[0], 'q': limpio(nPagos(f[1])), 'p': limpio(nPagos(f[2]))}];
  if (conGrabacion && pl != null) partes.add({'k': 'grabacion', 'q': 1, 'p': limpio(_max0(nPagos(pl['rec']) - nPagos(pl['ed'])))});
  return partes;
}
