import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/navegacion/shell.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tokens.dart';
import '../data/portal_repo.dart';

/// Barra del portal: fija, 5 destinos (el cliente no tiene permisos variables).
const destinosPortal = <(String ruta, String etiqueta, IconData icono)>[
  ('/portal', 'Inicio', Symbols.home_sharp),
  ('/portal/parrilla', 'Parrilla', Symbols.grid_view_sharp),
  ('/portal/agenda', 'Agenda', Symbols.calendar_month_sharp),
  ('/portal/documentos', 'Documentos', Symbols.folder_open_sharp),
  ('/portal/cuenta', 'Cuenta', Symbols.person_sharp),
];

class PortalShell extends ConsumerWidget {
  const PortalShell({super.key, required this.ubicacion, required this.child});
  final String ubicacion;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(enVivoProvider); // el cliente también recibe en vivo (solo lo suyo, por RLS)
    final cortado = ref.watch(sinConexionProvider);
    final desde = ref.watch(enVivoProvider.select((s) => s.desde));
    final porAprobar = ref.watch(portalPorAprobarProvider).value?.length ?? 0;
    var actual = destinosPortal.lastIndexWhere((d) => ubicacion == d.$1 || ubicacion.startsWith('${d.$1}/'));
    if (actual < 0) actual = 0;
    final abajo = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: cortado
          ? Column(children: [
              SafeArea(bottom: false, child: RkSinConexion(desde: desde == null ? 'hace un momento' : horaCorta(desde))),
              Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
            ])
          : child,
      bottomNavigationBar: Container(
        color: RkColors.noche,
        padding: EdgeInsets.only(bottom: abajo),
        child: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0x24FFFFFF)))),
          child: SizedBox(
            height: RkSpace.barra,
            child: Row(children: [
              for (var i = 0; i < destinosPortal.length; i++)
                Expanded(
                  child: RkItemBarra(
                    etiqueta: destinosPortal[i].$2,
                    icono: destinosPortal[i].$3,
                    activo: i == actual,
                    aviso: i == 1 ? porAprobar : 0,
                    onTap: () => context.go(destinosPortal[i].$1),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
