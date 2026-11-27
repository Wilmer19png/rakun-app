/// 11 · Métricas → por campaña y su seguimiento: app/admin-meta.js (loadAds) y app/admin-campanas.js de la web.
/// Campaña → conjunto → anuncio, cada nivel con su semáforo; el seguimiento (tareas, revisiones del día N,
/// reglas como responder cada lead en 15 min, configuraciones). Con paridad (reloj fijo).
library;

import '../../../core/utils/fechas.dart';
import '../../cotizaciones/domain/js.dart';
import 'metas.dart';

const sinCampana = '__sin__';
const _sumas = [
  'visitors',
  'leads',
  'won',
  'sold',
  'impressions',
  'reach',
  'clicks',
  'link_clicks',
  'video_3s',
  'thruplay',
  'meta_leads',
  'messages',
  'whatsapp',
];
final _esId = RegExp(r'^\d{10,}$');
bool esIdMeta(Object? v) => _esId.hasMatch('${v ?? ''}');

/// plain: los nombres que llegaron antes de la fase 12 vienen codificados (RAK%C3%9CN+%7C+Leads…).
String plano(Object? v) {
  var t = '${v ?? ''}';
  if (RegExp(r'%[0-9a-f]{2}|\+', caseSensitive: false).hasMatch(t)) {
    try {
      t = Uri.decodeComponent(t.replaceAll('+', ' '));
    } catch (_) {}
  }
  return t.trim();
}

String _clave(Object? campana, Object? anuncio) => '${plano(campana)}|${plano(anuncio)}';

/// Orden estable (como Array.prototype.sort de JS): a igualdad, queda el orden original.
List<T> ordenEstable<T>(Iterable<T> xs, int Function(T a, T b) cmp) {
  final l = xs.toList();
  final idx = List.generate(l.length, (i) => i)..sort((i, j) => cmp(l[i], l[j]) != 0 ? cmp(l[i], l[j]) : i - j);
  return [for (final i in idx) l[i]];
}

/// Paso 1 de loadAds: une las filas repetidas (codificadas y no). Devuelve las filas en orden.
Map<String, Map<String, dynamic>> unirFilas(List<Map<String, dynamic>> filas) {
  final rows = <String, Map<String, dynamic>>{};
  for (final r in filas) {
    final k = _clave(r['campaign'], r['ad']);
    final prev = rows[k];
    if (prev == null) {
      rows[k] = {...r, 'campaign': plano(r['campaign']), 'ad': plano(r['ad']), 'list': <Map<String, dynamic>>[]};
      continue;
    }
    for (final f in [
      'visitors',
      'views',
      'leads',
      'won',
      'sold',
      'impressions',
      'reach',
      'clicks',
      'link_clicks',
      'video_3s',
      'thruplay',
      'meta_leads',
      'messages',
      'whatsapp',
    ]) {
      prev[f] = limpio(n0(prev[f]) + n0(r[f]));
    }
    if (r['spend'] != null) prev['spend'] = limpio(n0(prev['spend']) + n0(r['spend']));
  }
  return rows;
}

/// Los anuncios que llegaron con el ID de Meta en vez del nombre (hay que traducirlos con meta_insights).
List<String> idsSinNombre(Map<String, Map<String, dynamic>> rows) => [
  for (final r in rows.values)
    if (esIdMeta(r['ad'])) '${r['ad']}',
];

