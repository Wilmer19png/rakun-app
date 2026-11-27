/// 11 · Métricas: qué significa cada métrica, cómo se calcula y su semáforo (app/metas.js de la web).
/// Los rangos los cambia el admin en el glosario y se guardan en app_settings 'metas'. Con paridad.
library;

import '../../cotizaciones/domain/js.dart';

/// `n.toLocaleString('es-CO', { maximumFractionDigits: dec })`: miles con punto, decimales con coma.
String esCO(num n, {int dec = 0}) {
  final v = dec == 0 ? jsRound(n) : n.toDouble();
  final neg = v < 0 || (v == 0 && v.isNegative);
  final partes = v.abs().toStringAsFixed(dec).split('.');
  final ent = partes[0];
  final fra = partes.length > 1 ? partes[1].replaceFirst(RegExp(r'0+$'), '') : '';
  final b = StringBuffer();
  for (var i = 0; i < ent.length; i++) {
    if (i > 0 && (ent.length - i) % 3 == 0) b.write('.');
    b.write(ent[i]);
  }
  return '${neg ? '-' : ''}$b${fra.isEmpty ? '' : ',$fra'}';
}

/// cop de metas.js: `$` + Math.round(n).toLocaleString('es-CO').
String copM(num n) => '\$${esCO(jsRound(n))}';
String pcM(num n) => '${esCO(n, dec: 1)} %';
String decM(num n) => esCO(n, dec: 1);

enum Dir { high, low }

class Metrica {
  Metrica({
    required this.nombre,
    required this.largo,
    required this.como,
    required this.dir,
    required this.good,
    required this.bad,
    required this.fmt,
    this.desde,
    required this.que,
    required this.tips,
  });
  final String nombre, largo, como, que;
  final Dir dir;
  double good, bad; // los cambia el admin
  final String Function(num) fmt;
  final double? desde;
  final Map<String, String> tips; // ok | mid | bad

  void reiniciar(double g, double b) => (good = g, bad = b);
}

/// METRICS (en el mismo orden). Se crea una copia nueva por vista para aplicar los rangos guardados.
Map<String, Metrica> metricasBase() => {
  'cpm': Metrica(
    nombre: 'CPM',
    largo: 'CPM · costo por mil',
    como: 'gasto ÷ impresiones × 1.000',
    dir: Dir.low,
    good: 4500,
    bad: 6000,
    fmt: copM,
    desde: 2500,
    que: 'Lo que pagas para que tu anuncio aparezca 1.000 veces. Mide qué tan caro está el público al que le llegas.',
    tips: {
      'ok': 'El público te está saliendo a buen precio.',
      'mid': 'Un poco caro: prueba un público más amplio o cambia el creativo.',
      'bad': 'Muy caro: el público es pequeño o muy disputado. Amplíalo o cambia la ubicación.',
    },
  ),
  'hook': Metrica(
    nombre: 'Gancho',
    largo: 'Gancho · reproducciones de 3 s',
    como: 'reproducciones de 3 s ÷ impresiones',
    dir: Dir.high,
    good: 25,
    bad: 15,
    fmt: pcM,
    que: 'De cada 100 veces que el anuncio salió en pantalla, cuántas la persona se quedó al menos 3 segundos. Mide si el inicio del video frena el scroll.',
    tips: {
      'ok': 'El inicio frena el scroll: el gancho funciona.',
      'mid': 'Prueba un inicio más fuerte: pregunta, texto grande o movimiento en el primer segundo.',
      'bad': 'Casi nadie se detiene: cambia los primeros 3 segundos del video.',
    },
  ),
  'hold': Metrica(
    nombre: 'Retención',
    largo: 'Retención · ThruPlay',
    como: 'ThruPlay ÷ reproducciones de 3 s',
    dir: Dir.high,
    good: 15,
    bad: 8,
    fmt: pcM,
    que: 'De los que engancharon, cuántos vieron el video hasta el final (o al menos 15 segundos). Mide si el video sostiene la atención.',
    tips: {
      'ok': 'El video sostiene la atención hasta el final.',
      'mid': 'Se van a la mitad: acorta el video o sube el ritmo después del gancho.',
      'bad': 'Se van rápido: el video es largo o lento después del inicio.',
    },
  ),
  'ctr': Metrica(
    nombre: 'CTR',
    largo: 'CTR · enlace',
    como: 'clics en el enlace ÷ impresiones',
    dir: Dir.high,
    good: 1.5,
    bad: 0.8,
    fmt: pcM,
    que: 'De cada 100 personas que vieron el anuncio, cuántas dieron clic para ir a tu web. Un 2 % son 2 de cada 100.',
    tips: {
      'ok': 'El anuncio convence de dar clic.',
      'mid': 'Haz más claro el llamado a la acción y lo que gana la persona al dar clic.',
      'bad': 'Casi nadie da clic: el mensaje o la oferta no conectan con ese público.',
    },
  ),
  'cpc': Metrica(
    nombre: 'CPC',
    largo: 'CPC · enlace',
    como: 'gasto ÷ clics en el enlace',
    dir: Dir.low,
    good: 300,
    bad: 600,
    fmt: copM,
    que: 'Lo que te cuesta cada clic que lleva a alguien a tu web.',
    tips: {
      'ok': 'Cada clic sale barato.',
      'mid': 'Sube el CTR o baja el CPM para que el clic salga más barato.',
      'bad': 'El clic está caro: casi siempre es CTR bajo o público caro.',
    },
  ),
  'conv': Metrica(
    nombre: 'Leads ÷ visitas',
    largo: 'Leads ÷ visitas a la página',
    como: 'formularios enviados ÷ personas que llegaron',
    dir: Dir.high,
    good: 5,
    bad: 2,
    fmt: pcM,
    que: 'Lead: una persona que llenó y envió el formulario «Quiero este plan». Dividido entre las que llegaron a la web: qué tanto convence la página.',
    tips: {
      'ok': 'La página convence: la gente llena el formulario.',
      'mid': 'Revisa que la página diga lo mismo que el anuncio y que el formulario sea corto.',
      'bad': 'Llegan pero no escriben: la página no cumple lo que promete el anuncio.',
    },
  ),
  'cpl': Metrica(
    nombre: 'Costo por lead',
    largo: 'Costo por lead',
    como: 'gasto ÷ formularios enviados',
    dir: Dir.low,
    good: 15000,
    bad: 30000,
    fmt: copM,
    que: 'Todo lo que gastaste dividido entre los leads que llegaron: lo que te cuesta cada contacto.',
    tips: {
      'ok': 'Cada contacto sale a buen precio.',
      'mid': 'Mira cuál de los pasos (gancho, CTR o la página) está en amarillo o rosado.',
      'bad': 'Cada contacto sale caro: revisa el paso que está en rosado.',
    },
  ),
  'freq': Metrica(
    nombre: 'Frecuencia',
    largo: 'Frecuencia',
    como: 'impresiones ÷ alcance',
    dir: Dir.low,
    good: 2,
    bad: 3,
    fmt: decM,
    que: 'Cuántas veces, en promedio, vio el anuncio cada persona. Si pasa de 3, la gente se aburre y los costos suben.',
    tips: {
      'ok': 'La gente no se ha cansado del anuncio.',
      'mid': 'Prepara un creativo nuevo para cuando pase de 3.',
      'bad': 'La gente ya se cansó: cambia el creativo o amplía el público.',
    },
  ),
};

