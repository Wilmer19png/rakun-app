/// Las cuentas de una cotización: app/quote-calc.js de la web (rama fase-19, con el descuento que sigue
/// todos los meses en proporción). Con prueba de paridad contra el original.
library;

import 'js.dart';

const iva = 0.19;
const nombreMundo = {'marca': 'Redes', 'web': 'Página web', 'produccion': 'Producción audiovisual'};
const cobroMundo = {'marca': 'Mensual', 'web': 'Un solo pago', 'produccion': 'Por proyecto'};

/// lineTotal: `Math.round(qty × price)`.
double totalLinea(Map l) => jsRound(nFinito(l['qty']) * nFinito(l['price']));

/// blockTotal.
double totalBloque(Map b) => mapas(b['lines']).fold(0.0, (s, l) => s + totalLinea(l));

/// Precio mensual de los planes de un bloque (sin descuento).
double precioPlanes(Map b) => mapas(b['lines']).where((l) => l['source'] == 'plan').fold(0.0, (t, l) => t + nFinito(l['price']));

double _suma(Map q) => mapas(q['blocks']).fold(0.0, (s, b) => s + totalBloque(b));

/// payShare: qué parte se paga tras el descuento (1 = sin descuento).
double partePagada(Map q) {
  final sum = _suma(q);
  if (sum == 0) return 1;
  final d = nFinito(q['discount']);
  return (sum - (d < sum ? d : sum)) / sum;
}

/// blockMonthly: lo que cobra cada mes un bloque de Redes desde el mes 2.
double mensualBloque(Map q, Map b) => jsRound(precioPlanes(b) * partePagada(q));

/// monthly: lo que se sigue cobrando cada mes en Redes desde el mes 2.
double mensual(Map q) => jsRound(mapas(q['blocks']).where((b) => b['world'] == 'marca').fold(0.0, (s, b) => s + precioPlanes(b)) * partePagada(q));

class Cuota {
  const Cuota(this.pct, this.monto);
  final double pct, monto;
}

class Totales {
  const Totales({required this.suma, required this.descuento, required this.base, required this.iva, required this.total, required this.cuotas, required this.mensual});
  final double suma, descuento, base, iva, total, mensual;
  final List<Cuota> cuotas;

  Map<String, Object> aJson() => {
        'sum': limpio(suma),
        'discount': limpio(descuento),
        'base': limpio(base),
        'iva': limpio(iva),
        'total': limpio(total),
        'parts': [for (final c in cuotas) {'pct': limpio(c.pct), 'amount': limpio(c.monto)}],
        'monthly': limpio(mensual),
      };
}

/// totals: suma, descuento (tope = suma), base, IVA 19 % redondeado, total, cuotas (la última se lleva el resto).
Totales totales(Map q) {
  final sum = _suma(q);
  final d0 = nFinito(q['discount']);
  final discount = d0 < sum ? d0 : sum;
  final base = sum - discount;
  final ivaV = jsVerdad(q['iva']) ? jsRound(base * iva) : 0.0;
  final total = base + ivaV;
  final crudo = q['split'] as List?;
  final split = (crudo != null && crudo.isNotEmpty ? crudo : const [50, 50]).map(nFinito).toList();
  var left = total;
  final cuotas = <Cuota>[];
  for (var i = 0; i < split.length; i++) {
    final amount = i == split.length - 1 ? left : jsRound(total * split[i] / 100);
    left -= amount;
    cuotas.add(Cuota(split[i], amount));
  }
  return Totales(suma: sum, descuento: discount, base: base, iva: ivaV, total: total, cuotas: cuotas, mensual: mensual(q));
}

/// partLabel: nombre de cada cuota según su lugar.
String nombreCuota(int i, int n) => i == 0 ? 'Anticipo · al aceptar' : i == n - 1 ? 'Saldo · al entregar' : 'Cuota ${i + 1} · a mitad del proyecto';

DateTime _desde(Map q) => DateTime.parse((q['sent_at'] ?? q['created_at']) as String);

/// validUntil: enviada (o creada) + días de validez.
DateTime validaHasta(Map q) => _desde(q).add(Duration(days: nFinito(q['valid_days']).toInt()));

/// expired: solo cuenta mientras está enviada.
bool vencida(Map q, {DateTime? ahora}) {
  if (q['status'] != 'enviada') return false;
  return validaHasta(q).isBefore(ahora ?? DateTime.now());
}

/// Lo que falta de la cuota que sigue (payQuote): (monto, nombre corto).
(double, String) siguienteCuota(Totales t, double pagado) {
  var acc = 0.0;
  for (var i = 0; i < t.cuotas.length; i++) {
    acc += t.cuotas[i].monto;
    if (acc > pagado) return (acc - pagado, nombreCuota(i, t.cuotas.length).split(' · ').first);
  }
  return (t.total - pagado, 'Lo que falta');
}
