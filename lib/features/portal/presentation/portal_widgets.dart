/// Piezas visuales del portal, variante B aprobada (design/proto/portal-b.css):
/// recuadros contorneados, el color solo en el ícono pequeño, encabezados numerados,
/// línea de tiempo con puntos y bloques de fecha. Radio 0, líneas de 1 px.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/fechas.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../domain/portal.dart';

/* ---------- íconos y colores ---------- */
const iconoEtapa = <String, IconData>{
  'Estrategia': Symbols.lightbulb_sharp,
  'Guiones': Symbols.edit_note_sharp,
  'Grabación': Symbols.videocam_sharp,
  'Edición': Symbols.movie_edit_sharp,
  'Revisión': Symbols.rate_review_sharp,
  'Publicación': Symbols.send_sharp,
  'Preproducción': Symbols.checklist_sharp,
  'Rodaje': Symbols.videocam_sharp,
  'Postproducción': Symbols.movie_edit_sharp,
  'Brief': Symbols.description_sharp,
  'Wireframe': Symbols.dashboard_sharp,
  'Diseño': Symbols.palette_sharp,
  'Desarrollo': Symbols.code_sharp,
  'Pruebas': Symbols.bug_report_sharp,
  'Lanzamiento': Symbols.rocket_launch_sharp,
};

/// Formato de pieza → (ícono, color). Colores de FORMATS en content.js.
(IconData, Color) formatoVisual(String f) => switch (f) {
      'reel' => (Symbols.movie_sharp, RkColors.rosa),
      'carrusel' => (Symbols.view_carousel_sharp, RkColors.azul),
      'historias' => (Symbols.amp_stories_sharp, RkColors.amarillo),
      'anuncio' => (Symbols.campaign_sharp, RkColors.propuesta),
      'video_largo' => (Symbols.smart_display_sharp, RkColors.lila),
      _ => (Symbols.image_sharp, RkColors.lila),
    };

/// Estado de pieza → ícono (y si es «te toca»).
IconData iconoEstadoPieza(String e) => switch (e) {
      'por_aprobar' => Symbols.hourglass_top_sharp,
      'cambios' => Symbols.edit_sharp,
      'aprobada' => Symbols.check_sharp,
      'programada' => Symbols.schedule_sharp,
      'publicada' => Symbols.public_sharp,
      _ => Symbols.draft_sharp,
    };

/// Carpeta de documento → (ícono, color del cuadrito).
(IconData, Color) carpetaVisual(String k) => switch (k) {
      'estrategia' => (Symbols.lightbulb_sharp, RkColors.lila),
      'contrato' => (Symbols.contract_sharp, RkColors.rosa),
      'recibo' => (Symbols.receipt_long_sharp, RkColors.lila),
      'guion' => (Symbols.edit_note_sharp, RkColors.amarillo),
      'brief' => (Symbols.description_sharp, RkColors.lila),
      'entregable' => (Symbols.inventory_2_sharp, RkColors.azul),
      'reporte' => (Symbols.bar_chart_sharp, RkColors.azul),
      'material' => (Symbols.photo_library_sharp, RkColors.azul),
      _ => (Symbols.apps_sharp, RkColors.lila),
    };

/// Cuadrito de color con el ícono en tinta navy (el único lugar con color de relleno).
class CuadroIcono extends StatelessWidget {
  const CuadroIcono(this.icono, {super.key, required this.color, this.lado = 44, this.tam = 26});
  final IconData icono;
  final Color color;
  final double lado, tam;

  @override
  Widget build(BuildContext context) => Container(
        width: lado,
        height: lado,
        color: color,
        alignment: Alignment.center,
        child: Icon(icono, size: tam, color: RkColors.navy, fill: 1),
      );
}

/* ---------- encabezado numerado de bloque (01 · Te toca) ---------- */
class EncabezadoBloque extends StatelessWidget {
  const EncabezadoBloque({super.key, required this.numero, required this.titulo, required this.icono, required this.color, this.cuenta, this.accion, this.onAccion});
  final String numero, titulo;
  final IconData icono;
  final Color color;
  final int? cuenta;
  final String? accion;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 20, RkSpace.g - 4, 14),
        child: Row(children: [
          CuadroIcono(icono, color: color, lado: 32, tam: 20),
          const SizedBox(width: 10),
          Text(numero, style: RkType.mono12.copyWith(fontWeight: FontWeight.w600, color: c.esClaro ? c.texto : RkColors.rosa)),
          const SizedBox(width: 10),
          Expanded(child: Text(mayus(titulo), style: RkType.display(24, height: .95).copyWith(color: c.texto))),
          if (accion != null)
            TextButton.icon(
              onPressed: onAccion,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Symbols.chevron_right_sharp, size: 20),
              label: Text(accion!.toUpperCase(), style: RkType.mono12.copyWith(color: c.texto2)),
            )
          else if (cuenta != null)
            Container(
              constraints: const BoxConstraints(minWidth: 26),
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: c.linea2)),
              child: Text('$cuenta', style: RkType.mono12.copyWith(fontWeight: FontWeight.w600, color: c.texto)),
            ),
        ]),
      ),
    );
  }
}