/// Pasos 2–4 de loadAds: traduce los IDs, une lo de Meta que no cruzó por nombre de campaña, y agrega
/// las solicitudes (leads con utm) a cada anuncio. nombres = filas de meta_insights (ad_id, ad_name, campaign_name).
List<Map<String, dynamic>> armarAnuncios(
  Map<String, Map<String, dynamic>> rows, {
  List<Map<String, dynamic>> nombres = const [],
  List<Map<String, dynamic>> leads = const [],
}) {
  for (final r in rows.values.where((r) => esIdMeta(r['ad'])).toList()) {
    final n = nombres.where((x) => x['ad_id'] == r['ad']).firstOrNull;
    if (n != null) r.addAll({'ad': n['ad_name'], 'campaign': n['campaign_name'], 'from_id': true});
  }
  for (final e in rows.entries.toList()) {
    final r = e.value;
    if (r['spend'] == null || jsVerdad(r['visitors']) || jsVerdad(r['leads']) || !jsVerdad(r['ad'])) continue;
    final twins = rows.values.where((x) => !identical(x, r) && x['spend'] == null && x['ad'] == r['ad']).toList();
    if (twins.length != 1) continue;
    for (final f in ['spend', 'impressions', 'reach', 'clicks', 'link_clicks', 'video_3s', 'thruplay', 'meta_leads', 'messages']) {
      // como JS: si no lo trae, queda «sin valor» (undefined)
      r.containsKey(f) ? twins[0][f] = r[f] : twins[0].remove(f);
    }
    for (final f in ['campaign', 'adset', 'first_day', 'last_day']) {
      if (jsVerdad(r[f])) twins[0][f] = r[f];
    }
    rows.remove(e.key);
  }
  for (final x in leads.where((x) => jsVerdad(x['utm_source']) && (jsVerdad(x['utm_campaign']) || jsVerdad(x['utm_content'])))) {
    final k = _clave(x['utm_campaign'], x['utm_content']);
    rows.putIfAbsent(
      k,
      () => {'campaign': plano(x['utm_campaign']), 'ad': plano(x['utm_content']), 'visitors': 0, 'leads': 0, 'list': <Map<String, dynamic>>[]},
    );
    (rows[k]!['list'] as List).add(x);
  }
  final ads = rows.values.toList();
  for (var i = 0; i < ads.length; i++) {
    ads[i]['_i'] = i;
  }
  return ads;
}

/// Los totales de una lista de anuncios (sumInto).
Map<String, dynamic> sumar(Map<String, dynamic> t, Map a) {
  for (final f in _sumas) {
    t[f] = limpio(n0(t[f]) + n0(a[f]));
  }
  if (a['spend'] != null) t['spend'] = limpio(n0(t['spend']) + n0(a['spend']));
  return t;
}

class Conjunto {
  Conjunto(this.nombre);
  final String nombre;
  final List<Map<String, dynamic>> anuncios = [];
  final Map<String, dynamic> t = {'spend': null};
}

class Campana {
  Campana(this.nombre);
  final String nombre;
  final List<Map<String, dynamic>> anuncios = [];
  final Map<String, Conjunto> conjuntos = {};
  final Map<String, dynamic> t = {'spend': null};
  String? primero, ultimo; // first_day / last_day (fechas "2026-11-02")
  bool get sinNombre => nombre == sinCampana;
}

/// groupCampaigns.
List<Campana> agrupar(List<Map<String, dynamic>> ads) {
  final map = <String, Campana>{};
  for (final a in ads) {
    final nombre = jsVerdad(a['campaign']) && !esIdMeta(a['campaign']) ? '${a['campaign']}' : sinCampana;
    final c = map.putIfAbsent(nombre, () => Campana(nombre));
    c.anuncios.add(a);
    sumar(c.t, a);
    final fd = a['first_day'] as String?, ld = a['last_day'] as String?;
    if (jsVerdad(fd) && (c.primero == null || fd!.compareTo(c.primero!) < 0)) c.primero = fd;
    if (jsVerdad(ld) && (c.ultimo == null || ld!.compareTo(c.ultimo!) > 0)) c.ultimo = ld;
    final sname = jsVerdad(a['adset']) ? '${a['adset']}' : 'Sin conjunto (solo visitas)';
    final s = c.conjuntos.putIfAbsent(sname, () => Conjunto(sname));
    s.anuncios.add(a);
    sumar(s.t, a);
  }
  return ordenEstable(map.values, (x, y) {
    final a = (x.sinNombre ? 1 : 0) - (y.sinNombre ? 1 : 0);
    if (a != 0) return a;
    final b = (n0(y.t['spend']) - n0(x.t['spend'])).sign.toInt();
    if (b != 0) return b;
    return (n0(y.t['leads']) - n0(x.t['leads'])).sign.toInt();
  });
}

