import 'package:app/features/clientes/presentation/eliminar_cliente_hoja.dart';
import 'package:flutter_test/flutter_test.dart';

/// deleteClient de la web: input.value.trim().toLowerCase() === c.name.trim().toLowerCase().
void main() {
  test('el nombre confirma sin importar mayúsculas ni espacios al borde', () {
    expect(nombreConfirma('  prueba app cliente ', 'PRUEBA APP cliente'), true);
    expect(nombreConfirma('PRUEBA APP', 'PRUEBA APP cliente'), false);
    expect(nombreConfirma('', 'X'), false);
  });
}
