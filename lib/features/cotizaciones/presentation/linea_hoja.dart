import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../domain/calculo.dart';
import '../domain/fuentes.dart';
import '../domain/js.dart';
import '../domain/piezas.dart';

/// Editar una línea: concepto, detalle (sale en el recibo), cantidad, unidad y valor; y en un plan de
/// Redes, «Cambiar partes del plan» (quote-plan.js). Cambia la línea en su sitio y avisa con alCambiar.
/// Devuelve true si hay que quitarla.
Future<bool?> mostrarLinea(BuildContext context, {required Map<String, dynamic> linea, required Fuentes fuentes, required bool editar, required VoidCallback alCambiar}) =>
    mostrarHoja<bool>(context, titulo: '${linea['name']}'.isEmpty ? 'Línea' : '${linea['name']}', cuerpo: _Linea(l: linea, fu: fuentes, editar: editar, alCambiar: alCambiar));

class _Linea extends StatefulWidget {
  const _Linea({required this.l, required this.fu, required this.editar, required this.alCambiar});
  final Map<String, dynamic> l;
  final Fuentes fu;
  final bool editar;
  final VoidCallback alCambiar;

  @override
  State<_Linea> createState() => _LineaState();
}

String _firma(num n) => n > 0 ? '+${pesos(n)}' : n < 0 ? '−${pesos(-n)}' : pesos(0);

class _LineaState extends State<_Linea> {
  late final l = widget.l;
  late final _nombre = TextEditingController(text: '${l['name'] ?? ''}');
  late final _detalle = TextEditingController(text: '${l['detail'] ?? ''}');
  late final _cant = TextEditingController(text: '${limpio(nFinito(l['qty']))}'.replaceAll('.', ','));
  late final _unidad = TextEditingController(text: '${l['unit'] ?? ''}');
  late final _precio = TextEditingController(text: jsVerdad(l['price']) ? pesos(nFinito(l['price'])).substring(1) : '');
  bool _partes = false;

  @override
  void dispose() {
    for (final c in [_nombre, _detalle, _cant, _unidad, _precio]) {
      c.dispose();
    }
    super.dispose();
  }

  void _cambio() {
    setState(() {});
    widget.alCambiar();
  }

  /// Tras cambiar partes del plan, el precio de la línea lo pone el plan.
  void _plan(void Function() f) {
    f();
    _precio.text = pesos(nFinito(l['price'])).substring(1);
    _cambio();
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final e = widget.editar;
    final pz = widget.fu.piezas;
    final pzl = l['pz'] as Map<String, dynamic>?;
    Widget rotulo(String s) => Padding(padding: const EdgeInsets.only(bottom: 6, top: 12), child: Text(mayus(s), style: RkType.mono11.copyWith(color: c.texto3)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      rotulo('Concepto'),
      TextField(controller: _nombre, enabled: e, textCapitalization: TextCapitalization.sentences, onChanged: (v) {
        l['name'] = v;
        widget.alCambiar();
      }),
      rotulo('Detalle · se ve en el recibo'),
      TextField(controller: _detalle, enabled: e, maxLines: 2, textCapitalization: TextCapitalization.sentences, onChanged: (v) {
        l['detail'] = v;
        widget.alCambiar();
      }),
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            rotulo('Cantidad'),
            TextField(
              controller: _cant,
              enabled: e,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) {
                // `Math.max(0, Number(v.replace(',', '.')) || 0)`
                final x = n0(v.replaceFirst(',', '.'));
                l['qty'] = limpio(x < 0 ? 0 : x);
                _cambio();
              },
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [rotulo('Unidad'), TextField(controller: _unidad, enabled: e, onChanged: (v) {
        l['unit'] = v;
        widget.alCambiar();
      })])),
      ]),
      rotulo(pzl != null ? 'Valor unitario · sale del plan y sus cambios' : 'Valor unitario'),
      TextField(
        controller: _precio,
        enabled: e,
        readOnly: pzl != null,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(prefixText: '\$ '),
        onChanged: (v) {
          l['price'] = limpio(n0(v.replaceAll(RegExp(r'\D'), '')));
          _cambio();
        },
      ),
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [Expanded(child: Text('TOTAL DE LA LÍNEA', style: RkType.mono11.copyWith(color: c.texto3))), Text(pesos(totalLinea(l)), style: RkType.cifra.copyWith(color: c.texto))]),
      ),
      if (pzl != null) ...[
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => setState(() => _partes = !_partes),
          icon: Icon(_partes ? Symbols.expand_less_sharp : Symbols.tune_sharp, size: 20),
          label: Text(() {
            final ch = (l['changes'] as List?) ?? const [];
            final suma = ch.fold<num>(0, (s, x) => s + ((x as Map)['amount'] as num));
            return ch.isEmpty ? 'CAMBIAR PARTES DEL PLAN' : 'PARTES DEL PLAN · ${ch.length} ${ch.length == 1 ? 'CAMBIO' : 'CAMBIOS'} · ${_firma(suma)}';
          }()),
        ),
        if (_partes) _Partes(l: l, pz: pz, carta: widget.fu.carta, editar: e, alCambiar: _plan),
      ],
      if (e) ...[
        const SizedBox(height: 20),
        OutlinedButton.icon(onPressed: () => Navigator.pop(context, true), icon: const Icon(Symbols.delete_sharp, size: 20), label: const Text('QUITAR LÍNEA')),
      ],
    ]);
  }
}