/// Bloque del Inicio: línea arriba y aire; el «alterno» va sobre otro tono (Tus proyectos).
class Bloque extends StatelessWidget {
  const Bloque({super.key, required this.children, this.alterno = false});
  final List<Widget> children;
  final bool alterno;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: EdgeInsets.only(top: 4, bottom: alterno ? 20 : 28),
      decoration: BoxDecoration(
        color: alterno ? (c.esClaro ? c.s2 : c.s1) : null,
        border: alterno ? null : Border(top: BorderSide(color: c.linea2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/* ---------- recuadro de acción contorneado ---------- */
class Recuadro extends StatelessWidget {
  const Recuadro({super.key, required this.icono, required this.color, required this.titulo, this.detalle, this.onTap, this.destacado = false, this.relleno = false, this.flecha = false});
  final IconData icono;
  final Color color;
  final String titulo;
  final String? detalle;
  final VoidCallback? onTap;
  final bool destacado; // borde rosa de 2 px: lo primero que hay que hacer
  final bool relleno; // rosa entero (solo «Pide una reunión»)
  final bool flecha; // recuadro ancho con flecha

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final tinta = relleno ? RkColors.navy : c.texto;
    final cuerpo = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(mayus(titulo), style: RkType.display(flecha ? 20 : 22, height: .9).copyWith(color: tinta)),
      if (detalle != null) ...[
        const SizedBox(height: 6),
        Text(detalle!.toUpperCase(), style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: relleno ? RkColors.navy : c.texto2)),
      ],
    ]);
    return Semantics(
      button: onTap != null,
      label: [titulo, ?detalle].join(', '),
      excludeSemantics: true,
      child: Material(
        color: relleno ? RkColors.rosa : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: relleno
                ? null
                : BoxDecoration(border: Border.all(color: destacado ? RkColors.rosa : c.linea2, width: destacado ? 2 : 1)),
            child: flecha
                ? Row(children: [Expanded(child: cuerpo), Icon(Symbols.chevron_right_sharp, color: tinta)])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CuadroIcono(icono, color: color),
                    const SizedBox(height: 14),
                    cuerpo,
                  ]),
          ),
        ),
      ),
    );
  }
}

/* ---------- línea de tiempo del proyecto ---------- */
class LineaDeTiempo extends StatelessWidget {
  const LineaDeTiempo({super.key, required this.etapas, required this.actual});
  final List<String> etapas;
  final int actual;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      label: 'Etapa ${actual + 1} de ${etapas.length}: ${etapas.isEmpty ? '' : etapas[actual]}',
      excludeSemantics: true,
      child: SizedBox(
        height: 48,
        child: Row(children: [
          for (var i = 0; i < etapas.length; i++)
            Expanded(
              child: Stack(alignment: Alignment.center, children: [
                if (i > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: .5,
                      child: i <= actual ? Container(height: 2, color: c.texto2) : _Punteada(color: c.linea2),
                    ),
                  ),
                if (i < etapas.length - 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerRight,
                      widthFactor: .5,
                      child: i < actual ? Container(height: 2, color: c.texto2) : _Punteada(color: c.linea2),
                    ),
                  ),
                _Punto(icono: iconoEtapa[etapas[i]] ?? Symbols.circle_sharp, estado: i < actual ? -1 : (i == actual ? 0 : 1)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto({required this.icono, required this.estado});
  final IconData icono;
  final int estado; // -1 hecha · 0 ahora · 1 falta

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final ahora = estado == 0;
    final lado = ahora ? 44.0 : 32.0;
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ahora ? RkColors.rosa : (estado < 0 ? c.texto2 : c.fondo),
        border: estado > 0 ? Border.all(color: c.linea2, width: 2) : null,
      ),
      child: Icon(icono, size: ahora ? 24 : 18, color: ahora ? RkColors.navy : (estado < 0 ? c.fondo : c.texto3)),
    );
  }
}

class _Punteada extends StatelessWidget {
  const _Punteada({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, k) {
        final n = (k.maxWidth / 5).floor();
        return Row(children: [for (var i = 0; i < n; i++) Container(width: 2, height: 2, margin: const EdgeInsets.only(right: 3), color: color)]);
      });
}

/// Tarjeta de proyecto con su línea de tiempo («2/6», ahora, entrega).
class TarjetaProyecto extends StatelessWidget {
  const TarjetaProyecto(this.p, {super.key});
  final ProyectoCliente p;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final mundo = Mundo.desde(p.mundo) ?? Mundo.marca;
    final etapas = p.etapas;
    return Container(
      margin: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.fondo, border: Border.all(color: c.linea)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 8, height: 8, color: mundo.color),
                const SizedBox(width: 6),
                Flexible(child: Text([mundo.nombre.toUpperCase(), if (p.enPausa) 'EN PAUSA'].join(' · '), style: RkType.mono11.copyWith(color: c.texto2))),
              ]),
              const SizedBox(height: 8),
              Text(mayus(p.nombre), maxLines: 2, overflow: TextOverflow.ellipsis, style: RkType.display(26, height: .92).copyWith(color: c.texto)),
            ]),
          ),
          if (etapas.isNotEmpty)
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${p.indiceEtapa + 1}', style: RkType.display(36, height: .8).copyWith(color: RkColors.rosa)),
                TextSpan(text: '/${etapas.length}', style: RkType.mono12.copyWith(fontSize: 14, color: c.texto3)),
              ]),
            ),
        ]),
        if (etapas.isNotEmpty) ...[
          const SizedBox(height: 18),
          LineaDeTiempo(etapas: etapas, actual: p.indiceEtapa),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(etapas.first.toUpperCase(), style: RkType.mono11.copyWith(color: c.texto3)),
            Text(etapas.last.toUpperCase(), style: RkType.mono11.copyWith(color: c.texto3)),
          ]),
        ],
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('AHORA ', style: RkType.mono12.copyWith(color: c.texto3)),
          Flexible(child: Text(mayus(p.etapaActual), style: RkType.display(20, height: 1).copyWith(color: c.texto))),
        ]),
        if (p.fin != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Icon(Symbols.flag_sharp, size: 18, color: c.texto2),
            const SizedBox(width: 8),
            Text('Entrega · ${fechaCorta(p.fin!)}', style: RkType.mono12.copyWith(color: c.texto2)),
          ]),
        ],
      ]),
    );
  }
}

