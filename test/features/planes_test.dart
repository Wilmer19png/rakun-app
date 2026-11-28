import 'package:app/features/planes/domain/planes.dart';
import 'package:flutter_test/flutter_test.dart';

/// 09 · Planes y precios: lectura de % y montos (admin-planes.js), setPath, recibo y testimonios.
void main() {
  test('% entre 0 y 100 con coma decimal; montos con puntos', () {
    expect(leerPct('7,5'), 7.5);
    expect(leerPct('150'), 100);
    expect(leerPct('-3'), 0);
    expect(leerPct('abc'), 0);
    expect(leerPrecio(r'$25.000'), 25000);
    expect(leerPrecio('25 mil'), '25 mil');
    expect(textoPct(7.5), '7,5');
    expect(textoPct(8), '8');
  });

  test('setPath crea lo que falta y no toca el original', () {
    final a = <String, dynamic>{'manager': {'gestion': {'Ritmo': {'venta': 8}}}};
    final b = conValor(a, 'manager.gestion.Ritmo.venta', 9.0);
    expect(((a['manager'] as Map)['gestion'] as Map)['Ritmo'], {'venta': 8});
    expect(((b['manager'] as Map)['gestion'] as Map)['Ritmo'], {'venta': 9.0});
    expect((conValor(a, 'cover.venta', 'x')['cover'] as Map)['venta'], 'x');
  });

  test('recibo de fábrica + publicado, métodos con datos y testimonios', () {
    expect(reciboDe({'nit': '123'})['legal'], 'RAKÜN Visual Design');
    expect(reciboDe({'nit': '123'})['nit'], '123');
    expect(metodosCobro({...cobroBase, 'nequi': '300', 'nequiName': 'W'}), [('Nequi', '300 · W')]);
    expect(metodosCobro(cobroBase), isEmpty);
    expect(testimoniosVisibles(null), true);
    expect(testimoniosVisibles({'testimonios': false}), false);
  });
}
