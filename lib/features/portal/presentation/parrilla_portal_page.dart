import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../parrillas/domain/pieza.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'portal_widgets.dart';

/// Parrilla del cliente (openParrilla de portal.js), en la variante B: muro de piezas del mes.
class ParrillaPortalPage extends ConsumerStatefulWidget {
  const ParrillaPortalPage({super.key});
  @override
  ConsumerState<ParrillaPortalPage> createState() => _ParrillaPortalPageState();
}

class _ParrillaPortalPageState extends ConsumerState<ParrillaPortalPage> {
  String? _proyecto;
  DateTime _mes = inicioDeMes(reloj());

  @override
  Widget build(BuildContext context) {
    final proyectos = ref.watch(portalProyectosProvider);
    final redes = (proyectos.value?.valor ?? const []).where((p) => p.mundo == 'marca').toList();
    final elegido = redes.where((p) => p.id == _proyecto).firstOrNull ?? redes.firstOrNull;

    return RefreshIndicator(
      onRefresh: () async => ref.read(revisionesProvider.notifier).subir(['posts']),
      child: CustomScrollView(slivers: [
        const RkBarraGrande(titulo: 'Tu parrilla'),
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!proyectos.hasValue && proyectos.hasError)
              RkError(mensaje: textoDeError(proyectos.error), onReintentar: () => ref.invalidate(portalProyectosProvider))
            else if (!proyectos.hasValue)
              const RkEsqueleto()
            else if (elegido == null)
              const RkVacio(antes: 'Aún no hay', rosa: 'piezas.', texto: 'Cuando arranquemos tu plan de contenido, aquí vas a ver cada pieza para aprobarla.')
            else ...[
              if (redes.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
                  child: RkCampoElegible(
                    texto: elegido.nombre,
                    onTap: () async {
                      final r = await elegirEnHoja<String>(context, titulo: 'Proyecto', opciones: [for (final p in redes) (p.id, p.nombre)], actual: elegido.id);
                      if (r != null) setState(() => _proyecto = r);
                    },
                  ),
                ),
              _Mes(
                mes: _mes,
                onCambiar: (n) => setState(() => _mes = sumarMeses(_mes, n)),
              ),
              _Muro(proyectoId: elegido.id, mes: _mes),
            ],
            const SizedBox(height: 32),
          ]),
        ),
      ]),
    );
  }
}

class _Mes extends StatelessWidget {
  const _Mes({required this.mes, required this.onCambiar});
  final DateTime mes;
  final ValueChanged<int> onCambiar;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
      child: Row(children: [
        IconButton(tooltip: 'Mes anterior', onPressed: () => onCambiar(-1), icon: const Icon(Symbols.chevron_left_sharp)),
        Expanded(child: Text(mayus(nombreMes(mes, hoy: reloj())), textAlign: TextAlign.center, style: RkType.hoja.copyWith(color: c.texto))),
        IconButton(tooltip: 'Mes siguiente', onPressed: () => onCambiar(1), icon: const Icon(Symbols.chevron_right_sharp)),
      ]),
    );
  }
}

class _Muro extends ConsumerWidget {
  const _Muro({required this.proyectoId, required this.mes});
  final String proyectoId;
  final DateTime mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final d = ref.watch(portalParrillaProvider((proyectoId, mes)));
    if (!d.hasValue) {
      return d.hasError
          ? RkError(mensaje: textoDeError(d.error), onReintentar: () => ref.invalidate(portalParrillaProvider((proyectoId, mes))))
          : const RkEsqueleto(filas: 3);
    }
    final piezas = d.value!.valor;
    final n = contarParrilla(piezas);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
        child: Row(children: [
          Expanded(child: _Cuenta(icono: Symbols.hourglass_top_sharp, color: RkColors.rosa, n: n.porAprobar, texto: 'por aprobar')),
          const SizedBox(width: 6),
          Expanded(child: _Cuenta(icono: Symbols.check_circle_sharp, color: c.ok, n: n.aprobadas, texto: 'aprobadas', soloIcono: true)),
          const SizedBox(width: 6),
          Expanded(child: _Cuenta(icono: Symbols.public_sharp, color: c.texto2, n: n.publicadas, texto: 'publicadas', soloIcono: true)),
        ]),
      ),
      if (piezas.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 24, RkSpace.g, 0),
          child: Text('Este mes todavía no tiene piezas para revisar.', style: RkType.body.copyWith(color: c.texto2)),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 28, RkSpace.g, 12),
          child: Row(children: [
            Expanded(child: Text('ASÍ SE VE TU MES', style: RkType.display(24, height: .95).copyWith(color: c.texto))),
            Text('${piezas.length} ${piezas.length == 1 ? 'PIEZA' : 'PIEZAS'}', style: RkType.mono11.copyWith(color: c.texto3)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 4 / 5,
            padding: EdgeInsets.zero, // sin el margen de la barra de estado
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final p in piezas) _Tarjeta(p)],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 16, RkSpace.g, 0),
          child: Wrap(spacing: 14, runSpacing: 8, children: [
            for (final f in {for (final p in piezas) p.formato})
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 12, height: 12, color: formatoVisual(f).$2),
                const SizedBox(width: 6),
                Text(nombreFormato(f), style: RkType.mono12.copyWith(color: c.texto2)),
              ]),
            for (final e in const ['por_aprobar', 'cambios', 'aprobada', 'publicada'])
              if (piezas.any((p) => p.estado == e))
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(iconoEstadoPieza(e), size: 16, color: c.texto2),
                  const SizedBox(width: 4),
                  Text(_nombreEstado(e), style: RkType.mono12.copyWith(color: c.texto2)),
                ]),
          ]),
        ),
      ],
    ]);
  }
}

