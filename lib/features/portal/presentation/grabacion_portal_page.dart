import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/apariencia.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../agenda/domain/agenda.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'portal_widgets.dart';
import '../../../core/utils/soltar.dart';

/// Ficha de una grabación para el cliente (openShoots de portal.js).
class GrabacionPortalPage extends ConsumerStatefulWidget {
  const GrabacionPortalPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<GrabacionPortalPage> createState() => _GrabacionPortalPageState();
}

class _GrabacionPortalPageState extends ConsumerState<GrabacionPortalPage> {
  bool _enviando = false;

  Future<void> _responder(String respuesta, {String? nota}) async {
    setState(() => _enviando = true);
    final avisos = ScaffoldMessenger.of(context);
    try {
      await ref.read(portalRepoProvider).responder(widget.id, respuesta, nota: nota);
      ref.invalidate(portalGrabacionesProvider);
      avisos.showSnackBar(SnackBar(content: Text(respuesta == 'confirmada' ? '¡Gracias! Confirmaste tu asistencia' : 'Enviado · te escribimos para acordarla')));
    } catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(textoDeError(e))));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _otraFecha() async {
    final ctrl = TextEditingController();
    String? error;
    await mostrarHoja<void>(
      context,
      titulo: 'Otra fecha',
      cuerpo: StatefulBuilder(builder: (ctx, set) {
        final c = RkColors.of(ctx);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 3,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: '¿QUÉ DÍAS Y HORAS TE SIRVEN? *', hintText: 'El lunes 17 en la mañana', counterText: ''),
          ),
          const SizedBox(height: 8),
          Text('Te escribimos para acordarla. Mientras tanto la fecha queda igual.', style: RkType.small.copyWith(color: c.texto2)),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: RkType.small.copyWith(color: c.texto))),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return set(() => error = 'Cuéntanos qué días y horas te sirven.');
              Navigator.pop(ctx);
              _responder('reprogramar', nota: ctrl.text.trim());
            },
            child: const Text('ENVIAR'),
          ),
        ]);
      }),
    );
    soltarAlCerrar([ctrl]);
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final todas = ref.watch(portalGrabacionesProvider);
    final g = todas.value?.valor.where((x) => x.id == widget.id).firstOrNull;
    final equipo = ref.watch(portalEquipoProvider).value ?? const {};

    return Scaffold(
      appBar: AppBar(title: const Text('Grabación')),
      body: switch (todas) {
        _ when g != null => _ficha(context, g, equipo),
        AsyncError(:final error) => RkError(mensaje: textoDeError(error), onReintentar: () => ref.invalidate(portalGrabacionesProvider)),
        AsyncData() => Padding(padding: const EdgeInsets.all(RkSpace.g), child: Text('Esta grabación ya no está en tu agenda.', style: RkType.body.copyWith(color: c.texto2))),
        _ => const RkEsqueleto(filas: 4),
      },
    );
  }

  Widget _ficha(BuildContext context, Grabacion g, Map<String, PersonaEquipo> equipo) {
    final c = RkColors.of(context);
    final puede = sePuedeResponder(g, reloj());
    final gente = [for (final id in g.equipo) ?equipo[id]];
    return ListView(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 20, RkSpace.g, 20),
        child: Row(children: [
          BloqueFecha(g.inicio, color: RkColors.amarillo, ancho: 88, tamDia: 48, abajo: diaCorto(g.inicio).split(' ').first),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mayus(horaCorta(g.inicio)), style: RkType.display(34).copyWith(color: c.texto)),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 4, children: [
                DatoIcono(Symbols.timer_sharp, g.duracion.replaceAll(' h', ' horas')),
                if ((g.lugar ?? '').isNotEmpty) DatoIcono(Symbols.location_on_sharp, g.lugar!),
              ]),
            ]),
          ),
        ]),
      ),
      if (g.estado != 'programada')
        _nota(context, 'Esta grabación está ${nombreEstadoGrabacion(g.estado).toLowerCase()}.')
      else if (g.confirmo)
        _nota(context, '✓ Confirmaste tu asistencia.', ok: true)
      else if (g.pideOtraFecha)
        _nota(context, 'Pediste otra fecha${(g.notaCliente ?? '').isEmpty ? '' : ': “${g.notaCliente}”'}. Te escribimos para acordarla.'),
      RkAcciones([
        RkAccion('Cómo llegar', Symbols.near_me_sharp, () => Abrir.mapa(g.paraMapa)),
        if (puede && !g.pideOtraFecha) RkAccion('Otra fecha', Symbols.event_repeat_sharp, _enviando ? () {} : _otraFecha),
        if (puede && g.respuesta == null) RkAccion('Confirmo', Symbols.check_sharp, _enviando ? () {} : () => _responder('confirmada'), principal: true),
      ]),
      if ((g.direccion ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
          child: Text(g.direccion!, style: RkType.small.copyWith(color: c.texto2)),
        ),
      if (gente.isNotEmpty) ...[
        _titulo(context, 'Quién va'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
          child: Wrap(spacing: 16, runSpacing: 12, children: [
            for (final p in gente)
              Column(mainAxisSize: MainAxisSize.min, children: [
                _AvatarGrande(p),
                const SizedBox(height: 6),
                Text(p.primerNombre, style: RkType.small.copyWith(color: c.texto)),
              ]),
          ]),
        ),
      ],
      if (g.prepara.isNotEmpty) ...[
        _titulo(context, 'Ten listo', ayuda: 'toca para marcar'),
        Padding(padding: const EdgeInsets.symmetric(horizontal: RkSpace.g), child: _TenListo(grabacionId: g.id, cosas: g.prepara)),
      ],
      const SizedBox(height: 32),
    ]);
  }

  Widget _nota(BuildContext context, String texto, {bool ok = false}) {
    final c = RkColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.s2, border: Border.all(color: ok ? c.ok : c.linea)),
      child: Text(texto, style: RkType.small.copyWith(color: c.texto)),
    );
  }

  Widget _titulo(BuildContext context, String t, {String? ayuda}) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 28, RkSpace.g, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(mayus(t), style: RkType.display(24, height: .95).copyWith(color: c.texto))),
        if (ayuda != null) Text(ayuda.toUpperCase(), style: RkType.mono11.copyWith(color: c.texto3)),
      ]),
    );
  }
}

