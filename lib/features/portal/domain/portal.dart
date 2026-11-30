/// Portal del cliente (rakun-web/app/portal.js) dentro de la app. Diseño aprobado: variante B
/// (design/pantallas/portal-b-*.html, 2026-11-30). Aquí va solo lógica pura, con pruebas.
/// Lo que ve el cliente lo filtra la base de datos (RLS): sus proyectos, sus piezas ya enviadas
/// (no borrador ni lista), sus documentos visibles, sus grabaciones y reuniones.
library;

import '../../../core/datos/proyectos_web.dart';
import '../../agenda/domain/agenda.dart';
import '../../documentos/domain/documento.dart';
import '../../parrillas/domain/pieza.dart';

/// Un proyecto como lo pide portal.js: id, name, world, plan, stage, status, end_date (+ owner_id).
class ProyectoCliente {
  const ProyectoCliente({required this.id, required this.nombre, required this.mundo, this.plan, this.etapa, this.estado = 'activo', this.fin, this.aCargo});

  factory ProyectoCliente.desdeFila(Map<String, dynamic> f) => ProyectoCliente(
        id: f['id'] as String,
        nombre: (f['name'] as String?) ?? '',
        mundo: (f['world'] as String?) ?? 'marca',
        plan: f['plan'] as String?,
        etapa: f['stage'] as String?,
        estado: (f['status'] as String?) ?? 'activo',
        fin: f['end_date'] == null ? null : DateTime.parse('${f['end_date']}T12:00:00'),
        aCargo: f['owner_id'] as String?,
      );

  final String id, nombre, mundo, estado;
  final String? plan, etapa, aCargo;
  final DateTime? fin;

  List<String> get etapas => etapasWeb[mundo] ?? const [];

  /// Índice de la etapa actual (como portal.js: si no la encuentra, la primera).
  int get indiceEtapa {
    final i = etapas.indexOf(etapa ?? '');
    return i < 0 ? 0 : i;
  }

  String get etapaActual => etapas.isEmpty ? (etapa ?? '—') : etapas[indiceEtapa];
  bool get enPausa => estado == 'pausado';
}

/// Una persona del equipo como la devuelve la RPC `team_members` (nombre, área, color).
class PersonaEquipo {
  const PersonaEquipo({required this.id, required this.nombre, this.area, this.color});
  factory PersonaEquipo.desdeFila(Map<String, dynamic> f) =>
      PersonaEquipo(id: f['id'] as String, nombre: (f['full_name'] as String?) ?? '', area: f['area'] as String?, color: f['color'] as String?);
  final String id, nombre;
  final String? area, color;

  String get primerNombre => nombre.trim().isEmpty ? '—' : nombre.trim().split(RegExp(r'\s+')).first;
  String get iniciales {
    final p = nombre.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (p.isEmpty) return '?';
    return (p.length == 1 ? p.first.substring(0, p.first.length.clamp(0, 2)) : '${p[0][0]}${p[1][0]}').toUpperCase();
  }
}

/// Estados en los que el cliente puede aprobar o pedir cambio (review_post de fase2.sql).
bool sePuedeRevisar(String estado) => const {'por_aprobar', 'cambios', 'aprobada'}.contains(estado);

/// ¿Puede el cliente responder esta grabación? (respond_shoot: programada y aún no empieza).
bool sePuedeResponder(Grabacion g, DateTime ahora) => g.estado == 'programada' && g.inicio.isAfter(ahora);

/// «01 · Te toca» del Inicio: piezas por aprobar y grabaciones que aún no confirmó.
class TeToca {
  const TeToca({this.porAprobar = const [], this.porConfirmar = const []});
  final List<Pieza> porAprobar;
  final List<Grabacion> porConfirmar;
  int get total => (porAprobar.isEmpty ? 0 : 1) + (porConfirmar.isEmpty ? 0 : 1);
  bool get nada => porAprobar.isEmpty && porConfirmar.isEmpty;
}

TeToca teToca({required List<Pieza> piezas, required List<Grabacion> grabaciones, required DateTime ahora}) => TeToca(
      porAprobar: [...piezas.where((p) => p.estado == 'por_aprobar')]..sort((a, b) => a.publica.compareTo(b.publica)),
      porConfirmar: [...grabaciones.where((g) => sePuedeResponder(g, ahora) && g.respuesta == null)]..sort((a, b) => a.inicio.compareTo(b.inicio)),
    );

