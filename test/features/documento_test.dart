import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:app/features/documentos/data/documentos_repo.dart';
import 'package:app/features/documentos/domain/documento.dart';
import 'package:flutter_test/flutter_test.dart';

Documento doc(String id, String titulo, String creado, {String cliente = 'c1', String carpeta = 'contrato', String? archivo}) => Documento.desdeFila({
      'id': id,
      'created_at': creado,
      'client_id': cliente,
      'category': carpeta,
      'title': titulo,
      'kind': archivo == null ? 'link' : 'file',
      'file_name': archivo,
      'visible': true,
    });

void main() {
  /// Paridad con content.js de la web (test/paridad/documentos.json, generado con el original).
  group('paridad con content.js', () {
    final c = (jsonDecode(File('test/paridad/documentos.json').readAsStringSync()) as Map)['casos'] as Map;

    test('safeFileName', () {
      for (final x in c['safeFileName'] as List) {
        expect(nombreSeguro(x[0] as String?), x[1], reason: 'nombre «${x[0]}»');
      }
    });
    test('fileSize', () {
      for (final x in c['fileSize'] as List) {
        expect(pesoDocumento(x[0] as int?), x[1], reason: 'peso ${x[0]}');
      }
    });
    test('carpetas, estados y límite iguales a la web', () {
      expect([for (final e in carpetas.entries) [e.key, e.value]], c['DOC_CATS']);
      expect([for (final e in estadosDocumento.entries) [e.key, e.value]], c['DOC_STATUS']);
      expect(maxDocumento, c['MAX_FILE']);
    });
  });

  test('tipo: extensión en mayúsculas (máx. 4), ARCH sin extensión, LINK para enlaces', () {
    expect(tipoDocumento(esArchivo: true, nombreArchivo: 'contrato.pdf'), 'PDF');
    expect(tipoDocumento(esArchivo: true, nombreArchivo: 'guion.final.docx'), 'DOCX');
    expect(tipoDocumento(esArchivo: true, nombreArchivo: 'foto.jpeg2000'), 'JPEG');
    expect(tipoDocumento(esArchivo: true, nombreArchivo: 'sinpunto'), 'SINP');
    expect(tipoDocumento(esArchivo: true, nombreArchivo: ''), 'ARCH');
    expect(tipoDocumento(esArchivo: false), 'LINK');
  });

  test('el mes sale de la fecha local (la misma que se muestra en la fila)', () {
    // el mismo instante que se muestra en la fila (31 oct, 8 p. m.) es el que agrupa
    final d = doc('a', 'x', '2026-11-01T01:00:00+00:00');
    expect(d.creado.timeZoneOffset, DateTime(2026, 11, 1).timeZoneOffset);
    expect(d.mes, claveMes(d.creado));
    expect(nombreMes('2026-11'), 'Noviembre 2026');
    expect(nombreMes('2026-01'), 'Enero 2026');
  });

  test('filtrar y ordenar como viewDocuments', () {
    final docs = [
      doc('1', 'Contrato B', '2026-10-05T15:00:00Z'),
      doc('2', 'acta', '2026-11-09T15:00:00Z', carpeta: 'recibo'),
      doc('3', 'Árbol', '2026-11-02T15:00:00Z', cliente: 'c2'),
    ];
    expect(filtrarDocumentos(docs).map((d) => d.id), ['2', '3', '1']);
    expect(filtrarDocumentos(docs, orden: OrdenDocs.antiguos).map((d) => d.id), ['1', '3', '2']);
    expect(filtrarDocumentos(docs, orden: OrdenDocs.nombre).map((d) => d.id), ['2', '3', '1']); // acta, Árbol, Contrato
    expect(filtrarDocumentos(docs, cliente: 'c2').map((d) => d.id), ['3']);
    expect(filtrarDocumentos(docs, carpeta: 'recibo').map((d) => d.id), ['2']);
    expect(filtrarDocumentos(docs, q: 'contr').map((d) => d.id), ['1']);
  });

  test('errores del formulario: los mismos textos de la web', () {
    expect(errorSubida(titulo: ' ', esArchivo: true, peso: 10), 'Ponle un nombre al documento.');
    expect(errorSubida(titulo: 'x', esArchivo: false, enlace: ''), 'Pega un link válido (https://…).');
    expect(errorSubida(titulo: 'x', esArchivo: true), 'Elige un archivo.');
    expect(errorSubida(titulo: 'x', esArchivo: true, peso: maxDocumento + 1), contains('más de 25 MB'));
    expect(errorSubida(titulo: 'x', esArchivo: true, peso: maxDocumento), isNull);
    expect(errorSubida(titulo: 'x', esArchivo: false, enlace: 'https://drive.google.com/'), isNull);
  });

  test('ruta en Storage: <cliente>/<8 hex>-<nombre seguro>', () {
    final r = rutaDocumento('cli-1', 'Cotización final.pdf', azar: Random(1));
    expect(r, matches(RegExp(r'^cli-1/[0-9a-f]{8}-Cotizacion-final\.pdf$')));
  });
}
