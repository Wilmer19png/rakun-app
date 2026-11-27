/// 07 · Documentos: una fila de `documents` (fase3.sql de la web) y las listas y
/// utilidades de content.js / admin-documentos.js (con prueba de paridad).
library;

import 'dart:math' as math;

/// Carpetas (DOC_CATS de content.js), en el mismo orden.
const carpetas = <String, String>{
  'estrategia': 'Estrategias',
  'contrato': 'Contratos',
  'recibo': 'Recibos de pago',
  'guion': 'Guiones',
  'brief': 'Briefs',
  'entregable': 'Entregables',
  'reporte': 'Reportes',
  'material': 'Material del cliente',
};

/// Estados (DOC_STATUS de content.js), en el mismo orden.
const estadosDocumento = <String, String>{
  'por_firmar': 'Por firmar',
  'firmado': 'Firmado',
  'pagado': 'Pagado',
  'por_aprobar': 'Por aprobar',
  'aprobado': 'Aprobado',
  'entregado': 'Entregado',
  'recibido': 'Recibido',
};

/// MAX_FILE de content.js (y el límite del bucket `documentos`): 25 MB.
const maxDocumento = 25 * 1024 * 1024;

/// Orden de la lista (SORTS de admin-documentos.js).
enum OrdenDocs {
  recientes('Más recientes'),
  antiguos('Más antiguos'),
  nombre('Nombre A–Z');

  const OrdenDocs(this.etiqueta);
  final String etiqueta;
}

class Documento {
  const Documento({
    required this.id,
    required this.creado,
    required this.clienteId,
    required this.carpeta,
    required this.titulo,
    required this.esArchivo,
    required this.visible,
    this.proyectoId,
    this.estado,
    this.url,
    this.ruta,
    this.nombreArchivo,
    this.peso,
    this.subioId,
  });

  factory Documento.desdeFila(Map<String, dynamic> f) => Documento(
        id: f['id'] as String,
        creado: DateTime.parse(f['created_at'] as String).toLocal(),
        clienteId: f['client_id'] as String,
        proyectoId: f['project_id'] as String?,
        carpeta: (f['category'] as String?) ?? '',
        titulo: (f['title'] as String?) ?? '',
        esArchivo: f['kind'] == 'file',
        estado: f['status'] as String?,
        visible: f['visible'] == true,
        url: f['url'] as String?,
        ruta: f['storage_path'] as String?,
        nombreArchivo: f['file_name'] as String?,
        peso: (f['file_size'] as num?)?.toInt(),
        subioId: f['uploaded_by'] as String?,
      );

  final String id, clienteId, carpeta, titulo;
  final DateTime creado; // hora local (Colombia)
  final String? proyectoId, estado, url, ruta, nombreArchivo, subioId;
  final bool esArchivo, visible;
  final int? peso;

  /// La etiqueta de tipo de la web: extensión en mayúsculas (máx. 4) o LINK.
  String get tipo => tipoDocumento(esArchivo: esArchivo, nombreArchivo: nombreArchivo);

  /// "2026-11": el mes para agrupar y filtrar, con la fecha de Colombia (la misma que se muestra).
  String get mes => claveMes(creado);

  Documento copiar({String? estado, bool quitarEstado = false, bool? visible}) => Documento(
        id: id,
        creado: creado,
        clienteId: clienteId,
        proyectoId: proyectoId,
        carpeta: carpeta,
        titulo: titulo,
        esArchivo: esArchivo,
        estado: quitarEstado ? null : (estado ?? this.estado),
        visible: visible ?? this.visible,
        url: url,
        ruta: ruta,
        nombreArchivo: nombreArchivo,
        peso: peso,
        subioId: subioId,
      );
}

