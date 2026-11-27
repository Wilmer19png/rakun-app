/// Las piezas de cada plan de Redes y los cambios a un plan: planes/piezas.js y app/quote-plan.js de la web.
library;

import '../../../core/datos/catalogo_web.dart';
import 'js.dart';

/// mergePiezas: lo guardado por el admin (09 → Piezas) encima de lo de fábrica.
Map<String, dynamic> unirPiezas(Object? guardado) {
  final base = clonar(Map<String, dynamic>.from(catalogoWeb['PIEZAS'] as Map));
  if (guardado is Map && jsVerdad(guardado['items']) && jsVerdad(guardado['plans'])) {
    return {...base, ...clonar(Map<String, dynamic>.from(guardado))};
  }
  return base;
}

String claveDePlan(String catKey, String plan) => '$catKey|$plan';

Map? _pack(Map pz, String k) => (pz['packs'] as List).cast<Map>().where((p) => 'pack:${p['key']}' == k).firstOrNull;
Map? _item(Map pz, String k) => (pz['items'] as Map)[k] as Map?;

/// pieceName.
String nombrePieza(Map pz, String k) {
  if (k.startsWith('pack:')) return (_pack(pz, k)?['name'] as String?) ?? 'Paquete de videos';
  if (k == 'grabacion') return 'Grabación';
  return (_item(pz, k)?['name'] as String?) ?? k;
}

/// piecePrice.
double precioPieza(Map pz, String k) => k.startsWith('pack:') ? n0(_pack(pz, k)?['price']) : n0(_item(pz, k)?['price']);

/// alternatives: las piezas por las que se puede cambiar esta (mismo tipo).
List<String> alternativas(Map pz, String k) {
  if (k.startsWith('pack:')) return [for (final p in (pz['packs'] as List).cast<Map>()) 'pack:${p['key']}'];
  final slot = _item(pz, k)?['slot'];
  if (!jsVerdad(slot)) return const [];
  return [for (final e in (pz['items'] as Map).entries) if ((e.value as Map)['slot'] == slot) e.key as String];
}

/// isCount: se le puede cambiar la cantidad.
bool esContable(Map pz, String k) => jsVerdad(_item(pz, k)?['count']) || _item(pz, k)?['slot'] == 'campana';

/// partsOf: las piezas de un plan (con la grabación si va «con grabación»).
List<Map<String, dynamic>>? partesDe(Map pz, String catKey, Map plan, String modo) {
  final filas = (pz['plans'] as Map)[claveDePlan(catKey, plan['name'] as String)] as List?;
  if (filas == null) return null;
  final partes = [for (final f in filas.cast<List>()) <String, dynamic>{'k': f[0], 'q': limpio(n0(f[1])), 'p': limpio(n0(f[2]))}];
  if (modo == 'grabacion') {
    final g = n0(plan['rec']) - n0(plan['ed']);
    partes.add({'k': 'grabacion', 'q': 1, 'p': limpio(g > 0 ? g : 0), 'note': jsVerdad(plan['recText']) ? plan['recText'] : ''});
  }
  return partes;
}

String _firmado(double n) => n > 1 ? '${limpio(n)} × ' : '';

/// changesOf: lo que cambió frente al plan, con lo que suma o resta cada cambio.
List<Map<String, dynamic>> cambiosDe(Map pz, Map pzl) {
  final out = <Map<String, dynamic>>[];
  for (final x in mapas(pzl['parts'])) {
    final o = (x['o'] as Map?) ?? x;
    final oq = n0(o['q']), op = n0(o['p']);
    final antes = oq * op;
    if (jsVerdad(x['off'])) {
      out.add({'t': 'Sin ${nombrePieza(pz, o['k'] as String).toLowerCase()}', 'amount': limpio(-antes)});
      continue;
    }
    final xq = n0(x['q']);
    final despues = xq * n0(x['p']);
    if (x['k'] != o['k']) {
      out.add({
        't': 'Cambio: ${_firmado(oq)}${nombrePieza(pz, o['k'] as String).toLowerCase()} → ${_firmado(xq)}${nombrePieza(pz, x['k'] as String).toLowerCase()}',
        'amount': limpio(despues - antes),
      });
    } else if (xq != oq) {
      out.add({'t': '${nombrePieza(pz, x['k'] as String)}: ${limpio(oq)} → ${limpio(xq)}', 'amount': limpio(despues - antes)});
    }
  }
  for (final a in mapas(pzl['adds'])) {
    out.add({'t': '+ ${_firmado(n0(a['qty']))}${a['name']}', 'amount': limpio(n0(a['qty']) * n0(a['price'])), 'add': true});
  }
  return out.where((c) => c['amount'] != 0 || c['add'] == true).toList();
}

