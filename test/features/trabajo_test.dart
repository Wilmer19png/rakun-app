import 'package:app/features/trabajo/domain/trabajo.dart';
import 'package:flutter_test/flutter_test.dart';

/// 08 · Nuestro trabajo: mismas reglas que admin-trabajo.js. Los slugs esperados salieron del slugify
/// original de la web ejecutado con Node.
void main() {
  test('slugify igual que la web', () {
    const casos = {
      'RAKÜN · Videoclip «Ñandú»': 'rakun-videoclip-nandu',
      '  ¡Hola!  ': 'hola',
      'Café Ébano 2025': 'cafe-ebano-2025',
      '---': 'proyecto',
      'Mr fade | Bogotá': 'mr-fade-bogota',
    };
    casos.forEach((k, v) => expect(slugify(k), v, reason: k));
    expect(slugify('x' * 80).length, 70);
  });

  test('dirección libre con número si ya existe', () {
    expect(slugLibre('mr-fade', const []), 'mr-fade');
    expect(slugLibre('mr-fade', const ['mr-fade', 'mr-fade-2']), 'mr-fade-3');
  });

  test('ruta del archivo desde la URL pública', () {
    expect(rutaDe('https://x.supabase.co/storage/v1/object/public/trabajo/mr-fade/abc-portada.webp'), 'mr-fade/abc-portada.webp');
    expect(rutaDe('assets/img.jpg'), null);
    expect(archivosDe({'cover_url': 'https://x/storage/v1/object/public/trabajo/a/1.webp', 'pieces': [{'url': 'https://x/storage/v1/object/public/trabajo/a/2.webp'}], 'pages': []}), ['a/1.webp', 'a/2.webp']);
  });

  test('orden ↑↓: intercambia y renumera desde 1 solo lo que cambia', () {
    final ws = [
      {'id': 'a', 'sort': 1},
      {'id': 'b', 'sort': 2},
      {'id': 'c', 'sort': 3},
    ];
    expect(reordenar(ws, 1, -1), {'b': 1, 'a': 2});
    expect(reordenar(ws, 0, -1), isEmpty);
    expect(reordenar([{'id': 'a', 'sort': -1}, {'id': 'b', 'sort': 1}], 0, 1), {'a': 2});
  });

  test('validaciones al guardar y lo que se guarda', () {
    expect(errorAlGuardar({'title': ' '}), 'Ponle un título al proyecto.');
    expect(errorAlGuardar({'title': 'X', 'kind': 'web', 'status': 'publicado', 'site_url': 'tutienda.com'}), contains('enlace del sitio'));
    expect(errorAlGuardar({'title': 'X', 'kind': 'web', 'status': 'publicado', 'site_url': 'https://tutienda.com'}), isNull);
    expect(errorAlGuardar({'title': 'X', 'kind': 'reel', 'status': 'publicado', 'reels': []}), contains('al menos un reel'));
    final f = filaTrabajo({'kind': 'reel', 'title': ' R ', 'year': '2025', 'did': 'Guion', 'featured': true, 'status': 'publicado'});
    expect([f['title'], f['year'], f['did'], f['featured'], f['category']], ['R', null, null, false, 'reel']);
    expect(destacados([
      {'kind': 'video', 'featured': true, 'status': 'publicado'},
      {'kind': 'video', 'featured': true, 'status': 'borrador'},
    ]), 1);
  });
}