String claveMes(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

const _mesesLargos = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

/// monthName: "2026-11" → "Noviembre 2026" (sin "de", como el diseño aprobado).
String nombreMes(String clave) {
  final p = clave.split('-');
  final m = int.tryParse(p.length > 1 ? p[1] : '') ?? 0;
  if (m < 1 || m > 12) return clave;
  final n = _mesesLargos[m - 1];
  return '${n[0].toUpperCase()}${n.substring(1)} ${p[0]}';
}

/// `d.kind === 'file' ? ext.toUpperCase().slice(0, 4) || 'ARCH' : 'LINK'`.
String tipoDocumento({required bool esArchivo, String? nombreArchivo}) {
  if (!esArchivo) return 'LINK';
  final ext = (nombreArchivo ?? '').split('.').last.toUpperCase();
  final corto = ext.length > 4 ? ext.substring(0, 4) : ext;
  return corto.isEmpty ? 'ARCH' : corto;
}

/// safeFileName de content.js: sin tildes ni espacios, solo [a-zA-Z0-9._-], guiones sin repetir, últimos 80.
String nombreSeguro(String? n) {
  var s = (n == null || n.isEmpty) ? 'archivo' : n;
  s = _sinTildes(s);
  s = s.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-').replaceAll(RegExp('-+'), '-');
  return s.length > 80 ? s.substring(s.length - 80) : s;
}

// NFD + quitar las marcas (U+0300–U+036F), como `normalize('NFD').replace(/[̀-ͯ]/g, '')`
// para las letras latinas con tilde; lo demás (emojis, ñ sin tilde…) lo limpia el reemplazo siguiente.
String _sinTildes(String s) {
  const de = 'ÁÀÂÄÃÅáàâäãåÉÈÊËéèêëÍÌÎÏíìîïÓÒÔÖÕóòôöõÚÙÛÜúùûüÑñÇçÝýÿ';
  const a = 'AAAAAAaaaaaaEEEEeeeeIIIIiiiiOOOOOoooooUUUUuuuuNnCcYyy';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = de.indexOf(ch);
    if (i >= 0) {
      b.write(a[i]);
    } else if (r < 0x300 || r > 0x36f) {
      b.write(ch);
    }
  }
  return b.toString();
}

/// fileSize de content.js: "830 KB" o "2.4 MB" (la web usa punto: se copia igual).
String pesoDocumento(int? b) {
  if (b == null || b == 0) return '';
  if (b < 1024 * 1024) return '${math.max(1, _redondeoJs(b / 1024))} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}

// Math.round de JS: .5 sube (Dart round() aleja del cero, igual para positivos).
int _redondeoJs(double v) => (v + .5).floor();

/// Filtra y ordena como viewDocuments: cliente y carpeta; luego mes; luego el orden elegido.
List<Documento> filtrarDocumentos(
  List<Documento> docs, {
  String? cliente,
  String? carpeta,
  String? mes,
  OrdenDocs orden = OrdenDocs.recientes,
  String q = '',
}) {
  final t = q.trim().toLowerCase();
  final lista = docs
      .where((d) =>
          (cliente == null || d.clienteId == cliente) &&
          (carpeta == null || d.carpeta == carpeta) &&
          (mes == null || d.mes == mes) &&
          (t.isEmpty || d.titulo.toLowerCase().contains(t) || (d.nombreArchivo ?? '').toLowerCase().contains(t)))
      .toList();
  lista.sort((a, b) => switch (orden) {
        OrdenDocs.nombre => _comparar(a.titulo, b.titulo),
        OrdenDocs.antiguos => a.creado.compareTo(b.creado),
        OrdenDocs.recientes => b.creado.compareTo(a.creado),
      });
  return lista;
}

// localeCompare(…, 'es') para títulos: sin distinguir mayúsculas ni tildes.
int _comparar(String a, String b) {
  final r = _sinTildes(a).toLowerCase().compareTo(_sinTildes(b).toLowerCase());
  return r != 0 ? r : a.compareTo(b);
}

/// Error del formulario «Subir documento» (los mismos textos de la web), o null si está listo.
String? errorSubida({required String titulo, required bool esArchivo, String? enlace, int? peso}) {
  if (titulo.trim().isEmpty) return 'Ponle un nombre al documento.';
  if (!esArchivo) return (enlace ?? '').isEmpty ? 'Pega un link válido (https://…).' : null;
  if (peso == null) return 'Elige un archivo.';
  if (peso > maxDocumento) return 'El archivo pesa más de 25 MB. Súbelo a Drive y guárdalo como link.';
  return null;
}