/* ---------- bloque de fecha (hoja de calendario) ---------- */
class BloqueFecha extends StatelessWidget {
  const BloqueFecha(this.fecha, {super.key, this.color, this.abajo, this.ancho = 64, this.tamDia = 32});
  final DateTime? fecha;
  final Color? color; // null = tinta del tema (blanco en oscuro, navy en claro)
  final String? abajo;
  final double ancho, tamDia;

  static const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final f = fecha;
    final fondo = f == null ? Colors.transparent : (color ?? c.texto);
    final tinta = f == null ? c.texto2 : (color == null ? c.fondo : RkColors.navy);
    return Container(
      width: ancho,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: fondo, border: f == null ? Border.all(color: c.linea2) : null),
      child: Column(children: [
        Text(f == null ? '?' : '${f.day}', style: RkType.display(tamDia, height: .9).copyWith(color: tinta)),
        const SizedBox(height: 4),
        Text((abajo ?? (f == null ? 'fecha' : _meses[f.month - 1])).toUpperCase(), style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: tinta)),
      ]),
    );
  }
}

/// Dato con ícono en mono («◷ 3:00 p. m.»).
class DatoIcono extends StatelessWidget {
  const DatoIcono(this.icono, this.texto, {super.key, this.color});
  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final col = color ?? c.texto2;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icono, size: 16, color: col),
      const SizedBox(width: 4),
      Flexible(child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.mono12.copyWith(color: col))),
    ]);
  }
}

/// Fila de evento: bloque de fecha + título + datos.
class FilaEvento extends StatelessWidget {
  const FilaEvento({super.key, required this.fecha, required this.titulo, required this.datos, this.colorFecha, this.abajoFecha, this.onTap, this.final_});
  final DateTime? fecha;
  final String titulo;
  final List<Widget> datos;
  final Color? colorFecha;
  final String? abajoFecha;
  final VoidCallback? onTap;
  final Widget? final_;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, 8, 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            BloqueFecha(fecha, color: colorFecha, abajo: abajoFecha),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: RkType.bodyMedio.copyWith(fontSize: 17, color: c.texto)),
                const SizedBox(height: 6),
                Wrap(spacing: 12, runSpacing: 4, children: datos),
              ]),
            ),
            final_ ?? (onTap == null ? const SizedBox.shrink() : Icon(Symbols.chevron_right_sharp, size: 28, color: c.texto3)),
          ]),
        ),
      ),
    );
  }
}

/// Botón grande de decisión (Aprobar / Cambiar): ícono y palabra en una fila.
class BotonDecision extends StatelessWidget {
  const BotonDecision({super.key, required this.icono, required this.texto, required this.onTap, this.principal = false});
  final IconData icono;
  final String texto;
  final VoidCallback? onTap;
  final bool principal;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final tinta = principal ? RkColors.navy : c.texto;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: principal ? (onTap == null ? RkColors.rosa.withValues(alpha: .5) : RkColors.rosa) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 56,
            decoration: principal ? null : BoxDecoration(border: Border.all(color: c.linea2)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icono, size: 22, color: tinta),
              const SizedBox(width: 10),
              Text(texto.toUpperCase(), style: RkType.boton.copyWith(color: tinta)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// «3:00 p. m.» de una fecha (o vacío).
String hora(DateTime? d) => d == null ? '' : horaCorta(d);
