import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../domain/calculo.dart';
import '../domain/fuentes.dart';
import '../domain/js.dart';
import '../domain/pagos.dart';

/// Una cotización de la lista (viewQuotes): sin los bloques completos de las demás.
class CotizacionResumen {
  const CotizacionResumen(this.fila, this.pagado);
  final Map<String, dynamic> fila;
  final double pagado;

  String get id => fila['id'] as String;
  String get estado => fila['status'] as String;
  String get numero => (fila['number'] as String?) ?? '';
  String get titulo => (fila['title'] as String?) ?? '';
  String get cliente => ((fila['clients'] as Map?)?['name'] as String?) ?? '—';
  double get total => n0(fila['total']);
  DateTime get creada => DateTime.parse(fila['created_at'] as String).toLocal();
  DateTime? get vista => fila['viewed_at'] == null ? null : DateTime.parse(fila['viewed_at'] as String).toLocal();
  List<String> get mundos => {for (final b in mapas(fila['blocks'])) b['world'] as String}.toList();
  bool get vencidaYa => vencida(fila);
}

/// Un cliente para elegir en la cotización (con lo que hace falta para enviar y dar acceso).
class ClienteCot {
  const ClienteCot(this.fila);
  final Map<String, dynamic> fila;
  String get id => fila['id'] as String;
  String get nombre => (fila['name'] as String?) ?? '';
  String? get empresa => fila['company'] as String?;
  String get correo => (fila['email'] as String?) ?? '';
  String? get telefono => fila['phone'] as String?;
  bool get conAcceso => fila['user_id'] != null;
  String get etiqueta => empresa == null || empresa!.isEmpty ? nombre : '$nombre · $empresa';
}

/// Mismas consultas que admin-cotizaciones.js. RLS (`can('proyectos', true)` y ver plata) decide lo demás.
class CotizacionesRepo {
  CotizacionesRepo(this._sb);
  final SupabaseClient _sb;

  Future<Map<String, Object?>> lista() async {
    final r = await Future.wait([
      _sb.from('quotes').select('id, number, title, status, total, blocks, sent_at, viewed_at, accepted_at, created_at, valid_days, owner_id, clients(name)').order('created_at', ascending: false),
      _sb.from('quote_payments').select('quote_id, amount'),
    ]);
    return {'quotes': r[0], 'pays': r[1]};
  }

  Future<Map<String, dynamic>> una(String id) async => Map<String, dynamic>.from(await _sb.from('quotes').select().eq('id', id).single());

  Future<List<ClienteCot>> clientes() async =>
      [for (final f in await _sb.from('clients').select('id, name, company, email, phone, user_id').order('name', ascending: true)) ClienteCot(Map<String, dynamic>.from(f))];

  Future<Map<String, Object?>> _catalogo() async {
    final r = await Future.wait([
      _sb.from('plan_catalog').select('id, content').inFilter('id', ['marca', 'web', 'produccion', 'recibo']),
      _sb.from('app_settings').select('id, content').inFilter('id', ['piezas', 'pagos']),
    ]);
    final cat = {for (final f in r[0]) f['id'] as String: f['content']};
    final set = {for (final f in r[1]) f['id'] as String: f['content']};
    return {...cat, 'piezas': set['piezas'], 'pagos': set['pagos']};
  }

  /// Fuentes de líneas y reglas de pago: lo publicado en 09 (o lo de fábrica si falla, como la web).
  Future<(Fuentes, Reglas)> fuentesYReglas() async {
    Map<String, Object?> c;
    try {
      c = await _catalogo();
    } catch (_) {
      c = const {};
    }
    return (
      armarFuentes(marca: c['marca'], web: c['web'], produccion: c['produccion'], recibo: c['recibo'], piezasGuardadas: c['piezas']),
      Reglas.desde(pagosGuardados: c['pagos'], piezasGuardadas: c['piezas'], marca: c['marca']),
    );
  }

