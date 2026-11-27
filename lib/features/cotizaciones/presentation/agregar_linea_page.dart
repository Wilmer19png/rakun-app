import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../domain/fuentes.dart';

/// «+ Agregar» de un bloque (el picker de la web) a pantalla completa: pestañas del mundo, buscador y
/// «Línea libre». Devuelve la línea elegida.
class AgregarLineaPage extends StatefulWidget {
  const AgregarLineaPage({super.key, required this.fuentes, required this.mundo, required this.titulo});
  final Fuentes fuentes;
  final String mundo, titulo;

  @override
  State<AgregarLineaPage> createState() => _AgregarLineaPageState();
}

class _AgregarLineaPageState extends State<AgregarLineaPage> {
  int _tab = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final tabs = widget.fuentes.pestanas[widget.mundo] ?? const [];
    final libre = _tab == tabs.length;
    final q = _q.trim().toLowerCase();
    final items = libre ? const <Item>[] : tabs[_tab].$2.where((it) => q.isEmpty || '${it.nombre} ${it.grupo} ${it.detalle ?? ''}'.toLowerCase().contains(q)).toList();

    return Scaffold(
      appBar: AppBar(title: Text('Agregar a ${widget.titulo}', overflow: TextOverflow.ellipsis)),
      body: Column(children: [
        SizedBox(
          height: 60,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RkSpace.g, vertical: 6), children: [
            for (var k = 0; k <= tabs.length; k++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(k == tabs.length ? 'Línea libre' : tabs[k].$1),
                  selected: k == _tab,
                  onSelected: (_) => setState(() => (_tab = k, _q = '')),
                ),
              ),
          ]),
        ),
        if (!libre)
          Padding(
            padding: const EdgeInsets.fromLTRB(RkSpace.g, 0, RkSpace.g, 8),
            child: TextField(
              key: ValueKey(_tab),
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(hintText: 'Buscar…', prefixIcon: Icon(Symbols.search_sharp)),
            ),
          ),
        Expanded(
          child: libre
              ? Padding(
                  padding: const EdgeInsets.all(RkSpace.g),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Agrega una línea en blanco y escribe lo que quieras: concepto, cantidad, unidad y valor.', style: RkType.body.copyWith(color: c.texto2)),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context, <String, dynamic>{'name': '', 'detail': '', 'source': 'libre', 'qty': 1, 'unit': '', 'price': 0}),
                      icon: const Icon(Symbols.add_sharp, size: 20),
                      label: const Text('LÍNEA LIBRE'),
                    ),
                  ]),
                )
              : items.isEmpty
                  ? Padding(padding: const EdgeInsets.all(RkSpace.g), child: Text('Nada con ese nombre.', style: RkType.body.copyWith(color: c.texto2)))
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final it = items[i];
                        final grupo = i == 0 || items[i - 1].grupo != it.grupo;
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (grupo) RkGrupo(it.grupo),
                          RkFila(
                            titulo: it.nombre,
                            onTap: () => Navigator.pop(context, it.comoLinea()),
                            subtitulo: (it.detalle ?? '').isEmpty ? null : Text(it.detalle!, maxLines: 2, overflow: TextOverflow.ellipsis),
                            final_: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(it.precio > 0 ? pesos(it.precio) : 'a cotizar', style: RkType.mono12.copyWith(color: it.precio > 0 ? c.texto : c.texto3)),
                            ),
                          ),
                        ]);
                      },
                    ),
        ),
        if (widget.mundo == 'produccion' && _tab == 0)
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(12), child: Text('Las tarifas base se editan en 09 Planes y precios → Producción.', style: RkType.mono11.copyWith(color: c.texto3)))),
      ]),
    );
  }
}
