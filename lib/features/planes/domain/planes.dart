/// 09 · Planes y precios en la app (lo aprobado para P3): Recibo en consulta, Inicio (prender/apagar
/// testimonios) y 🔒 Tarifas y pagos (solo admin, app/admin-pagos.js). El catálogo y las piezas siguen en la web.
library;

import '../../../core/datos/catalogo_web.dart';
import '../../cotizaciones/domain/js.dart';

/// data-kind="pct": número entre 0 y 100 (acepta coma decimal).
double leerPct(String v) {
  final n = double.tryParse(v.trim().replaceFirst(',', '.'));
  if (n == null || n.isNaN) return 0;
  return n < 0 ? 0 : (n > 100 ? 100 : n);
}

/// toPrice: solo dígitos (con $, puntos o espacios) → número; si no, el texto tal cual.
Object leerPrecio(String v) => RegExp(r'^[\s$]*[\d.\s]+$').hasMatch(v) && RegExp(r'\d').hasMatch(v) ? int.parse(v.replaceAll(RegExp(r'\D'), '')) : v.trim();

/// setPath: copia con el valor puesto en la ruta «a.b.c» (crea lo que falte).
Map<String, dynamic> conValor(Map<String, dynamic> obj, String ruta, Object? valor) {
  final copia = clonar(obj);
  final ks = ruta.split('.');
  var o = copia;
  for (final k in ks.take(ks.length - 1)) {
    o[k] = Map<String, dynamic>.from((o[k] as Map?) ?? const {});
    o = o[k] as Map<String, dynamic>;
  }
  o[ks.last] = valor;
  return copia;
}

/// Lo que se ve en el campo: 8 → «8», 7.5 → «7,5».
String textoPct(Object? v) => v == null ? '' : '${limpio(n0(v))}'.replaceFirst('.', ',');

/// ROLES de pagos.js.
const rolesPago = [
  ('venta', 'Venta · cerrar al cliente'),
  ('operacion', 'Operación · campañas, publicación, reporte'),
  ('edicion', 'Edición'),
  ('camara', 'Grabación'),
  ('diseno', 'Diseño · guiones, carruseles, parrilla'),
];

/// Los videos del editor (pagos por pieza).
const videosEditor = [('agil', 'Ágil'), ('pro', 'Pro'), ('premium', 'Premium'), ('horizontal', 'Horizontal (dentro de Impacto)'), ('recorte', 'Recorte vertical (dentro de Impacto)')];

/// El recibo publicado encima del de fábrica (BASE_RECIBO).
Map<String, dynamic> reciboDe(Object? guardado) => {...Map<String, dynamic>.from(catalogoWeb['BASE_RECIBO'] as Map), ...((guardado as Map?)?.cast<String, dynamic>() ?? const {})};

const cobroBase = {'llave': '', 'nequi': '', 'nequiName': '', 'banco': 'Bancolombia', 'bancoTipo': 'Ahorros', 'bancoNum': '', 'bancoName': '', 'bancoDoc': ''};

/// Los métodos de pago con datos (los vacíos no salen), como en el recibo.
List<(String, String)> metodosCobro(Map c) => [
      if (jsVerdad(c['llave'])) ('Llave Bre-B', '${c['llave']}'),
      if (jsVerdad(c['nequi'])) ('Nequi', [c['nequi'], if (jsVerdad(c['nequiName'])) c['nequiName']].join(' · ')),
      if (jsVerdad(c['bancoNum']))
        ('${c['banco'] ?? 'Banco'} · ${c['bancoTipo'] ?? ''}', [c['bancoNum'], if (jsVerdad(c['bancoName'])) c['bancoName'], if (jsVerdad(c['bancoDoc'])) c['bancoDoc']].join(' · ')),
    ];

/// «Lo que dicen» se ve salvo que esté apagado (d.testimonios !== false).
bool testimoniosVisibles(Object? sitio) => (sitio as Map?)?['testimonios'] != false;
