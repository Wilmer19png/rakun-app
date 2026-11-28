/// 12 · Tarifario: todo lo que se vende y «Tu pago» (app/admin-tarifario.js, loadProducts de app/pagos.js y
/// app/admin-piezas.js de la web). Con paridad.
library;

import '../../../core/datos/catalogo_web.dart';
import '../../cotizaciones/domain/fuentes.dart';
import '../../cotizaciones/domain/js.dart';
import '../../cotizaciones/domain/pagos.dart';
import '../../cotizaciones/domain/piezas.dart';

const _videos = {'Video ágil': 'agil', 'Video Pro': 'pro', 'Video Premium': 'premium', 'Video horizontal Pro': 'horizontal', 'Recorte vertical': 'recorte'};
const roles = [('venta', 'Venta · cerrar al cliente'), ('operacion', 'Operación · campañas, publicación, reporte'), ('edicion', 'Edición'), ('camara', 'Grabación'), ('diseno', 'Diseño · guiones, carruseles, parrilla')];
const pestanasTarifario = [('todo', 'Todo'), ('plan', 'Planes de Redes'), ('piezas', 'Piezas de cada plan'), ('carta', 'Carta del club'), ('web', 'Web'), ('produccion', 'Producción')];

class Grupo {
  const Grupo({required this.titulo, required this.tipo, required this.items, this.color, this.catKey, this.clave});
  final String titulo, tipo; // plan | carta | web | produccion
  final String? color, catKey, clave; // color: 'var(--yellow)' u otro de la web
  final List<Map<String, dynamic>> items;

  Map<String, Object?> aJson() => {'title': titulo, if (color != null) 'color': color, 'kind': tipo, if (clave != null) 'key': clave, if (catKey != null) 'catKey': catKey, 'items': items};
}

/// loadProducts: todo lo que se vende, por grupos (lo publicado en 09 encima de lo de fábrica).
List<Grupo> productos({Object? marca, Object? web, Object? produccion}) {
  final redes = redesDe(marca);
  final w = (web is Map && jsVerdad(web['plans'])) ? web : catalogoWeb['WEB'] as Map;
  final p = (produccion is Map && produccion['rates'] is List) ? produccion : catalogoWeb['BASE_RATES'] as Map;
  final out = <Grupo>[];
  for (final c in mapas(redes['cats'])) {
    out.add(Grupo(
      titulo: 'Redes · ${c['name']}',
      color: c['color'] as String?,
      tipo: 'plan',
      catKey: c['key'] as String?,
      items: [
        for (final pl in mapas(c['plans']))
          if (!jsVerdad(pl['hidden']))
            {
              'key': 'plan:${c['key']}:${'${pl['name']}'.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '')}',
              'name': pl['name'],
              if (pl.containsKey('hot')) 'hot': pl['hot'],
              'catKey': c['key'],
              'detail': [for (final r in ((pl['rows'] as List?) ?? const []).take(2).cast<List>()) '${r[1]} ${'${r[0]}'.toLowerCase()}'].join(' · '),
              'ed': limpio(n0(pl['ed'])),
              'rec': limpio(n0(pl['rec'])),
              if (pl.containsKey('ads')) 'ads': pl['ads'],
            },
      ],
    ));
  }
  for (final g in mapas(redes['carta'])) {
    out.add(Grupo(titulo: 'Carta del club · ${g['name']}', tipo: 'carta', clave: 'carta:${g['name']}', items: [
      for (final it in (g['items'] as List).cast<List>())
        if (!(it.length > 4 && jsVerdad(it[4])))
          {'key': 'carta:${g['name']}', 'name': it[0], 'unit': it[1], 'price': limpio(n0(it[2])), if (it.length > 3 && it[3] != null) 'detail': it[3]},
    ]));
  }
  out.add(Grupo(titulo: 'Web y apps', color: 'var(--pink)', tipo: 'web', clave: 'web', items: [
    for (final pl in mapas(w['plans']))
      if (!jsVerdad(pl['hidden'])) {'key': 'web', 'name': pl['name'], 'unit': 'por proyecto', 'price': limpio(n0('${pl['price']}'.replaceAll(RegExp(r'\D'), ''))), if (pl.containsKey('for')) 'detail': pl['for']},
  ]));
  out.add(Grupo(titulo: 'Producción audiovisual · tarifas base', color: 'var(--blue)', tipo: 'produccion', clave: 'produccion', items: [
    for (final r in (p['rates'] as List).cast<List>()) {'key': 'produccion', 'name': r[0], 'unit': '${r[1]} · por ${r[2]}', 'price': limpio(n0(r[3])), 'detail': ''},
  ]));
  return out;
}

/// Qué partes cubre quien mira (09 → Tarifas y pagos). El admin que no cubre nada ve la del manager.
({List<String> mias, bool admin}) partesQueCubre(Map pagos, {required String yo, required bool esAdmin}) {
  final cover = (pagos['cover'] as Map?) ?? const {};
  final mias = [for (final (r, _) in roles) if (cover[r] == yo) r];
  if (mias.isEmpty && esAdmin) return (mias: const ['venta', 'operacion'], admin: true);
  return (mias: mias, admin: false);
}

