/// De dónde salen las líneas de una cotización: app/quote-sources.js (loadSources) de la web.
/// Lee lo publicado en el gestor 09 (plan_catalog y app_settings 'piezas'); si no hay nada, los datos de fábrica.
library;

import '../../../core/datos/catalogo_web.dart';
import 'js.dart';
import 'piezas.dart';

/// Un renglón del buscador de líneas.
class Item {
  const Item({required this.grupo, required this.nombre, required this.detalle, required this.unidad, required this.precio, required this.origen, this.pz});
  final String grupo, nombre, unidad, origen;
  final String? detalle;
  final double precio;
  final Map<String, dynamic>? pz;

  Map<String, Object?> aJson() => {
        'group': grupo,
        'name': nombre,
        if (detalle != null) 'detail': detalle,
        'unit': unidad,
        'price': limpio(precio),
        'source': origen,
        if (pz != null || origen == 'plan' && grupo != 'Planes de web') 'pz': pz,
      };

  /// La línea que se agrega a la cotización al elegirlo (data-pick de la web).
  Map<String, dynamic> comoLinea() => {
        'name': nombre,
        'detail': jsVerdad(detalle) ? detalle : '',
        'source': origen,
        'qty': 1,
        'unit': unidad,
        'price': jsVerdad(precio) ? limpio(precio) : 0,
        if (pz != null) ...{'pz': clonar(pz), 'changes': <dynamic>[]},
      };
}

class Fuentes {
  const Fuentes({required this.recibo, required this.piezas, required this.carta, required this.pestanas});
  final Map<String, dynamic> recibo, piezas;
  final List<Item> carta;

  /// mundo → [(nombre de la pestaña, renglones)].
  final Map<String, List<(String, List<Item>)>> pestanas;
}

bool esRedes(Object? c) => c is Map && c['v'] == 2 && c['cats'] is List;

/// Redes publicado encima de lo de fábrica (`{ ...REDES, ...m }`).
Map<String, dynamic> redesDe(Object? marca) {
  final base = Map<String, dynamic>.from(catalogoWeb['REDES'] as Map);
  return esRedes(marca) ? {...base, ...Map<String, dynamic>.from(marca as Map)} : base;
}

String _unidad(Object? u) => (u ?? '').toString().replaceFirst(RegExp('^por ', caseSensitive: false), '').toLowerCase();

/// priceInCarta: el precio de un servicio de la carta por su nombre.
(Object?, Object?)? precioEnCarta(Map data, String nombre) {
  for (final g in mapas(data['carta'])) {
    final it = (g['items'] as List).cast<List>().where((x) => x[0] == nombre).firstOrNull;
    if (it != null) return (it[2], it[1]);
  }
  return null;
}

Map<String, dynamic>? _pzDe(Map piezas, String catKey, Map pl, String modo) {
  final partes = partesDe(piezas, catKey, {...pl, 'ed': limpio(nDigitos(pl['ed'])), 'rec': limpio(nDigitos(pl['rec']))}, modo);
  if (partes == null) return null;
  return {
    'base': limpio(nDigitos(modo == 'grabacion' ? pl['rec'] : pl['ed'])),
    'parts': [
      for (final x in partes) {...x, 'o': {'k': x['k'], 'q': x['q'], 'p': x['p']}}
    ],
    'adds': <dynamic>[],
  };
}

