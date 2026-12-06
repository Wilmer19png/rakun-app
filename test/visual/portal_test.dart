// Capturas de referencia del PORTAL DEL CLIENTE (variante B aprobada el 2026-11-30).
// Datos DE EJEMPLO, sin conectarse a Supabase, a 360×800 (×3) en los dos temas.
// Generar o actualizar:  flutter test test/visual/portal_test.dart --update-goldens
import 'package:app/core/permisos/permisos.dart';
import 'package:app/core/supabase/sesion.dart';
import 'package:app/core/sync/datos.dart';
import 'package:app/core/utils/fechas.dart';
import 'package:app/design_system/apariencia.dart';
import 'package:app/design_system/tema.dart';
import 'package:app/design_system/tokens.dart';
import 'package:app/features/agenda/domain/agenda.dart';
import 'package:app/features/documentos/domain/documento.dart';
import 'package:app/features/parrillas/domain/pieza.dart';
import 'package:app/features/portal/data/portal_repo.dart';
import 'package:app/features/portal/domain/portal.dart';
import 'package:app/features/portal/presentation/agenda_portal_page.dart';
import 'package:app/features/portal/presentation/cuenta_portal_page.dart';
import 'package:app/features/portal/presentation/documentos_portal_page.dart';
import 'package:app/features/portal/presentation/grabacion_portal_page.dart';
import 'package:app/features/portal/presentation/inicio_portal_page.dart';
import 'package:app/features/portal/presentation/parrilla_portal_page.dart';
import 'package:app/features/portal/presentation/portal_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _cliente = Perfil(id: 'ej-cliente', rol: 'cliente', nombre: 'Laura Ejemplo', email: 'laura@ejemplo.com');

DateTime _d(int dia, int h, [int m = 0]) => DateTime(2026, 11, dia, h, m);
String _iso(DateTime d) => d.toUtc().toIso8601String();

final _proyectos = [
  ProyectoCliente.desdeFila({'id': 'p1', 'name': 'Clínica Ejemplo', 'world': 'marca', 'stage': 'Guiones', 'plan': 'Agenda llena', 'end_date': '2027-01-18', 'owner_id': 'ej-m'}),
  ProyectoCliente.desdeFila({'id': 'p2', 'name': 'Video de apertura', 'world': 'produccion', 'stage': 'Rodaje'}),
];
final _equipo = {
  'ej-m': const PersonaEquipo(id: 'ej-m', nombre: 'Mariana Ejemplo', color: '#FFF02B'),
  'ej-a': const PersonaEquipo(id: 'ej-a', nombre: 'Alexander Ejemplo', color: '#2BCDFF'),
  'ej-s': const PersonaEquipo(id: 'ej-s', nombre: 'Sofía Ejemplo', color: '#FF2C68'),
};
Pieza _pz(String id, String titulo, String formato, String estado, DateTime cuando, {String? nota}) => Pieza.desdeFila({
      'id': id, 'project_id': 'p1', 'client_id': 'c', 'publish_at': _iso(cuando), 'title': titulo, 'format': formato, 'status': estado,
      'networks': ['IG', 'TT'], 'copy': 'Texto de ejemplo de la publicación.', 'media_url': 'https://ejemplo.com/video', 'client_note': nota,
    });
final _piezas = [
  _pz('a', 'Antes y después', 'reel', 'publicada', _d(4, 18)),
  _pz('b', '5 mitos', 'carrusel', 'aprobada', _d(8, 12)),
  _pz('c', 'Un día en la clínica', 'reel', 'por_aprobar', _d(11, 18)),
  _pz('d', 'Encuesta', 'historias', 'cambios', _d(13, 19), nota: 'El logo se ve pequeño'),
];
final _grabaciones = [
  Grabacion.desdeFila({
    'id': 'g1', 'client_id': 'c', 'project_id': 'p1', 'starts_at': _iso(_d(15, 9)), 'duration_hours': 3, 'status': 'programada',
    'location': 'Consultorio', 'address': 'Calle Ejemplo # 00-00, Medellín', 'crew': ['ej-a', 'ej-s'],
    'prep': ['Bata limpia y planchada', '2 pacientes para cámara', 'Revisar los guiones'],
  }),
];
final _reuniones = [
  Reunion.desdeFila({'id': 'r1', 'client_id': 'c', 'title': 'Revisión de la parrilla', 'kind': 'revision', 'starts_at': _iso(_d(10, 15)), 'duration_min': 30, 'status': 'confirmada', 'owner_id': 'ej-m', 'link': 'https://meet.google.com/ejemplo'}),
  Reunion.desdeFila({'id': 'r2', 'client_id': 'c', 'title': 'Dudas sobre la música', 'status': 'solicitada'}),
];
Documento _doc(String id, String titulo, String carpeta, String? estado, {bool archivo = false, int dias = 1}) => Documento.desdeFila({
      'id': id, 'created_at': _iso(_d(9, 10).subtract(Duration(days: dias))), 'client_id': 'c', 'category': carpeta, 'title': titulo,
      'kind': archivo ? 'file' : 'link', 'status': estado, 'visible': true, 'url': archivo ? null : 'https://ejemplo.com',
      'storage_path': archivo ? 'c/x.pdf' : null, 'file_name': archivo ? 'x.pdf' : null, 'file_size': archivo ? 1200000 : null,
    });