  /// saveQuote: inserta la primera vez y luego actualiza. Devuelve la fila guardada.
  Future<Map<String, dynamic>> guardar(Map<String, dynamic> q) async {
    final campos = {
      'client_id': q['client_id'],
      'lead_id': q['lead_id'],
      'title': '${q['title']}'.trim(),
      'valid_days': jsVerdad(q['valid_days']) ? q['valid_days'] : 15,
      'blocks': q['blocks'],
      'discount': limpio(n0(q['discount'])),
      'iva': q['iva'] == true,
      'split': q['split'],
      'note': jsVerdad(q['note']) ? q['note'] : null,
      'owner_id': jsVerdad(q['owner_id']) ? q['owner_id'] : null,
      'total': limpio(totales(q).total),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final id = q['id'] as String?;
    final r = id == null ? await _sb.from('quotes').insert(campos).select().single() : await _sb.from('quotes').update(campos).eq('id', id).select().single();
    return Map<String, dynamic>.from(r);
  }

  Future<void> cambiar(String id, Map<String, Object?> campos) => _sb.from('quotes').update(campos).eq('id', id);

  Future<void> eliminar(String id) => _sb.from('quotes').delete().eq('id', id);

  /// Lo pagado y si ya se crearon los proyectos (payQuote).
  Future<(double pagado, int proyectos)> estadoDePago(String id) async {
    final r = await Future.wait([
      _sb.from('quote_payments').select('amount').eq('quote_id', id),
      _sb.from('projects').select('id').eq('quote_id', id),
    ]);
    return ((r[0] as List).fold(0.0, (s, p) => s + n0((p as Map)['amount'])), (r[1] as List).length);
  }

  /// Comprobante a `entregas/pagos/<cotización>/<ms>-<nombre>` (como la web).
  Future<String> subirComprobante(String quoteId, File archivo, String nombre) async {
    final limpio = nombre.replaceAll(RegExp(r'[^\w.-]+'), '_');
    final corto = limpio.length > 80 ? limpio.substring(limpio.length - 80) : limpio;
    final ruta = 'pagos/$quoteId/${DateTime.now().millisecondsSinceEpoch}-$corto';
    await _sb.storage.from('entregas').upload(ruta, archivo, fileOptions: const FileOptions(upsert: false));
    return ruta;
  }

  Future<void> borrarComprobante(String ruta) async {
    try {
      await _sb.storage.from('entregas').remove([ruta]);
    } catch (_) {}
  }

  /// fase20.sql: pago, comisiones, estado y (con el primero) proyectos y entregables, todo o nada.
  Future<Map<String, dynamic>> registrarPago(Map<String, Object?> p) async =>
      Map<String, dynamic>.from(await _sb.rpc('register_quote_payment', params: {'p': p}) as Map);
}

/// El enlace que abre el cliente (cotizacion.html?c=…).
String enlaceCotizacion(String token, {bool pdf = false}) => '${Env.webUrl}/cotizacion.html?c=$token${pdf ? '&pdf=1' : ''}';

final cotizacionesRepoProvider = Provider<CotizacionesRepo>((ref) => CotizacionesRepo(ref.watch(supabaseProvider)));

/// Ver y editar cotizaciones: editar Proyectos y ver la plata (como el tablero de la web).
bool puedeCotizar(Perfil? p) => puede(p, 'proyectos', editar: true) && veDinero(p);

final cotizacionesProvider = FutureProvider<Datos<List<CotizacionResumen>>>((ref) async {
  ref.watch(revisionesProvider.select((r) => (r['quotes'] ?? 0) + (r['quote_payments'] ?? 0)));
  final perfil = await ref.watch(perfilProvider.future);
  if (!puedeCotizar(perfil)) throw const SinPermiso();
  return conCache<List<CotizacionResumen>>(ref, 'quotes', ref.watch(cotizacionesRepoProvider).lista, (crudo) {
    final m = Map<String, Object?>.from(crudo as Map? ?? const {});
    final pagado = <String, double>{};
    for (final p in mapas(m['pays'])) {
      pagado[p['quote_id'] as String] = (pagado[p['quote_id']] ?? 0) + n0(p['amount']);
    }
    return [for (final f in mapas(m['quotes'])) CotizacionResumen(f, pagado[f['id']] ?? 0)];
  });
});

/// Fuentes y reglas: se cargan una vez por sesión (como `sources` en la web).
final fuentesProvider = FutureProvider<(Fuentes, Reglas)>((ref) => ref.watch(cotizacionesRepoProvider).fuentesYReglas());

final clientesCotProvider = FutureProvider<List<ClienteCot>>((ref) {
  ref.watch(revisionesProvider.select((r) => r['clients'] ?? 0));
  return ref.watch(cotizacionesRepoProvider).clientes();
});
