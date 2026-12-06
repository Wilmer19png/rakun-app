import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/agenda/presentation/agenda_page.dart';
import '../../features/agenda/presentation/grabacion_page.dart';
import '../../features/auth/presentation/entrada_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/recuperar_page.dart';
import '../../features/auth/presentation/sin_acceso_page.dart';
import '../../features/clientes/presentation/clientes_page.dart';
import '../../features/cotizaciones/presentation/cotizacion_page.dart';
import '../../features/cotizaciones/presentation/cotizaciones_page.dart';
import '../../features/diagnostico/presentation/en_vivo_page.dart';
import '../../features/documentos/presentation/documentos_page.dart';
import '../../features/galeria/presentation/galeria_page.dart';
import '../../features/hoy/presentation/hoy_page.dart';
import '../../features/hoy/presentation/tarea_page.dart';
import '../../features/mas/presentation/mas_page.dart';
import '../../features/mensajes/presentation/mensajes_page.dart';
import '../../features/metricas/presentation/metricas_page.dart';
import '../../features/parrillas/presentation/parrilla_page.dart';
import '../../features/proyectos/presentation/ficha_proyecto_page.dart';
import '../../features/proyectos/presentation/proyectos_page.dart';
import '../../features/seccion/presentation/seccion_pendiente_page.dart';
import '../../features/solicitudes/presentation/ficha_solicitud_page.dart';
import '../../features/solicitudes/presentation/solicitudes_page.dart';
import '../../features/tarifario/presentation/tarifario_page.dart';
import '../../features/planes/presentation/planes_page.dart';
import '../../features/trabajo/presentation/trabajo_page.dart';
import '../../features/equipo/presentation/equipo_page.dart';
import '../../features/portal/presentation/agenda_portal_page.dart';
import '../../features/portal/presentation/cuenta_portal_page.dart';
import '../../features/portal/presentation/documentos_portal_page.dart';
import '../../features/portal/presentation/grabacion_portal_page.dart';
import '../../features/portal/presentation/inicio_portal_page.dart';
import '../../features/portal/presentation/parrilla_portal_page.dart';
import '../../features/portal/presentation/portal_shell.dart';
import '../permisos/permisos.dart';
import '../supabase/sesion.dart';
import 'shell.dart';

/// La entrada (Wilmer, 2026-11-30: ojo con la textura de la intro web y barra de carga) avisa
/// cuando su barra llega al 100 %; la barra solo llega ahí cuando de verdad cargó lo necesario.
class EntradaLista extends Notifier<bool> {
  @override
  bool build() => false;
  void listo() => state = true;
}

final entradaListaProvider = NotifierProvider<EntradaLista, bool>(EntradaLista.new);

/// Ruta de cada destino de la barra inferior.
const rutaDe = <Destino, String>{
  Destino.hoy: '/hoy',
  Destino.solicitudes: '/solicitudes',
  Destino.clientes: '/clientes',
  Destino.agenda: '/agenda',
  Destino.proyectos: '/proyectos',
  Destino.parrillas: '/parrillas',
  Destino.mensajes: '/mensajes',
  Destino.mas: '/mas',
};

const _publicas = {'/login', '/recuperar'};
const _entrada = {'/', '/login', '/recuperar', '/sin-acceso'};