String _nombreEstado(String e) => switch (e) {
      'por_aprobar' => 'Te toca',
      'cambios' => 'Pediste cambio',
      'aprobada' => 'Aprobada',
      'programada' => 'Programada',
      'publicada' => 'Publicada',
      _ => nombreEstadoPieza(e),
    };

class _Cuenta extends StatelessWidget {
  const _Cuenta({required this.icono, required this.color, required this.n, required this.texto, this.soloIcono = false});
  final IconData icono;
  final Color color;
  final int n;
  final String texto;
  final bool soloIcono; // ícono de color sin cuadrito (aprobadas, publicadas)

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      label: '$n $texto',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(border: Border.all(color: c.linea2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (soloIcono) SizedBox(height: 36, child: Icon(icono, size: 28, color: color, fill: 1)) else CuadroIcono(icono, color: color, lado: 36, tam: 22),
          const SizedBox(height: 10),
          Text('$n', style: RkType.cifraGrande.copyWith(fontSize: 30, fontWeight: FontWeight.w600, color: c.texto, height: 1)),
          const SizedBox(height: 4),
          Text(texto.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto2)),
        ]),
      ),
    );
  }
}

/// Una pieza en el muro: contorno, cuadrito de color con el ícono del formato, día y estado.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.p);
  final Pieza p;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final (icono, color) = formatoVisual(p.formato);
    final teToca = p.estado == 'por_aprobar';
    return Semantics(
      button: true,
      label: '${nombreFormato(p.formato)} ${p.titulo}, ${diaCorto(p.publica)}, ${_nombreEstado(p.estado)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => verPieza(context, p),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: teToca ? RkColors.rosa : c.linea2, width: teToca ? 2 : 1)),
          child: Stack(children: [
            Center(child: CuadroIcono(icono, color: color)),
            Positioned(left: 6, bottom: 6, child: Text(diaSemanaYNumero(p.publica).toUpperCase(), style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto))),
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 30,
                height: 30,
                color: teToca ? RkColors.rosa : null,
                alignment: Alignment.center,
                child: Icon(iconoEstadoPieza(p.estado), size: 18, color: teToca ? RkColors.navy : (p.estado == 'aprobada' ? c.ok : c.texto2)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Hoja de una pieza: vista previa, datos, texto y la decisión (Aprobar / Cambiar).
Future<void> verPieza(BuildContext context, Pieza p) => mostrarHoja<void>(context, titulo: p.titulo, cuerpo: _Pieza(p));

class _Pieza extends ConsumerStatefulWidget {
  const _Pieza(this.p);
  final Pieza p;
  @override
  ConsumerState<_Pieza> createState() => _PiezaState();
}

class _PiezaState extends ConsumerState<_Pieza> {
  bool _enviando = false;
  bool _verTexto = false;

  Future<void> _decidir(String decision, String nota) async {
    setState(() => _enviando = true);
    final nav = Navigator.of(context);
    final avisos = ScaffoldMessenger.of(context);
    try {
      await ref.read(portalRepoProvider).revisar(widget.p.id, decision, nota);
      ref.invalidate(portalPorAprobarProvider);
      ref.read(revisionesProvider.notifier).subir(['posts']);
      nav.pop();
      avisos.showSnackBar(SnackBar(content: Text(decision == 'aprobada' ? '¡Aprobada! Gracias' : 'Pedido enviado · el equipo ya lo ve')));
    } catch (e) {
      setState(() => _enviando = false);
      avisos.showSnackBar(SnackBar(content: Text(textoDeError(e))));
    }
  }

  Future<void> _cambiar() async {
    final nota = await pedirCambio(context);
    if (nota != null) await _decidir('cambios', nota);
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final p = widget.p;
    final (icono, color) = formatoVisual(p.formato);
    final medio = (p.estado == 'publicada' && (p.publicada ?? '').isNotEmpty) ? p.publicada! : (p.medio ?? '');
    final revisable = sePuedeRevisar(p.estado);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // vista previa: contorno y el ícono en cuadro de color
      Semantics(
        button: medio.isNotEmpty,
        child: InkWell(
          onTap: medio.isEmpty ? null : () => Abrir.enlace(medio),
          child: Container(
            height: 180,
            decoration: BoxDecoration(border: Border.all(color: c.linea2)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              CuadroIcono(medio.isEmpty ? icono : (p.estado == 'publicada' ? Symbols.public_sharp : Symbols.play_arrow_sharp), color: color, lado: 64, tam: 40),
              const SizedBox(height: 10),
              Text(
                medio.isEmpty ? 'AÚN SIN VIDEO O DISEÑO' : (p.estado == 'publicada' ? 'VER LA PUBLICACIÓN' : 'VER EL VIDEO O DISEÑO'),
                style: RkType.mono12.copyWith(fontWeight: FontWeight.w600, color: c.texto),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 16, runSpacing: 8, children: [
        DatoIcono(icono, nombreFormato(p.formato)),
        DatoIcono(Symbols.event_sharp, '${diaSemanaYNumero(p.publica)} · ${horaCorta(p.publica)}'),
        if (p.redes.isNotEmpty) DatoIcono(Symbols.share_sharp, p.redes.join(' · ')),
        DatoIcono(iconoEstadoPieza(p.estado), _nombreEstado(p.estado), color: p.estado == 'por_aprobar' && !c.esClaro ? RkColors.rosa : null),
      ]),
      if (p.estado == 'cambios' && (p.notaCliente ?? '').isNotEmpty) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.s2, border: Border.all(color: RkColors.rosa)),
          child: Text('Pediste: “${p.notaCliente}”. El equipo ya lo está ajustando.', style: RkType.small.copyWith(color: c.texto)),
        ),
      ],
      if ((p.texto ?? '').isNotEmpty || (p.textoAlterno ?? '').isNotEmpty) ...[
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero, minimumSize: const Size(0, 48)),
          onPressed: () => setState(() => _verTexto = !_verTexto),
          icon: Icon(_verTexto ? Symbols.expand_less_sharp : Symbols.expand_more_sharp, size: 20),
          label: Text(_verTexto ? 'OCULTAR EL TEXTO' : 'VER EL TEXTO DE LA PUBLICACIÓN', style: RkType.mono12.copyWith(color: c.texto2)),
        ),
        if (_verTexto) ...[
          if ((p.texto ?? '').isNotEmpty) Text(p.texto!, style: RkType.body.copyWith(color: c.texto)),
          if ((p.textoAlterno ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('PARA TIKTOK / YOUTUBE', style: RkType.mono11.copyWith(color: c.texto3)),
            const SizedBox(height: 4),
            Text(p.textoAlterno!, style: RkType.body.copyWith(color: c.texto)),
          ],
        ],
      ],
      if (revisable) ...[
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: BotonDecision(icono: Symbols.edit_sharp, texto: 'Cambiar', onTap: _enviando ? null : _cambiar)),
          const SizedBox(width: 8),
          Expanded(
            child: BotonDecision(
              icono: p.estado == 'aprobada' ? Symbols.check_sharp : Symbols.thumb_up_sharp,
              texto: p.estado == 'aprobada' ? 'Aprobada' : 'Aprobar',
              principal: true,
              onTap: _enviando || p.estado == 'aprobada' ? null : () => _decidir('aprobada', ''),
            ),
          ),
        ]),
      ],
    ]);
  }
}

