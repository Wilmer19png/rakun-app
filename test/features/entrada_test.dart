import 'package:app/features/auth/presentation/entrada_page.dart';
import 'package:flutter_test/flutter_test.dart';

/// La barra de la entrada solo llega al 100 % cuando de verdad cargó lo necesario.
void main() {
  double tope({bool sesion = true, bool hay = true, bool perfil = true, bool datos = true}) =>
      topeEntrada(sesionLista: sesion, haySesion: hay, perfilListo: perfil, datosListos: datos);

  test('sin saber si hay sesión: hasta 35 %', () => expect(tope(sesion: false), .35));
  test('sin sesión: puede terminar (va a iniciar sesión)', () => expect(tope(hay: false, perfil: false, datos: false), 1));
  test('con sesión y sin perfil: hasta 70 %', () => expect(tope(perfil: false, datos: false), .7));
  test('con perfil y sin datos: hasta 90 %', () => expect(tope(datos: false), .9));
  test('todo listo: 100 %', () => expect(tope(), 1));

  test('mensajes de la intro web según el avance', () {
    expect(mensajeEntrada(0), 'Levantando la tapa');
    expect(mensajeEntrada(.3), 'Abriendo el ojo');
    expect(mensajeEntrada(.6), 'Revisando el barrio');
    expect(mensajeEntrada(1), 'Listo, bajemos');
  });
}