/* ---------- fechas ---------- */
const _dia = Duration(days: 1);
DateTime _inicioDelDia(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime? _diaDe(String? iso) => iso == null ? null : DateTime.parse('${iso.substring(0, 10)}T00:00:00');
int _dias(DateTime a, DateTime b) => (a.difference(b).inMilliseconds / _dia.inMilliseconds).round();

/// campDay: el día de la campaña (0 = el primer día con gasto en Meta).
int? diaDeCampana(Campana c, {DateTime? ahora}) {
  final f = _diaDe(c.primero);
  if (f == null) return null;
  final d = _dias(_inicioDelDia(ahora ?? reloj()), f);
  return d < 0 ? 0 : d;
}

/// campState: «Activa» (gasto hace 2 días o menos), «Sin gasto reciente» o «Sin gasto».
String estadoDeCampana(Campana c, {DateTime? ahora}) {
  if (c.ultimo == null) return 'Sin gasto';
  final idle = _dias(_inicioDelDia(ahora ?? reloj()), _diaDe(c.ultimo)!);
  return idle <= 2 ? 'Activa' : 'Sin gasto reciente';
}

/// dueOf: la fecha de la tarea, o el día N contado desde que arrancó la campaña (a las 6 p. m.).
DateTime? venceDe(Map f, String? inicio) {
  if (f['due_at'] != null) return DateTime.parse('${f['due_at']}').toLocal();
  if (f['camp_day'] != null && inicio != null) {
    final d = _diaDe(inicio)!;
    return DateTime(d.year, d.month, d.day + n0(f['camp_day']).toInt(), 18);
  }
  return null;
}

/// dueLabel: (grande, pequeño, clase) — clase: 'late' | 'today' | ''.
(String, String, String) etiquetaVenceTarea(DateTime? due, Object? hecha, {DateTime? ahora}) {
  final now = ahora ?? reloj();
  if (hecha != null) return ('Hecha', fechaCorta(DateTime.parse('$hecha').toLocal()), '');
  if (due == null) return ('Sin fecha', 'cuando se pueda', '');
  final ms = due.difference(now).inMilliseconds;
  final hora = horaCorta(due);
  final fecha = diaCorto(due);
  final dias = _dias(_inicioDelDia(due), _inicioDelDia(now));
  if (ms < 0)
    return (
      dias == 0
          ? 'Venció hoy'
          : dias == -1
          ? 'Atrasada'
          : 'Atrasada ${-dias} d',
      '$fecha · $hora',
      'late',
    );
  if (dias == 0) {
    return (ms < 3600000 ? 'Quedan ${_max1(jsRound(ms / 60000).toInt())} min' : 'Quedan ${jsRound(ms / 3600000).toInt()} h', 'hoy · $hora', 'today');
  }
  if (dias == 1) return ('Mañana', fecha, '');
  return ('En $dias días', fecha, '');
}

int _max1(int v) => v < 1 ? 1 : v;

/// bucketOf: hechas | siempre (reglas) | sinfecha | hoy (atrasadas y de hoy) | proximas.
String grupoDe(Map f, DateTime? due, {DateTime? ahora}) {
  if (f['done_at'] != null) return 'hechas';
  if (f['kind'] == 'regla') return 'siempre';
  if (due == null) return 'sinfecha';
  return due.isBefore(_inicioDelDia(ahora ?? reloj()).add(_dia)) ? 'hoy' : 'proximas';
}

/* ---------- la regla de responder los leads ---------- */
const _semana = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];
int _diaJs(DateTime d) => d.weekday % 7; // getDay(): 0 = domingo

Map<String, dynamic> reglaCompleta(Object? r) => {
  'sla': 15,
  'from': 8,
  'to': 19,
  'days': [1, 2, 3, 4, 5, 6],
  ...((r as Map?)?.cast<String, dynamic>() ?? const {}),
};