final _docs = [
  _doc('1', 'Guiones · semana 2', 'guion', 'por_aprobar', dias: 2),
  _doc('2', 'Fotos del consultorio', 'material', 'recibido', archivo: true, dias: 4),
  _doc('3', 'Estrategia · mes 1', 'estrategia', 'aprobado', dias: 20),
  _doc('4', 'Contrato · Redes 2026', 'contrato', 'firmado', archivo: true, dias: 22),
];

List _datos({bool vacio = false}) => [
      miClienteProvider.overrideWith((ref) async => (id: 'c', nombre: 'Laura Ejemplo', empresa: 'Clínica Ejemplo')),
      portalProyectosProvider.overrideWith((ref) async => Datos(vacio ? <ProyectoCliente>[] : _proyectos)),
      portalEquipoProvider.overrideWith((ref) async => _equipo),
      portalPorAprobarProvider.overrideWith((ref) async => vacio ? <Pieza>[] : _piezas.where((p) => p.estado == 'por_aprobar').toList()),
      portalGrabacionesProvider.overrideWith((ref) async => Datos(vacio ? <Grabacion>[] : _grabaciones)),
      portalReunionesProvider.overrideWith((ref) async => Datos(vacio ? <Reunion>[] : _reuniones)),
      portalDocumentosProvider.overrideWith((ref) async => Datos(_docs)),
      portalParrillaProvider.overrideWith((ref, k) async => Datos(_piezas)),
    ];

Future<void> _fuentes() async {
  Future<void> f(String familia, String ruta) async => (FontLoader(familia)..addFont(rootBundle.load(ruta))).load();
  await f('KnuckleDown', 'assets/fonts/KnuckleDown.otf');
  await f('Jost', 'assets/fonts/Jost-Variable.ttf');
  await f('JetBrainsMono', 'assets/fonts/JetBrainsMono-Variable.ttf');
  await f('packages/material_symbols_icons/MaterialSymbolsSharp', 'packages/material_symbols_icons/lib/fonts/MaterialSymbolsSharp.ttf');
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _fuentes();
    reloj = () => DateTime(2026, 11, 9, 14);
  });

  Future<void> captura(WidgetTester tester, String nombre, Widget pantalla, {required bool claro, int ms = 1400, bool vacio = false, Future<void> Function(WidgetTester)? accion}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 72, bottom: 48);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'rk-tema': claro ? 'claro' : 'oscuro', 'rakun:prep:g1-1': true});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        sesionProvider.overrideWith((ref) => Stream.value(null)),
        perfilProvider.overrideWith((ref) async => _cliente),
        ..._datos(vacio: vacio).cast(),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaRakun(claro ? RkColors.claro : RkColors.oscuro),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
        home: pantalla,
      ),
    ));
    for (var i = 0; i < ms ~/ 16; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    if (accion != null) {
      await accion(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/portal-$nombre-${claro ? 'claro' : 'oscuro'}.png'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Widget conBarra(String ruta, Widget p) => PortalShell(ubicacion: ruta, child: p);

  for (final claro in [false, true]) {
    final t = claro ? 'claro' : 'oscuro';
    testWidgets('inicio $t', (x) => captura(x, '1-inicio', conBarra('/portal', const InicioPortalPage()), claro: claro));
    testWidgets('inicio vacío $t', (x) => captura(x, '2-inicio-vacio', conBarra('/portal', const InicioPortalPage()), claro: claro, vacio: true));
    testWidgets('parrilla $t', (x) => captura(x, '3-parrilla', conBarra('/portal/parrilla', const ParrillaPortalPage()), claro: claro));
    testWidgets('aprobar $t', (x) => captura(x, '4-aprobar', conBarra('/portal/parrilla', const ParrillaPortalPage()), claro: claro,
        accion: (x) => x.tap(find.bySemanticsLabel(RegExp('Un día en la clínica')))));
    testWidgets('agenda $t', (x) => captura(x, '5-agenda', conBarra('/portal/agenda', const AgendaPortalPage()), claro: claro));
    testWidgets('grabación $t', (x) => captura(x, '6-grabacion', const GrabacionPortalPage(id: 'g1'), claro: claro));
    testWidgets('documentos $t', (x) => captura(x, '7-documentos', conBarra('/portal/documentos', const DocumentosPortalPage()), claro: claro));
    testWidgets('enviar material $t', (x) => captura(x, '8-enviar', conBarra('/portal/documentos', const DocumentosPortalPage()), claro: claro,
        accion: (x) => x.tap(find.bySemanticsLabel('Enviar material'))));
    testWidgets('cuenta $t', (x) => captura(x, '9-cuenta', conBarra('/portal/cuenta', const CuentaPortalPage()), claro: claro));
  }
}