/// planPay: lo que se lleva quien mira en un plan, al mes.
List<(String, double)> pagoDePlan(Reglas r, List<String> mias, String catKey, String nombre, bool conGrabacion) {
  final m = managerDePlan(r.pagos, r.redes, catKey, nombre, conGrabacion);
  final t = equipoDePlan(r.pagos, r.piezas, partesDePlan(r.piezas, r.redes, catKey, nombre, conGrabacion));
  bool tiene(String x) => mias.contains(x);
  return [
    if (m != null && tiene('venta') && m.venta + m.grabacion != 0) ('Venta', m.venta + m.grabacion),
    if (m != null && tiene('operacion') && m.operacion != 0) ('Operación', m.operacion),
    if (tiene('edicion') && n0(t['editor']) != 0) ('Edición', n0(t['editor'])),
    if (tiene('camara') && n0(t['camara']) != 0) ('Grabación', n0(t['camara'])),
    if (tiene('diseno') && n0(t['diseno']) != 0) ('Diseño', n0(t['diseno'])),
  ];
}

/// pay de un producto suelto: (total, partes con su %), o null si no le toca nada.
({double total, List<(String, double, double)> partes})? pagoDeItem(Reglas r, List<String> mias, Map it) {
  final precio = n0(it['price']);
  if (precio == 0) return null;
  final m = managerUnaVez(r.pagos, '${it['name']}', precio);
  bool tiene(String x) => mias.contains(x);
  final ed = r.pagos['editor'] as Map;
  final partes = [
    if (tiene('venta') && m.venta != 0) ('Venta', m.venta, m.pv),
    if (tiene('operacion') && m.operacion != 0) ('Operación', m.operacion, m.po),
    if (tiene('edicion') && _videos.containsKey(it['name'])) ('Edición', r100(precio * n0(ed['pct']) / 100), n0(ed['pct'])),
  ];
  if (partes.isEmpty) return null;
  return (total: partes.fold(0.0, (s, x) => s + x.$2), partes: partes);
}

/// planChecks: cada plan publicado con sus piezas y si la suma da lo publicado.
class Chequeo {
  const Chequeo({required this.categoria, required this.plan, required this.partes, required this.definido, required this.suma, required this.ed, required this.rec});
  final Map categoria, plan;
  final List<Map<String, dynamic>> partes;
  final bool definido;
  final double suma, ed, rec;
  bool get cuadra => definido && suma == ed;
}

List<Chequeo> chequeosPiezas(Map piezas, Map redes) => [
      for (final c in mapas(redes['cats']))
        for (final p in mapas(c['plans']))
          if (!jsVerdad(p['hidden']))
            () {
              final filas = (piezas['plans'] as Map)[claveDePlan('${c['key']}', '${p['name']}')] as List?;
              final partes = [for (final f in (filas ?? const []).cast<List>()) <String, dynamic>{'k': f[0], 'q': limpio(nDigitos(f[1])), 'p': limpio(nDigitos(f[2]))}];
              return Chequeo(
                categoria: c,
                plan: p,
                partes: partes,
                definido: filas != null,
                suma: partes.fold(0.0, (s, x) => s + n0(x['q']) * n0(x['p'])),
                ed: nDigitos(p['ed']),
                rec: nDigitos(p['rec']),
              );
            }(),
    ];

/// El texto para mandar por WhatsApp o copiar (summary de la web). pesos = cop de la web.
String resumenProducto(Grupo g, Map it, String Function(num) pesos) {
  if (g.tipo == 'plan') {
    return 'RAKÜN · ${g.titulo.replaceFirst('Redes · ', '')} · ${it['name']}\n${it['detail'] ?? ''}\nSolo edición: ${pesos(n0(it['ed']))} / mes\nCon grabación: ${pesos(n0(it['rec']))} / mes${jsVerdad(it['ads']) ? '\nPauta aparte desde ${pesos(n0(it['ads']))} / mes' : ''}';
  }
  return 'RAKÜN · ${it['name']}${jsVerdad(it['detail']) ? '\n${it['detail']}' : ''}\n${n0(it['price']) != 0 ? pesos(n0(it['price'])) : 'A cotizar'} · ${'${it['unit'] ?? ''}'.toLowerCase()}';
}

/// Filtrar por pestaña y búsqueda (draw de la web).
List<Grupo> filtrarProductos(List<Grupo> gs, String tab, String q) {
  final t = q.trim().toLowerCase();
  return [
    for (final g in gs)
      if (tab == 'todo' || g.tipo == tab)
        Grupo(
          titulo: g.titulo,
          tipo: g.tipo,
          color: g.color,
          catKey: g.catKey,
          clave: g.clave,
          items: [for (final it in g.items) if (t.isEmpty || '${it['name']} ${it['detail'] ?? ''} ${g.titulo}'.toLowerCase().contains(t)) it],
        ),
  ].where((g) => g.items.isNotEmpty).toList();
}