bool _enHorario(Map r, DateTime d) => (r['days'] as List).contains(_diaJs(d)) && d.hour >= n0(r['from']) && d.hour < n0(r['to']);

/// ruleStatus: cuántos leads nuevos esperan respuesta y cuánto falta (o pasó) del límite.
({int n, String texto, (String, String, String) due}) estadoDeRegla(Map f, List<Map<String, dynamic>> leads, {DateTime? ahora}) {
  final now = ahora ?? reloj();
  final r = reglaCompleta(f['rule']);
  final esperando = ordenEstable(
    leads.where((l) => l['status'] == 'nueva' && (!jsVerdad(f['campaign']) || plano(l['utm_campaign']) == f['campaign'])),
    (a, b) => DateTime.parse('${a['created_at']}').compareTo(DateTime.parse('${b['created_at']}')),
  );
  final horas = '${[for (final d in r['days'] as List) _semana[(d as num).toInt()]].join(' ')} · ${limpio(n0(r['from']))}:00–${limpio(n0(r['to']))}:00';
  if (esperando.isEmpty) return (n: 0, texto: 'Nadie esperando · horario $horas', due: ('Al día', 'sin leads esperando', ''));
  final viejo = esperando.first;
  final mins0 = jsRound(now.difference(DateTime.parse('${viejo['created_at']}')).inMilliseconds / 60000).toInt();
  final mins = mins0 < 0 ? 0 : mins0;
  final falta = n0(r['sla']).toInt() - mins;
  final abierto = _enHorario(r, now);
  final n = esperando.length;
  String tiempo(int m) => m < 120 ? '$m min' : '${jsRound(m / 60).toInt()} h';
  return (
    n: n,
    texto:
        '$n ${n == 1 ? 'lead esperando' : 'leads esperando'} · el más viejo: ${viejo['name']}${jsVerdad(viejo['utm_content']) ? ' (${plano(viejo['utm_content'])})' : ''}, hace ${tiempo(mins)}${abierto ? '' : ' · fuera de horario'}',
    due: falta >= 0 ? ('$falta min', 'para responder', 'today') : ('Pasado ${tiempo(-falta)}', 'límite: ${limpio(n0(r['sla']))} min', 'late'),
  );
}

/// pendingCount: tareas sin hacer (las reglas no cuentan).
int pendientes(Iterable<Map> fu) => fu.where((f) => f['done_at'] == null && f['kind'] != 'regla').length;

/// hintOf: una pista en vivo para la revisión de hoy (desde el día anterior).
({List<(String, double)> sinFormularios, List<String> enAlerta})? pistaDe(Map f, Campana c, Map<String, Metrica> m, {DateTime? ahora}) {
  final now = ahora ?? reloj();
  if (f['kind'] != 'revision' || f['done_at'] != null) return null;
  final due = venceDe(f, c.primero);
  if (due != null && due.difference(now).inMilliseconds > 1.5 * _dia.inMilliseconds) return null;
  final idle = ordenEstable(c.anuncios.where((a) => n0(a['spend']) > 0 && n0(a['leads']) == 0), (a, b) => (n0(b['spend']) - n0(a['spend'])).sign.toInt());
  final alerta = c.anuncios.where((a) {
    final x = calcular(a);
    return ['cpm', 'hook', 'ctr', 'freq'].any((k) {
      final v = x[k];
      final mm = m[k]!;
      return v != null && (mm.dir == Dir.high ? v < mm.bad : v > mm.bad);
    });
  }).toList();
  if (idle.isEmpty && alerta.isEmpty) return null;
  String nom(Map a) => jsVerdad(a['ad']) ? '${a['ad']}' : '—';
  return (sinFormularios: [for (final a in idle.take(3)) (nom(a), n0(a['spend']))], enAlerta: [for (final a in alerta.take(3)) nom(a)]);
}