/// El panel de piezas del plan (planPartsHTML / wirePlanParts).
class _Partes extends StatelessWidget {
  const _Partes({required this.l, required this.pz, required this.carta, required this.editar, required this.alCambiar});
  final Map<String, dynamic> l;
  final Map<String, dynamic> pz;
  final List<Item> carta;
  final bool editar;
  final void Function(void Function()) alCambiar;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final pzl = l['pz'] as Map<String, dynamic>;
    final partes = (pzl['parts'] as List).cast<Map<String, dynamic>>();
    final extras = ((pzl['adds'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final cambios = ((l['changes'] as List?) ?? const []).cast<Map>();

    Widget cantidad(int q, void Function(int) poner) => Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: 'Menos', onPressed: !editar || q <= 1 ? null : () => poner(q - 1), icon: const Icon(Symbols.remove_sharp, size: 20)),
          Text('$q', style: RkType.mono12.copyWith(color: c.texto)),
          IconButton(tooltip: 'Más', onPressed: !editar || q >= 99 ? null : () => poner(q + 1), icon: const Icon(Symbols.add_sharp, size: 20)),
        ]);

    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(border: Border.all(color: c.linea2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var k = 0; k < partes.length; k++)
          () {
            final x = partes[k];
            final o = x['o'] as Map;
            final clave = '${x['k']}';
            final off = jsVerdad(x['off']);
            final cambiada = off || x['k'] != o['k'] || x['q'] != o['q'];
            final alts = alternativas(pz, clave);
            final q = n0(x['q']).toInt();
            return Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea)), color: cambiada ? c.s2 : null),
              child: Row(children: [
                Expanded(
                  child: InkWell(
                    onTap: !editar || off || alts.length < 2
                        ? null
                        : () async {
                            final nueva = await elegirEnHoja<String>(context, titulo: 'Cambiar la pieza', opciones: [for (final a in alts) (a, nombrePieza(pz, a))], actual: clave);
                            if (nueva != null) alCambiar(() => cambiarPieza(l, k, nueva, pz));
                          },
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        nombrePieza(pz, clave) + (alts.length > 1 && !off ? ' ▾' : ''),
                        style: RkType.small.copyWith(color: off ? c.texto3 : c.texto, decoration: off ? TextDecoration.lineThrough : null),
                      ),
                      Text(off ? '—' : (n0(x['p']) > 0 ? pesos(n0(x['q']) * n0(x['p'])) : 'incluido'), style: RkType.mono11.copyWith(color: c.texto2)),
                    ]),
                  ),
                ),
                if (esContable(pz, clave) && !off) cantidad(q, (v) => alCambiar(() => cambiarCantidad(l, k, v, pz))) else if (q > 1) Text('× $q', style: RkType.mono11.copyWith(color: c.texto2)),
                if (off || cambiada)
                  IconButton(tooltip: 'Dejar como venía', onPressed: !editar ? null : () => alCambiar(() => deshacerPieza(l, k, pz)), icon: const Icon(Symbols.undo_sharp, size: 20))
                else
                  IconButton(tooltip: 'Quitar ${nombrePieza(pz, clave)}', onPressed: !editar ? null : () => alCambiar(() => quitarPieza(l, k, pz)), icon: const Icon(Symbols.close_sharp, size: 20)),
              ]),
            );
          }(),
        for (var k = 0; k < extras.length; k++)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('+ ${extras[k]['name']}', style: RkType.small.copyWith(color: c.texto)),
                  Text('${pesos(n0(extras[k]['qty']) * n0(extras[k]['price']))} · precio de la carta', style: RkType.mono11.copyWith(color: c.texto2)),
                ]),
              ),
              cantidad(n0(extras[k]['qty']).toInt(), (v) => alCambiar(() => cantidadExtra(l, k, v, pz))),
              IconButton(tooltip: 'Quitar ${extras[k]['name']}', onPressed: !editar ? null : () => alCambiar(() => quitarExtra(l, k, pz)), icon: const Icon(Symbols.close_sharp, size: 20)),
            ]),
          ),
        TextButton.icon(
          onPressed: !editar
              ? null
              : () async {
                  final opciones = [for (var i = 0; i < carta.length; i++) if (carta[i].precio > 0) (i, '${carta[i].grupo} · ${carta[i].nombre} · ${pesos(carta[i].precio)}')];
                  final i = await elegirEnHoja<int>(context, titulo: 'Agregar extra', opciones: opciones, ayuda: 'De la carta del club, con su precio.');
                  if (i != null) alCambiar(() => agregarExtra(l, {'name': carta[i].nombre, 'price': limpio(carta[i].precio)}, pz));
                },
          icon: const Icon(Symbols.add_sharp, size: 20),
          label: const Text('AGREGAR EXTRA'),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          color: c.s2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _fila(context, 'Plan publicado', pesos(n0(pzl['base']))),
            for (final ch in cambios) _fila(context, '${ch['t']}', _firma(ch['amount'] as num)),
            const SizedBox(height: 4),
            _fila(context, 'Este plan queda en', '${pesos(n0(l['price']))} / mes', fuerte: true),
            if (cambios.isNotEmpty) Text('En el recibo va el nombre del plan y solo estos cambios', style: RkType.mono11.copyWith(color: c.texto3)),
          ]),
        ),
      ]),
    );
  }

  Widget _fila(BuildContext context, String a, String b, {bool fuerte = false}) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(a, style: (fuerte ? RkType.bodyMedio : RkType.small).copyWith(color: c.texto))),
        Text(b, style: RkType.mono12.copyWith(color: c.texto)),
      ]),
    );
  }
}
