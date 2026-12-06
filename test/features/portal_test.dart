import 'package:app/features/agenda/domain/agenda.dart';
import 'package:app/features/documentos/domain/documento.dart';
import 'package:app/features/parrillas/domain/pieza.dart';
import 'package:app/features/portal/domain/portal.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lógica del portal del cliente (portal.js → lib/features/portal/domain/portal.dart).
void main() {
  final ahora = DateTime(2026, 11, 9, 10);

  Pieza pieza(String id, String estado, DateTime cuando) =>
      Pieza(id: id, proyectoId: 'p', clienteId: 'c', publica: cuando, titulo: id, estado: estado);
  Grabacion grab(String id, DateTime cuando, {String estado = 'programada', String? respuesta}) =>
      Grabacion(id: id, clienteId: 'c', inicio: cuando, estado: estado, respuesta: respuesta);
  Reunion reu(String id, DateTime? cuando, {String estado = 'confirmada'}) => Reunion(id: id, clienteId: 'c', titulo: id, inicio: cuando, estado: estado);

  group('proyecto', () {
    ProyectoCliente p(String mundo, String? etapa) => ProyectoCliente.desdeFila({'id': 'x', 'name': 'X', 'world': mundo, 'stage': etapa, 'end_date': '2027-01-18'});

    test('etapa actual y su número (Redes · Guiones = 2 de 6)', () {
      final x = p('marca', 'Guiones');
      expect(x.indiceEtapa, 1);
      expect(x.etapas.length, 6);
      expect(x.etapaActual, 'Guiones');
    });
    test('etapa desconocida: la primera, como portal.js', () => expect(p('produccion', 'Otra').etapaActual, 'Preproducción'));
    test('entrega: fecha sin corrimiento de zona', () => expect(p('web', 'Brief').fin, DateTime(2027, 1, 18, 12)));
  });

  group('te toca', () {
    test('piezas por aprobar (la más próxima primero) y grabaciones sin confirmar', () {
      final t = teToca(
        piezas: [pieza('b', 'por_aprobar', DateTime(2026, 11, 20)), pieza('a', 'por_aprobar', DateTime(2026, 11, 11)), pieza('z', 'aprobada', DateTime(2026, 11, 5))],
        grabaciones: [
          grab('ya-confirmo', DateTime(2026, 11, 12), respuesta: 'confirmada'),
          grab('pasada', DateTime(2026, 11, 1)),
          grab('cancelada', DateTime(2026, 11, 14), estado: 'cancelada'),
          grab('falta', DateTime(2026, 11, 15)),
        ],
        ahora: ahora,
      );
      expect(t.porAprobar.map((p) => p.id), ['a', 'b']);
      expect(t.porConfirmar.map((g) => g.id), ['falta']);
      expect(t.total, 2);
    });
    test('nada pendiente', () => expect(teToca(piezas: const [], grabaciones: const [], ahora: ahora).nada, isTrue));
  });

  group('lo próximo', () {
    test('la próxima grabación programada y la próxima reunión confirmada, por fecha', () {
      final r = loProximo(
        grabaciones: [grab('g2', DateTime(2026, 11, 20)), grab('g1', DateTime(2026, 11, 15)), grab('vieja', DateTime(2026, 11, 1))],
        reuniones: [reu('pedida', null, estado: 'solicitada'), reu('r1', DateTime(2026, 11, 10, 15)), reu('cancelada', DateTime(2026, 11, 9, 12), estado: 'cancelada')],
        ahora: ahora,
      );
      expect(r.map((e) => e.id), ['r1', 'g1']);
    });
  });

  group('agenda', () {
    test('próximas juntas, pedidas aparte y anteriores', () {
      final a = agendaCliente(
        grabaciones: [grab('g-futura', DateTime(2026, 11, 15)), grab('g-pasada', DateTime(2026, 11, 2))],
        reuniones: [reu('pedida', null, estado: 'solicitada'), reu('r-futura', DateTime(2026, 11, 10)), reu('r-pasada', DateTime(2026, 11, 4), estado: 'realizada')],
        ahora: ahora,
      );
      expect(a.proximas.map((e) => e.id), ['r-futura', 'g-futura']);
      expect(a.pedidas.map((r) => r.id), ['pedida']);
      expect(a.anteriores.map((e) => e.id), ['r-pasada', 'g-pasada']);
    });
  });

  test('responder una grabación: solo programada y aún no empieza (respond_shoot)', () {
    expect(sePuedeResponder(grab('a', DateTime(2026, 11, 15)), ahora), isTrue);
    expect(sePuedeResponder(grab('b', DateTime(2026, 11, 1)), ahora), isFalse);
    expect(sePuedeResponder(grab('c', DateTime(2026, 11, 15), estado: 'cancelada'), ahora), isFalse);
  });

  test('revisar una pieza: por aprobar, cambios o aprobada (review_post)', () {
    expect(['por_aprobar', 'cambios', 'aprobada'].every(sePuedeRevisar), isTrue);
    expect(['borrador', 'lista', 'programada', 'publicada'].any(sePuedeRevisar), isFalse);
  });

  test('contadores de la parrilla', () {
    final n = contarParrilla([
      pieza('1', 'por_aprobar', ahora),
      pieza('2', 'aprobada', ahora),
      pieza('3', 'programada', ahora),
      pieza('4', 'publicada', ahora),
      pieza('5', 'cambios', ahora),
    ]);
    expect((n.porAprobar, n.aprobadas, n.publicadas, n.cambios), (1, 2, 1, 1));
  });

  group('nota de cambio', () {
    test('solo texto', () => expect(notaDeCambio({}, '  se ve oscuro '), 'se ve oscuro'));
    test('atajos en el orden de la hoja + texto', () => expect(notaDeCambio({'El logo', 'El texto'}, 'más grande'), 'El texto, el logo: más grande'));
    test('solo atajos', () => expect(notaDeCambio({'La música'}, ''), 'Cambiar: La música'));
    test('nada: vacío (la hoja pide escribir algo)', () => expect(notaDeCambio({}, '  '), isEmpty));
  });

  test('carpetas del cliente: Todo, las que tienen algo y siempre su material', () {
    Documento doc(String carpeta) => Documento(id: carpeta, creado: ahora, clienteId: 'c', carpeta: carpeta, titulo: carpeta, esArchivo: false, visible: true);
    final r = carpetasCliente([doc('contrato'), doc('guion'), doc('guion')]);
    expect(r.map((x) => (x.$1, x.$3)), [('', 3), ('contrato', 1), ('guion', 2), ('material', 0)]);
    expect(r.last.$2, 'Tu material');
  });

  test('iniciales de una persona del equipo', () {
    expect(const PersonaEquipo(id: '1', nombre: 'Mariana Hoyos').iniciales, 'MH');
    expect(const PersonaEquipo(id: '2', nombre: 'Wilmer').iniciales, 'WI');
    expect(const PersonaEquipo(id: '3', nombre: '').iniciales, '?');
  });
}