/// La plantilla de lanzamiento de campaña (TEMPLATE de la web).
const plantillaLanzamiento = <Map<String, Object?>>[
  {
    'kind': 'config',
    'camp_day': 0,
    'title': 'Llenar el formulario de /marca y confirmar que llega el evento Lead al píxel en el Administrador de eventos',
    'note': 'Administrador de eventos → Probar eventos',
  },
  {'kind': 'revision', 'camp_day': 3, 'title': 'CPM, CTR del enlace y gancho (3 s ÷ impresiones) por anuncio'},
  {'kind': 'revision', 'camp_day': 7, 'title': 'Leads por anuncio · apagar los que gastaron más de \$19.000 sin lead'},
  {
    'kind': 'revision',
    'camp_day': 14,
    'title': 'Calificados, agendados y cierres',
    'steps': ['Contar calificados, agendados y cierres en 01 Solicitudes', 'Crear conjunto de remarketing (\$3.000–\$5.000/día) en pausa'],
  },
  {
    'kind': 'regla',
    'title': 'Responder cada lead en menos de 15 min dentro de tu horario',
    'rule': {
      'sla': 15,
      'from': 8,
      'to': 19,
      'days': [1, 2, 3, 4, 5, 6],
    },
  },
];

const tiposTarea = {'tarea': 'Tarea', 'revision': 'Revisión', 'regla': 'Regla', 'config': 'Configuración'};

/// Lo que se ve como tipo de la tarea ("Revisión día 7", "Regla"…).
String tipoTarea(Map f) => f['kind'] == 'revision' && f['camp_day'] != null ? 'Revisión día ${f['camp_day']}' : tiposTarea[f['kind']] ?? 'Tarea';

/// El orden de las campañas (SORTS): activas y recientes, más gasto, más formularios, A–Z. Las fijadas van primero.
const ordenesCampana = {'recientes': 'Activas y recientes', 'gasto': 'Más gasto', 'formularios': 'Más formularios', 'nombre': 'A–Z'};

List<Campana> ordenarCampanas(List<Campana> gs, String por, List<String> fijadas, {DateTime? ahora}) {
  int activa(Campana c) => estadoDeCampana(c, ahora: ahora) == 'Activa' ? 1 : 0;
  int cmp(Campana a, Campana b) => switch (por) {
    'gasto' => (n0(b.t['spend']) - n0(a.t['spend'])).sign.toInt(),
    'formularios' => () {
      final x = (n0(b.t['leads']) - n0(a.t['leads'])).sign.toInt();
      return x != 0 ? x : (n0(b.t['spend']) - n0(a.t['spend'])).sign.toInt();
    }(),
    'nombre' => compararEs(a.nombre, b.nombre),
    _ => () {
      final x = activa(b) - activa(a);
      if (x != 0) return x;
      final y = (b.ultimo ?? '').compareTo(a.ultimo ?? '');
      if (y != 0) return y;
      return (b.primero ?? '').compareTo(a.primero ?? '');
    }(),
  };
  return ordenEstable(gs, (a, b) {
    if (a.sinNombre != b.sinNombre) return a.sinNombre ? 1 : -1;
    final pa = fijadas.indexOf(a.nombre), pb = fijadas.indexOf(b.nombre);
    if (pa != -1 || pb != -1) return (pa == -1 ? 1 << 30 : pa) - (pb == -1 ? 1 << 30 : pb);
    return cmp(a, b);
  });
}

/// localeCompare(…, 'es') para nombres: sin distinguir mayúsculas ni tildes (a igualdad, el texto tal cual).
int compararEs(String a, String b) {
  String plano(String s) {
    const de = 'ÁÀÂÄáàâäÉÈÊËéèêëÍÌÎÏíìîïÓÒÔÖóòôöÚÙÛÜúùûüÑñ';
    const a = 'AAAAaaaaEEEEeeeeIIIIiiiiOOOOooooUUUUuuuuNn';
    return [for (final ch in s.split('')) de.contains(ch) ? a[de.indexOf(ch)] : ch].join().toLowerCase();
  }

  final r = plano(a).compareTo(plano(b));
  return r != 0 ? r : a.compareTo(b);
}
