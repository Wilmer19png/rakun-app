/// Pequeñas equivalencias de JavaScript para portar las cuentas de la web sin cambiar ni un peso.
/// Las cotizaciones guardan sus bloques como JSON libre: se trabajan como mapas, igual que en la web.
library;

import 'dart:convert';

/// `Number(v)` de JavaScript (NaN → null).
double? jsNumber(Object? v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  if (v is bool) return v ? 1 : 0;
  final s = v.toString().trim();
  if (s.isEmpty) return 0;
  final hex = RegExp(r'^0[xX][0-9a-fA-F]+$');
  if (hex.hasMatch(s)) return int.parse(s.substring(2), radix: 16).toDouble();
  if (!RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$|^[+-]?Infinity$').hasMatch(s)) return null;
  return double.parse(s.replaceAll('Infinity', 'infinity').replaceFirst('+', ''));
}

/// `Number(v) || 0`.
double n0(Object? v) {
  final x = jsNumber(v);
  return x == null || x.isNaN ? 0 : x;
}

/// `Number.isFinite(Number(v)) ? Number(v) : 0` (num de quote-calc.js).
double nFinito(Object? v) {
  final x = jsNumber(v);
  return x == null || !x.isFinite ? 0 : x;
}

/// n de quote-sources.js: `typeof v === 'number' ? v : Number(String(v || '').replace(/\D/g, '')) || 0`.
double nDigitos(Object? v) {
  if (v is num) return v.toDouble();
  final s = (_falsy(v) ? '' : v.toString()).replaceAll(RegExp(r'\D'), '');
  return n0(s);
}

/// num de pagos.js: `typeof v === 'number' ? v : Number(String(v ?? '').replace(/[^\d.]/g, '')) || 0`.
double nPagos(Object? v) {
  if (v is num) return v.toDouble();
  return n0((v ?? '').toString().replaceAll(RegExp(r'[^\d.]'), ''));
}

bool _falsy(Object? v) => v == null || v == false || v == 0 || v == '' || (v is double && v.isNaN);

/// Lo que JavaScript considera verdadero.
bool jsVerdad(Object? v) => !_falsy(v);

/// `Math.round`: la mitad sube (hacia +∞).
double jsRound(num x) => (x + .5).floorToDouble();

/// `r100` de pagos.js: a la centena.
double r100(Object? v) => jsRound(n0(v) / 100) * 100;

/// Copia profunda (JSON.parse(JSON.stringify(o))).
T clonar<T>(T o) => jsonDecode(jsonEncode(o)) as T;

/// Lista de mapas de un valor JSON (o vacía).
List<Map<String, dynamic>> mapas(Object? v) => [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

/// Un número entero cuando no tiene decimales (para guardar y comparar como lo haría JSON).
num limpio(double v) => v == v.truncateToDouble() && v.abs() < 9e15 ? v.toInt() : v;