class _AvatarGrande extends StatelessWidget {
  const _AvatarGrande(this.p);
  final PersonaEquipo p;
  @override
  Widget build(BuildContext context) {
    final hex = p.color;
    final color = hex != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex) ? Color(int.parse('FF${hex.substring(1)}', radix: 16)) : RkColors.lila;
    return Container(
      width: 44,
      height: 44,
      color: color,
      alignment: Alignment.center,
      child: Text(p.iniciales, style: RkType.mono12.copyWith(fontWeight: FontWeight.w600, color: RkColors.navy)),
    );
  }
}

/// «Ten listo»: cada cosa es un recuadro que se toca para marcar. Se recuerda en el teléfono
/// (como portal.js lo recuerda en el navegador con la clave `rakun:prep:id-i`).
class _TenListo extends ConsumerStatefulWidget {
  const _TenListo({required this.grabacionId, required this.cosas});
  final String grabacionId;
  final List<String> cosas;
  @override
  ConsumerState<_TenListo> createState() => _TenListoState();
}

class _TenListoState extends ConsumerState<_TenListo> {
  String _clave(int i) => 'rakun:prep:${widget.grabacionId}-$i';

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final prefs = ref.watch(prefsProvider);
    return LayoutBuilder(builder: (_, k) {
      final ancho = (k.maxWidth - 16) / 3;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < widget.cosas.length; i++)
          Builder(builder: (_) {
            final hecho = prefs.getBool(_clave(i)) ?? false;
            return Semantics(
              checked: hecho,
              label: widget.cosas[i],
              excludeSemantics: true,
              child: Material(
                color: hecho ? c.ok : Colors.transparent,
                child: InkWell(
                  onTap: () async {
                    await prefs.setBool(_clave(i), !hecho);
                    setState(() {});
                  },
                  child: Container(
                    width: ancho,
                    constraints: const BoxConstraints(minHeight: 96),
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
                    decoration: hecho ? null : BoxDecoration(border: Border.all(color: c.linea2)),
                    child: Column(children: [
                      Icon(hecho ? Symbols.check_circle_sharp : Symbols.radio_button_unchecked_sharp, size: 28, color: hecho ? c.okSobre : c.texto2),
                      const SizedBox(height: 8),
                      Text(widget.cosas[i], textAlign: TextAlign.center, style: RkType.small.copyWith(fontSize: 13, color: hecho ? c.okSobre : c.texto)),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ]);
    });
  }
}