/// «03 · Lo próximo» (renderNext de portal.js): la próxima grabación programada y la próxima reunión confirmada.
List<Evento> loProximo({required List<Grabacion> grabaciones, required List<Reunion> reuniones, required DateTime ahora}) {
  final g = [...grabaciones.where((x) => x.estado == 'programada' && !x.inicio.isBefore(ahora))]..sort((a, b) => a.inicio.compareTo(b.inicio));
  final r = [...reuniones.where((x) => x.estado == 'confirmada' && x.inicio != null && !x.inicio!.isBefore(ahora))]
    ..sort((a, b) => a.inicio!.compareTo(b.inicio!));
  return [if (g.isNotEmpty) Evento.grabacion(g.first), if (r.isNotEmpty) Evento.reunion(r.first)]..sort((a, b) => a.inicio!.compareTo(b.inicio!));
}

/// Agenda del portal (openShoots + openMeets): próximas juntas por fecha, pedidas y anteriores.
({List<Evento> proximas, List<Reunion> pedidas, List<Evento> anteriores}) agendaCliente({
  required List<Grabacion> grabaciones,
  required List<Reunion> reuniones,
  required DateTime ahora,
}) {
  final rep = repartirReuniones(reuniones, ahora: ahora);
  final gProx = grabaciones.where((s) => s.estado == 'programada' && s.inicio.isAfter(ahora)).toList();
  final gAnt = grabaciones.where((s) => !gProx.contains(s)).toList();
  final proximas = [...gProx.map(Evento.grabacion), ...rep.proximas.map(Evento.reunion)]..sort((a, b) => a.inicio!.compareTo(b.inicio!));
  final anteriores = [...gAnt.map(Evento.grabacion), ...rep.anteriores.where((m) => m.inicio != null).map(Evento.reunion)]
    ..sort((a, b) => b.inicio!.compareTo(a.inicio!));
  return (proximas: proximas, pedidas: rep.pedidas, anteriores: anteriores);
}

/// Carpetas que ve el cliente (renderDocs): «Todo», las que tienen algo y siempre «Material».
List<(String clave, String nombre, int cuantos)> carpetasCliente(List<Documento> docs) => [
      ('', 'Todo', docs.length),
      for (final e in carpetas.entries)
        if (e.key == 'material' || docs.any((d) => d.carpeta == e.key))
          (e.key, e.key == 'material' ? 'Tu material' : e.value, docs.where((d) => d.carpeta == e.key).length),
    ];

/// Contadores de la parrilla del mes: por aprobar, aprobadas (incluye programadas) y publicadas.
({int porAprobar, int aprobadas, int publicadas, int cambios}) contarParrilla(List<Pieza> piezas) => (
      porAprobar: piezas.where((p) => p.estado == 'por_aprobar').length,
      aprobadas: piezas.where((p) => p.estado == 'aprobada' || p.estado == 'programada').length,
      publicadas: piezas.where((p) => p.estado == 'publicada').length,
      cambios: piezas.where((p) => p.estado == 'cambios').length,
    );

/// Atajos de «¿Qué cambiamos?» (variante B). Solo escriben en la nota que va a review_post.
const atajosCambio = ['El texto', 'La música', 'El logo', 'La fecha'];

/// Une los atajos elegidos y lo escrito: «El logo, la música: se ve pequeño».
String notaDeCambio(Set<String> atajos, String texto) {
  final a = [for (final x in atajosCambio) if (atajos.contains(x)) x];
  final t = texto.trim();
  if (a.isEmpty) return t;
  final lista = [a.first, ...a.skip(1).map((s) => s.toLowerCase())].join(', ');
  return t.isEmpty ? 'Cambiar: $lista' : '$lista: $t';
}

/// Contacto de RAKÜN (los mismos de la página pública: wa.me y CONTACT_EMAIL de config.js).
const whatsappRakun = '573504461460';
const correoRakun = 'rakundesigns@gmail.com';
const calendarioRakun = 'https://cal.com/rakun-design-jng0oc/15min'; // CALCOM_URL de config.js
