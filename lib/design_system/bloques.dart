/// Bloques con encabezado numerado (01 · Te toca): nacieron en el portal del cliente (variante B,
/// 2026-11-30) y Wilmer pidió llevarlos al gestor para distinguir mejor las secciones.
/// Cuadrito de color con ícono, número, título Knuckle Down y contador o acción.
library;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'tipografia.dart';
import 'tokens.dart';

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
  const EncabezadoBloque({super.key, this.numero, required this.titulo, required this.icono, required this.color, this.cuenta, this.accion, this.onAccion});
  final String? numero; // null: sin número (secciones que no son una secuencia, p. ej. días)
  final String titulo;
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
          if (numero != null) ...[
          const SizedBox(width: 10),
          Text(numero!, style: RkType.mono12.copyWith(fontWeight: FontWeight.w600, color: c.esClaro ? c.texto : RkColors.rosa)),
          ],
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

/// Encabezado de bloque para listas largas (gestor): línea arriba, aire y una línea abajo que abre la lista.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion({super.key, this.numero, required this.titulo, required this.icono, required this.color, this.cuenta, this.accion, this.onAccion});
  final int? numero;
  final String titulo;
  final IconData icono;
  final Color color;
  final int? cuenta;
  final String? accion;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea2), bottom: BorderSide(color: c.linea))),
      child: EncabezadoBloque(
        numero: numero?.toString().padLeft(2, '0'),
        titulo: titulo,
        icono: icono,
        color: color,
        cuenta: cuenta,
        accion: accion,
        onAccion: onAccion,
      ),
    );
  }
}

/// Contador con ícono: cuadrito de color, número grande y qué es («2 · VENCIDOS»).
class Contador extends StatelessWidget {
  const Contador({super.key, required this.icono, required this.color, required this.n, required this.texto, this.destacado = false, this.onTap});
  final IconData icono;
  final Color color;
  final int n;
  final String texto;
  final bool destacado; // borde rosa: lo urgente
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      label: '$n $texto',
      button: onTap != null,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(border: Border.all(color: destacado ? RkColors.rosa : c.linea2, width: destacado ? 2 : 1)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CuadroIcono(icono, color: color, lado: 32, tam: 20),
            const SizedBox(height: 10),
            Text('$n', style: RkType.cifraGrande.copyWith(fontSize: 28, fontWeight: FontWeight.w600, color: c.texto, height: 1)),
            const SizedBox(height: 4),
            Text(texto.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto2)),
          ]),
        ),
      ),
    );
  }
}