/// Solo en el glosario (no tienen semáforo).
const extrasGlosario = [
  ('Impresión', 'Cada vez que tu anuncio aparece en la pantalla de alguien. Si la misma persona lo ve 2 veces, son 2 impresiones.'),
  ('Alcance', 'Cuántas personas distintas vieron el anuncio al menos una vez.'),
  (
    'Visitas a la página',
    'Cuántos de los que dieron clic alcanzaron a cargar la web. Si bajan mucho frente a los clics, la página carga lento y la gente se va antes.',
  ),
];

/// applyRanges: los rangos que guardó el admin encima de los de fábrica.
void aplicarRangos(Map<String, Metrica> m, Object? guardado) {
  if (guardado is! Map) return;
  for (final e in guardado.entries) {
    final x = m[e.key];
    final r = e.value;
    if (x == null || r is! Map) continue;
    if (r['good'] is num && (r['good'] as num).isFinite) x.good = (r['good'] as num).toDouble();
    if (r['bad'] is num && (r['bad'] as num).isFinite) x.bad = (r['bad'] as num).toDouble();
  }
}

/// compute: el valor de cada métrica a partir de los totales de un anuncio (o de todos). null = sin datos.
Map<String, double?> calcular(Map t) {
  final has = t['spend'] != null;
  final imp = n0(t['impressions']), v3 = n0(t['video_3s']);
  final lc0 = n0(t['link_clicks']);
  final lc = lc0 != 0 ? lc0 : n0(t['clicks']);
  final spend = n0(t['spend']);
  return {
    'cpm': has && imp != 0 ? spend / imp * 1000 : null,
    'hook': has && imp != 0 && v3 != 0 ? v3 / imp * 100 : null,
    'hold': has && v3 != 0 && t['thruplay'] != null ? n0(t['thruplay']) / v3 * 100 : null,
    'ctr': has && imp != 0 ? lc / imp * 100 : null,
    'cpc': has && lc != 0 ? spend / lc : null,
    'conv': n0(t['visitors']) != 0 ? n0(t['leads']) / n0(t['visitors']) * 100 : null,
    'cpl': has && n0(t['leads']) != 0 ? spend / n0(t['leads']) : null,
    'freq': has && n0(t['reach']) != 0 ? imp / n0(t['reach']) : null,
  };
}

/// status: 'ok' | 'mid' | 'bad', o null sin dato.
String? semaforo(Map<String, Metrica> m, String k, double? v) {
  final x = m[k]!;
  if (v == null || !v.isFinite) return null;
  if (x.dir == Dir.high)
    return v >= x.good
        ? 'ok'
        : v < x.bad
        ? 'bad'
        : 'mid';
  return v <= x.good
      ? 'ok'
      : v > x.bad
      ? 'bad'
      : 'mid';
}

const nombreSemaforo = {'ok': 'Bien', 'mid': 'En medio', 'bad': 'Alerta'};

/// val: el valor con su formato, o «—».
String valor(Map<String, Metrica> m, String k, double? v) => v == null || !v.isFinite ? '—' : m[k]!.fmt(v);

/// rangeText: «Bien …» y «Alerta …» para el glosario y la explicación.
({String ok, String bad}) textoRangos(Metrica x) => x.dir == Dir.high
    ? (ok: '${x.fmt(x.good)} o más', bad: 'menos de ${x.fmt(x.bad)}')
    : (ok: x.desde != null ? '${x.fmt(x.desde!)}–${x.fmt(x.good)}' : 'hasta ${x.fmt(x.good)}', bad: 'más de ${x.fmt(x.bad)}');