/// Hoja «¿Qué cambiamos?»: atajos (texto, música, logo, fecha) + lo que quiera escribir.
/// Devuelve la nota lista para review_post, o null si cerró.
Future<String?> pedirCambio(BuildContext context) {
  final ctrl = TextEditingController();
  final atajos = <String>{};
  String? error;
  return mostrarHoja<String>(
    context,
    titulo: '¿Qué cambiamos?',
    cuerpo: StatefulBuilder(builder: (ctx, set) {
      final c = RkColors.of(ctx);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in atajosCambio)
            FilterChip(
              label: Text(a),
              selected: atajos.contains(a),
              onSelected: (v) => set(() => v ? atajos.add(a) : atajos.remove(a)),
            ),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: ctrl,
          maxLines: 3,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'CUÉNTANOS', hintText: 'Escribe aquí qué ajustar', counterText: ''),
        ),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: RkType.small.copyWith(color: c.texto))),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            final nota = notaDeCambio(atajos, ctrl.text);
            if (nota.isEmpty) return set(() => error = 'Cuéntanos qué te gustaría cambiar.');
            Navigator.pop(ctx, nota);
          },
          child: const Text('ENVIAR CAMBIO'),
        ),
      ]);
    }),
  ).whenComplete(ctrl.dispose);
}