/// pricedWith: lo publicado + lo que suma o resta cada cambio (nunca menos de 0).
double precioConCambios(Map pzl, List<Map<String, dynamic>> cambios) {
  final v = n0(pzl['base']) + cambios.fold(0.0, (s, c) => s + (c['amount'] as num));
  return v > 0 ? v : 0;
}

/// applyPlan: recalcula los cambios y el precio de la línea del plan (cambia la línea).
void aplicarPlan(Map<String, dynamic> l, Map pz) {
  final pzl = l['pz'] as Map?;
  if (pzl == null) return;
  final c = cambiosDe(pz, pzl);
  l['changes'] = c;
  l['price'] = limpio(precioConCambios(pzl, c));
}

/* ---------- las acciones del panel «Cambiar partes del plan» (wirePlanParts) ---------- */

Map<String, dynamic> _parte(Map<String, dynamic> l, int k) => ((l['pz'] as Map)['parts'] as List)[k] as Map<String, dynamic>;

/// Cambiar una pieza por otra del mismo tipo: la original conserva su precio dentro del plan.
void cambiarPieza(Map<String, dynamic> l, int k, String nueva, Map pz) {
  final x = _parte(l, k);
  final o = x['o'] as Map;
  x['k'] = nueva;
  x['p'] = nueva == o['k'] ? o['p'] : limpio(precioPieza(pz, nueva));
  if (!esContable(pz, nueva)) x['q'] = nueva == o['k'] ? o['q'] : 1;
  aplicarPlan(l, pz);
}

/// Cantidad entre 1 y 99 (`parseInt(v) || 1`).
int cantidadValida(Object? v) {
  final p = int.tryParse(RegExp(r'^\s*[+-]?\d+').firstMatch('${v ?? ''}')?.group(0)?.trim() ?? '');
  final q = (p == null || p == 0) ? 1 : p;
  return q < 1 ? 1 : (q > 99 ? 99 : q);
}

void cambiarCantidad(Map<String, dynamic> l, int k, Object? v, Map pz) {
  _parte(l, k)['q'] = cantidadValida(v);
  aplicarPlan(l, pz);
}

void quitarPieza(Map<String, dynamic> l, int k, Map pz) {
  _parte(l, k)['off'] = true;
  aplicarPlan(l, pz);
}

/// Dejar como venía.
void deshacerPieza(Map<String, dynamic> l, int k, Map pz) {
  final x = _parte(l, k);
  final o = x['o'] as Map;
  x.addAll({'k': o['k'], 'q': o['q'], 'p': o['p'], 'off': false});
  aplicarPlan(l, pz);
}

/// Agregar un extra de la carta del club (con su precio de la carta).
void agregarExtra(Map<String, dynamic> l, Map carta, Map pz) {
  final pzl = l['pz'] as Map<String, dynamic>;
  ((pzl['adds'] ??= <dynamic>[]) as List).add(<String, dynamic>{'name': carta['name'], 'qty': 1, 'price': carta['price']});
  aplicarPlan(l, pz);
}

void cantidadExtra(Map<String, dynamic> l, int k, Object? v, Map pz) {
  (((l['pz'] as Map)['adds'] as List)[k] as Map)['qty'] = cantidadValida(v);
  aplicarPlan(l, pz);
}

void quitarExtra(Map<String, dynamic> l, int k, Map pz) {
  ((l['pz'] as Map)['adds'] as List).removeAt(k);
  aplicarPlan(l, pz);
}
