/// 08 · Nuestro trabajo (app/admin-trabajo.js de la web), versión simplificada aprobada en Fase 2:
/// en la app se editan textos, la portada y dónde aparece; videos, galerías y el PDF del manual siguen en la web.
library;

import '../../cotizaciones/domain/js.dart';

const bucketTrabajo = 'trabajo';

/// KINDS: (clave, nombre, ayuda).
const tiposTrabajo = [
  ('video', 'Video horizontal', 'Videoclip, documental, comercial…'),
  ('reel', 'Reel vertical', 'Hasta 3 videos verticales del mismo cliente.'),
  ('identidad', 'Identidad', 'Sube el PDF del manual y se arma la página.'),
  ('web', 'Página web', 'Video de presentación y enlace del sitio.'),
];
String nombreTipoTrabajo(Object? k) => tiposTrabajo.firstWhere((t) => t.$1 == k, orElse: () => ('', '$k', '')).$2;

const categoriasVideo = [
  ('videoclip', 'Videoclip'),
  ('corto', 'Cortometraje'),
  ('documental', 'Documental'),
  ('magazine', 'Magazine'),
  ('podcast', 'Podcast'),
  ('comercial', 'Comercial'),
  ('otro', 'Otro'),
];
String? nombreCategoria(Object? k) => categoriasVideo.where((c) => c.$1 == k).firstOrNull?.$2;

/// DID: lo que hicimos.
const queHicimos = ['Dirección', 'Guion', 'Foto', 'Cámara', 'Sonido', 'Arte', 'Post', 'Color', 'Estrategia', 'Edición', 'Concepto', 'Logo', 'Manual', 'Diseño UI', 'Desarrollo'];

const maxDestacados = 4;

/// slugify de la web: sin tildes, minúsculas, guiones, máx. 70.
String slugify(String t) {
  const de = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
  const a = 'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';
  final b = StringBuffer();
  for (final ch in t.split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : a[i]);
  }
  var s = b.toString().toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  if (s.length > 70) s = s.substring(0, 70);
  return s.isEmpty ? 'proyecto' : s;
}

/// La dirección libre: el título sin tildes; si ya existe, con un número (-2, -3…).
String slugLibre(String base, Iterable<String> usados) {
  final u = usados.toSet();
  var slug = base;
  var n = 2;
  while (u.contains(slug)) {
    slug = '$base-$n';
    n += 1;
  }
  return slug;
}

/// pathOf: la ruta dentro de la carpeta «trabajo» a partir de la URL pública (null si es de otro lado).
String? rutaDe(Object? url) {
  final s = '${url ?? ''}';
  const marca = '/object/public/$bucketTrabajo/';
  final i = s.indexOf(marca);
  return i < 0 ? null : Uri.decodeComponent(s.substring(i + marca.length));
}

/// Todos los archivos de un proyecto (para borrarlos con él), como en la web.
List<String> archivosDe(Map w) => [
      for (final u in [
        w['cover_url'], w['frag_url'], w['frag_v_url'], w['frag2_url'], w['frag3_url'], w['pdf_url'],
        ...((w['pages'] as List?) ?? const []),
        for (final p in mapas(w['pieces'])) p['url'],
        for (final p in mapas(w['bts'])) p['url'],
      ])
        if (rutaDe(u) != null) rutaDe(u)!,
    ];

/// put: nombre limpio y prefijo de tiempo en base 36.
String rutaSubida(String carpeta, String nombre, {required int ms}) {
  final limpio = slugify(nombre.replaceAll(RegExp(r'\.[^.]*$'), ''));
  final ext = RegExp(r'\.([A-Za-z0-9]+)$').firstMatch(nombre)?.group(1)?.toLowerCase() ?? 'webp';
  var n = '$limpio.$ext';
  if (n.length > 60) n = n.substring(n.length - 60);
  return '$carpeta/${ms.toRadixString(36)}-$n';
}

/// thumbOf: la portada (las de assets/ son de la página) o la miniatura de YouTube.
String? miniatura(Map w, {String web = ''}) {
  final c = '${w['cover_url'] ?? ''}';
  if (c.startsWith('assets/')) return '$web/$c';
  if (c.startsWith('http')) return c;
  if (jsVerdad(w['youtube_id'])) return 'https://i.ytimg.com/vi/${w['youtube_id']}/hqdefault.jpg';
  return null;
}

/// «Cliente · 2025 · Videoclip»
String subtituloTrabajo(Map w) =>
    [if (jsVerdad(w['client'])) '${w['client']}', if (jsVerdad(w['year'])) '${w['year']}', if (w['kind'] == 'video' && nombreCategoria(w['category']) != null) nombreCategoria(w['category'])!].join(' · ');

int destacados(List<Map> ws) => ws.where((w) => w['kind'] == 'video' && w['featured'] == true && w['status'] == 'publicado').length;

/// data-move: intercambia con el vecino y devuelve los cambios de `sort` (id → nuevo sort) que hay que guardar.
Map<String, int> reordenar(List<Map> ws, int i, int paso) {
  final j = i + paso;
  if (j < 0 || j >= ws.length) return const {};
  final orden = List<Map>.of(ws);
  final t = orden[i];
  orden[i] = orden[j];
  orden[j] = t;
  return {
    for (var k = 0; k < orden.length; k++)
      if (n0(orden[k]['sort']).toInt() != k + 1 || orden[k]['sort'] == null) '${orden[k]['id']}': k + 1,
  };
}

/// safeUrl de util.js: solo http(s).
String? urlSegura(Object? v) {
  final s = '${v ?? ''}'.trim();
  final u = Uri.tryParse(s);
  return u != null && (u.scheme == 'http' || u.scheme == 'https') && u.host.isNotEmpty ? s : null;
}

/// Las validaciones del guardado de la web (null = todo bien).
String? errorAlGuardar(Map w) {
  if ('${w['title'] ?? ''}'.trim().isEmpty) return 'Ponle un título al proyecto.';
  if (w['kind'] == 'web' && w['status'] == 'publicado' && urlSegura(w['site_url']) == null) {
    return 'Para publicar una página web falta el enlace del sitio (con https://).';
  }
  if (w['kind'] == 'reel' && w['status'] == 'publicado' && ((w['reels'] as List?) ?? const []).isEmpty) {
    return 'Agrega al menos un reel para publicarlo (los reels se suben desde la web).';
  }
  return null;
}

/// Lo que guarda la app (solo lo que edita: lo demás —videos, galerías, manual— queda como estaba).
Map<String, Object?> filaTrabajo(Map w) {
  String? t(Object? v) => '${v ?? ''}'.trim().isEmpty ? null : '${v ?? ''}'.trim();
  final k = w['kind'];
  return {
    'kind': k,
    'category': k == 'video' ? (w['category'] ?? 'videoclip') : k,
    'title': '${w['title']}'.trim(),
    'client': t(w['client']),
    'year': k == 'reel' ? null : (int.tryParse('${w['year'] ?? ''}')),
    'did': k == 'reel' ? null : t(w['did']),
    'summary': t(w['summary']),
    'description': t(w['description']),
    'exp_title': t(w['exp_title']),
    'exp_text': t(w['exp_text']),
    'quote': t(w['quote']),
    'quote_by': t(w['quote_by']),
    'cover_url': t(w['cover_url']),
    'site_url': urlSegura(w['site_url']),
    'status': w['status'] == 'publicado' ? 'publicado' : 'borrador',
    'featured': k == 'video' && w['featured'] == true,
    'in_videoteca': k == 'video' && w['in_videoteca'] == true,
  };
}
