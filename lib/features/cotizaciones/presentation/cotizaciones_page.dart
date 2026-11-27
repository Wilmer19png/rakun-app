import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/avatar.dart';
import '../../../core/supabase/equipo.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/datos.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/cotizaciones_repo.dart';

/// Estados del tablero de la web (COLS y ARCHIVE), en el mismo orden.
const estadosCot = <String, String>{
  'borrador': 'Borrador',
  'enviada': 'Enviada',
  'aceptada': 'Aceptada · espera anticipo',
  'anticipo': 'Anticipo pagado',
  'pagada': 'Pagada',
  'rechazada': 'Rechazada',
};
const _corto = {'borrador': 'Borrador', 'enviada': 'Enviada', 'aceptada': 'Aceptada', 'anticipo': 'Anticipo', 'archivo': 'Archivo'};

/// 03 · Cotizaciones (viewQuotes): pestañas Borrador · Enviada · Aceptada · Anticipo · Archivo (pagadas y rechazadas).
class CotizacionesPage extends ConsumerStatefulWidget {
  const CotizacionesPage({super.key});

  @override
  ConsumerState<CotizacionesPage> createState() => _CotizacionesPageState();
}

class _CotizacionesPageState extends ConsumerState<CotizacionesPage> {
  String _tab = 'borrador';

  bool _en(String tab, String estado) => tab == 'archivo' ? (estado == 'pagada' || estado == 'rechazada') : estado == tab;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final async = ref.watch(cotizacionesProvider);
    final perfil = ref.watch(perfilProvider).value;
    final datos = async.value;
    final sinRed = ref.watch(sinConexionProvider) || (datos?.desdeCache ?? false);

    final barra = RkBarraGrande(
      titulo: 'Cotizaciones',
      indice: '03',
      atras: Navigator.canPop(context),
      acciones: [IconButton(tooltip: 'Actualizar', icon: const Icon(Symbols.refresh_sharp), onPressed: () => ref.invalidate(cotizacionesProvider))],
    );

    if (datos == null) {
      final cuerpo = async.hasError
          ? (async.error is SinPermiso
              ? RkSinPermiso(onIrAHoy: () => context.go('/hoy'))
              : RkError(mensaje: textoDeError(async.error), onReintentar: () => ref.invalidate(cotizacionesProvider)))
          : const RkEsqueleto();
      return CustomScrollView(slivers: [barra, SliverToBoxAdapter(child: cuerpo)]);
    }

    final todas = datos.valor;
    final lista = todas.where((q) => _en(_tab, q.estado)).toList();
    return Stack(children: [
      RefreshIndicator(
        color: RkColors.rosa,
        onRefresh: () => ref.refresh(cotizacionesProvider.future),
        child: CustomScrollView(slivers: [
          barra,
          if (datos.desdeCache) SliverToBoxAdapter(child: RkSinConexion(desde: horaCorta(datos.guardadoA!))),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 60,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6), children: [
                for (final t in _corto.keys)
                  _Chip(
                    texto: _corto[t]!,
                    cuenta: todas.where((q) => _en(t, q.estado)).length,
                    on: t == _tab,
                    onTap: () => setState(() => _tab = t),
                  ),
              ]),
            ),
          ),
          if (todas.isEmpty)
            const SliverToBoxAdapter(
              child: RkVacio(antes: 'Aún sin', rosa: 'cotizaciones.', texto: 'Crea una para cuando ningún plan se ajuste o haya que sumarle cosas.'),
            )
          else if (lista.isEmpty)
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(RkSpace.g), child: Text('Nada en «${_corto[_tab]}».', style: RkType.body.copyWith(color: c.texto2))))
          else
            SliverList.builder(itemCount: lista.length, itemBuilder: (_, i) => _Tarjeta(q: lista[i])),
          const SliverToBoxAdapter(child: SizedBox(height: 112)),
        ]),
      ),
      if (puedeCotizar(perfil) && !sinRed)
        Positioned(right: RkSpace.g, bottom: 16, child: RkFab(etiqueta: 'Nueva cotización', onPressed: () => context.push('/cotizaciones/nueva'))),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.texto, required this.cuenta, required this.on, required this.onTap});
  final String texto;
  final int cuenta;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: on,
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: on ? c.texto : Colors.transparent, border: Border.all(color: on ? c.texto : c.linea2)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(texto, style: RkType.small.copyWith(fontWeight: FontWeight.w500, color: on ? c.fondo : c.texto2)),
                const SizedBox(width: 8),
                Text('$cuenta', style: RkType.mono11.copyWith(color: on ? c.fondo : c.texto3)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tarjeta extends ConsumerWidget {
  const _Tarjeta({required this.q});
  final CotizacionResumen q;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final equipo = ref.watch(equipoProvider).value ?? const <Perfil>[];
    final duena = equipo.where((p) => p.id == q.fila['owner_id']).firstOrNull;
    final pct = q.total > 0 ? (q.pagado / q.total).clamp(0.0, 1.0) : 0.0;
    return RkFila(
      titulo: '${q.cliente} · ${q.titulo}',
      onTap: () => context.push('/cotizaciones/${q.id}'),
      subtitulo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${q.numero} · ${fechaCorta(q.creada)}', style: RkType.mono11.copyWith(color: c.texto3)),
        const SizedBox(height: 4),
        Wrap(spacing: 10, runSpacing: 4, children: [for (final m in q.mundos) if (Mundo.desde(m) case final mm?) RkMundo(mm)]),
        if (q.pagado > 0) ...[
          const SizedBox(height: 6),
          SizedBox(height: 4, child: LinearProgressIndicator(value: pct, color: RkColors.rosa, backgroundColor: c.linea2)),
          const SizedBox(height: 4),
          Text('Pagado ${pesos(q.pagado)} de ${pesos(q.total)}', style: RkType.mono11.copyWith(color: c.texto2)),
        ],
        if (q.estado == 'enviada')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: q.vista != null
                ? Text('● La vio ${fechaCorta(q.vista!)}', style: RkType.small.copyWith(color: c.ok))
                : Text('Aún no la abre', style: RkType.small.copyWith(color: c.texto3)),
          ),
        if (q.vencidaYa) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Venció · reenvíala o ajusta la validez', style: RkType.small.copyWith(color: c.rosaTexto))),
      ]),
      final_: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(pesos(q.total), style: RkType.mono12.copyWith(color: c.texto)),
          if (duena != null) ...[const SizedBox(height: 6), avatarDe(duena, chico: true)],
        ]),
      ),
    );
  }
}