/// loadSources sin red: m, w, p, r = contenido de plan_catalog ('marca', 'web', 'produccion', 'recibo'); pz = app_settings 'piezas'.
Fuentes armarFuentes({Object? marca, Object? web, Object? produccion, Object? recibo, Object? piezasGuardadas}) {
  final piezas = unirPiezas(piezasGuardadas);
  final redes = redesDe(marca);
  final webD = (web is Map && jsVerdad(web['plans'])) ? web : catalogoWeb['WEB'] as Map;
  final prod = (produccion is Map && produccion['rates'] is List) ? produccion : catalogoWeb['BASE_RATES'] as Map;
  final rec = {...Map<String, dynamic>.from(catalogoWeb['BASE_RECIBO'] as Map), if (recibo is Map) ...Map<String, dynamic>.from(recibo)};
  final pieces = catalogoWeb['PIECES'] as Map;

  final carta = [
    for (final g in mapas(redes['carta']))
      for (final it in (g['items'] as List).cast<List>())
        if (!(it.length > 4 && jsVerdad(it[4])))
          Item(grupo: g['name'] as String, nombre: it[0] as String, detalle: it.length > 3 ? it[3] as String? : null, unidad: _unidad(it[1]), precio: nDigitos(it[2]), origen: 'carta'),
  ];
  final planes = <Item>[];
  for (final c in mapas(redes['cats'])) {
    for (final pl in mapas(c['plans'])) {
      if (jsVerdad(pl['hidden'])) continue;
      final filas = [for (final r in (pl['rows'] as List? ?? const []).cast<List>()) '${r[1]} ${(r[0] as String).toLowerCase()}'].join(' · ');
      planes
        ..add(Item(grupo: c['name'] as String, nombre: '${c['name']} · ${pl['name']} · solo edición', detalle: filas, unidad: 'mes', precio: nDigitos(pl['ed']), origen: 'plan', pz: _pzDe(piezas, c['key'] as String, pl, 'edicion')))
        ..add(Item(
          grupo: c['name'] as String,
          nombre: '${c['name']} · ${pl['name']} · con grabación',
          detalle: '$filas · ${jsVerdad(pl['recText']) ? pl['recText'] : 'grabación incluida'}',
          unidad: 'mes',
          precio: nDigitos(pl['rec']),
          origen: 'plan',
          pz: _pzDe(piezas, c['key'] as String, pl, 'grabacion'),
        ));
    }
  }
  final cambios = [
    for (final pc in pieces.values.cast<Map>())
      if (precioEnCarta(redes, pc['item'] as String) case final c?)
        Item(grupo: 'Piezas sueltas', nombre: '${pc['item']} adicional', detalle: '', unidad: _unidad(c.$2), precio: nDigitos(c.$1), origen: 'cambio'),
  ];
  final libreria = [
    for (final g in mapas(redes['library']))
      for (final f in (g['formats'] as List).cast<List>())
        () {
          final pc = pieces[f[2]] as Map?;
          final c = pc == null ? null : precioEnCarta(redes, pc['item'] as String);
          return Item(grupo: g['title'] as String, nombre: f[0] as String, detalle: f[1] as String?, unidad: c != null ? _unidad(c.$2) : 'video', precio: c != null ? nDigitos(c.$1) : 0, origen: 'libreria');
        }(),
  ];
  final planesWeb = [
    for (final pl in mapas(webD['plans']))
      if (!jsVerdad(pl['hidden']))
        Item(grupo: 'Planes de web', nombre: pl['name'] as String, detalle: (pl['list'] as List? ?? const []).join(' · '), unidad: 'proyecto', precio: nDigitos(pl['price']), origen: 'plan'),
  ];
  final sugeridos = [
    for (final e in (catalogoWeb['WEB_EXTRAS'] as List).cast<List>())
      Item(grupo: 'Sugeridos', nombre: e[0] as String, detalle: e[1] as String, unidad: e[2] as String, precio: 0, origen: 'libre'),
  ];
  final tarifas = [
    for (final r in (prod['rates'] as List).cast<List>()) Item(grupo: r[1] as String, nombre: r[0] as String, detalle: '', unidad: r[2] as String, precio: nDigitos(r[3]), origen: r[1] as String),
  ];

  return Fuentes(recibo: rec, piezas: piezas, carta: carta, pestanas: {
    'marca': [('Planes', planes), ('Cambios al plan', cambios), ('Carta del club', carta), ('Librería', libreria)],
    'web': [('Planes de web', planesWeb), ('Carta del club', carta), ('Sugeridos', sugeridos)],
    'produccion': [('Tarifas base', tarifas), ('Carta del club', carta)],
  });
}