/// Decide a dónde va cada quien. Es una función pura para poder probarla.
@visibleForTesting
String? decidirRuta({
  required String ubicacion,
  required bool entradaLista,
  required AsyncValue<Object?> sesion,
  required bool haySesion,
  required AsyncValue<Perfil?> perfil,
}) {
  if (sesion.isLoading && !sesion.hasValue) return ubicacion == '/' ? null : '/';
  if (!haySesion) {
    if (_publicas.contains(ubicacion)) return null;
    if (!entradaLista) return ubicacion == '/' ? null : '/';
    return '/login';
  }
  if (!entradaLista || perfil.isLoading || perfil.hasError || perfil.value == null) return ubicacion == '/' ? null : '/';
  // cliente → su portal (y solo su portal); equipo → el gestor (el portal no es para el equipo)
  final enPortal = ubicacion == '/portal' || ubicacion.startsWith('/portal/');
  if (perfil.value!.esCliente) return enPortal ? null : '/portal';
  if (enPortal || _entrada.contains(ubicacion)) return '/hoy';
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresco = ValueNotifier<int>(0);
  void avisar(_, _) => refresco.value++;
  ref.listen(sesionProvider, avisar);
  ref.listen(perfilProvider, avisar);
  ref.listen(entradaListaProvider, avisar);
  ref.onDispose(refresco.dispose);

  Page<void> sinAnimacion(Widget child, GoRouterState s) => NoTransitionPage(key: s.pageKey, child: child);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresco,
    redirect: (context, state) {
      final sesion = ref.read(sesionProvider);
      return decidirRuta(
        ubicacion: state.matchedLocation,
        entradaLista: ref.read(entradaListaProvider),
        sesion: sesion,
        haySesion: sesion.value != null,
        perfil: ref.read(perfilProvider),
      );
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const EntradaPage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/recuperar', builder: (_, _) => const RecuperarPage()),
      GoRoute(path: '/sin-acceso', builder: (_, _) => const SinAccesoPage()),
      // fichas: encima de la lista, sin barra inferior (como el diseño); Atrás vuelve a la lista
      GoRoute(path: '/agenda/grabacion/:id', builder: (_, s) => GrabacionPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/hoy/tarea/:id', builder: (_, s) => TareaPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/hoy/revisar/:id', builder: (_, s) => RevisarPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/proyectos/:id', builder: (_, s) => FichaProyectoPage(id: s.pathParameters['id']!)),
      GoRoute(
        path: '/cotizaciones/:id',
        builder: (_, s) => CotizacionPage(
          id: s.pathParameters['id']!,
          clienteId: s.uri.queryParameters['cliente'],
          solicitudId: s.uri.queryParameters['solicitud'],
          titulo: s.uri.queryParameters['titulo'],
          mundo: s.uri.queryParameters['mundo'],
        ),
      ),
      GoRoute(path: '/solicitudes/:id', builder: (_, s) => FichaSolicitudPage(id: s.pathParameters['id']!)),
      // Portal del cliente (variante B aprobada el 2026-11-30)
      GoRoute(path: '/portal/grabacion/:id', builder: (_, s) => GrabacionPortalPage(id: s.pathParameters['id']!)),
      ShellRoute(
        builder: (context, state, child) => PortalShell(ubicacion: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/portal', pageBuilder: (_, s) => sinAnimacion(const InicioPortalPage(), s)),
          GoRoute(path: '/portal/parrilla', pageBuilder: (_, s) => sinAnimacion(const ParrillaPortalPage(), s)),
          GoRoute(path: '/portal/agenda', pageBuilder: (_, s) => sinAnimacion(const AgendaPortalPage(), s)),
          GoRoute(path: '/portal/documentos', pageBuilder: (_, s) => sinAnimacion(const DocumentosPortalPage(), s)),
          GoRoute(path: '/portal/cuenta', pageBuilder: (_, s) => sinAnimacion(const CuentaPortalPage(), s)),
        ],
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(ubicacion: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/hoy', pageBuilder: (_, s) => sinAnimacion(const HoyPage(), s)),
          GoRoute(path: '/solicitudes', pageBuilder: (_, s) => sinAnimacion(const SolicitudesPage(), s)),
          GoRoute(path: '/clientes', pageBuilder: (_, s) => sinAnimacion(const ClientesPage(), s)),
          GoRoute(path: '/agenda', pageBuilder: (_, s) => sinAnimacion(const AgendaPage(), s)),
          GoRoute(path: '/proyectos', pageBuilder: (_, s) => sinAnimacion(const ProyectosPage(), s)),
          GoRoute(path: '/parrillas', pageBuilder: (_, s) => sinAnimacion(const ParrillaPage(), s)),
          GoRoute(path: '/mensajes', pageBuilder: (_, s) => sinAnimacion(const MensajesPage(), s)),
          GoRoute(
            path: '/mas',
            pageBuilder: (_, s) => sinAnimacion(const MasPage(), s),
            routes: [
              GoRoute(path: 'seccion/:clave', builder: (_, s) => paginaDesdeMas(s.pathParameters['clave']!)),
              GoRoute(path: 'galeria', builder: (_, _) => const GaleriaPage()),
              GoRoute(path: 'en-vivo', builder: (_, _) => const EnVivoPage()),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Secciones abiertas desde Más (con flecha atrás). Las que aún no existen muestran su pendiente.
Widget paginaDesdeMas(String clave) => switch (clave) {
      'solicitudes' => const SolicitudesPage(),
      'clientes' => const ClientesPage(),
      'proyectos' => const ProyectosPage(),
      'agenda' => const AgendaPage(),
      'parrillas' => const ParrillaPage(),
      'mensajes' => const MensajesPage(),
      'documentos' => const DocumentosPage(),
      'cotizaciones' => const CotizacionesPage(),
      'metricas' => const MetricasPage(),
      'tarifario' => const TarifarioPage(),
      'equipo' => const EquipoPage(),
      'trabajo' => const TrabajoPage(),
      'planes' => const PlanesPage(),
      _ => SeccionPendientePage(seccion: clave, desdeMas: true),
    };
