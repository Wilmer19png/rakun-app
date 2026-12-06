import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/supabase/sesion.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../mas/presentation/mas_page.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'agenda_portal_page.dart';
import 'portal_widgets.dart';

/// Cuenta del cliente: quién es, cómo escribirnos, quién está a cargo, apariencia, clave y salir.
class CuentaPortalPage extends ConsumerWidget {
  const CuentaPortalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final perfil = ref.watch(perfilProvider).value;
    final cliente = ref.watch(miClienteProvider).value;
    final equipo = ref.watch(portalEquipoProvider).value ?? const {};
    final proyectos = ref.watch(portalProyectosProvider).value?.valor ?? const [];
    final aCargo = {for (final p in proyectos) ?equipo[p.aCargo]}.toList();
    final nombre = (perfil?.nombre ?? '').trim().isEmpty ? (perfil?.email ?? '') : perfil!.nombre;
    final top = MediaQuery.paddingOf(context).top;

    return ListView(padding: EdgeInsets.only(top: top), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 32, RkSpace.g, 24),
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            color: RkColors.amarillo,
            alignment: Alignment.center,
            child: Text(iniciales(nombre), style: RkType.mono12.copyWith(fontSize: 20, fontWeight: FontWeight.w600, color: RkColors.navy)),
          ),
          const SizedBox(height: 12),
          Text(mayus(nombre), textAlign: TextAlign.center, style: RkType.display(34).copyWith(color: c.texto)),
          if ((cliente?.empresa ?? cliente?.nombre ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(cliente!.empresa ?? cliente.nombre, textAlign: TextAlign.center, style: RkType.mono12.copyWith(color: c.texto3)),
          ],
        ]),
      ),
      _titulo(context, 'Escríbenos'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
        child: Row(children: [
          Expanded(child: _Contacto(icono: Symbols.chat_sharp, color: RkColors.rosa, texto: 'WhatsApp', onTap: () => Abrir.whatsapp(whatsappRakun, texto: 'Hola RAKÜN, soy $nombre.'))),
          const SizedBox(width: 8),
          Expanded(child: _Contacto(icono: Symbols.mail_sharp, color: RkColors.amarillo, texto: 'Correo', onTap: () => Abrir.correo(correoRakun, asunto: 'Desde mi portal'))),
          const SizedBox(width: 8),
          Expanded(child: _Contacto(icono: Symbols.videocam_sharp, color: RkColors.azul, texto: 'Reunión', onTap: () => pedirReunion(context, ref))),
        ]),
      ),
      if (aCargo.isNotEmpty) ...[
        _titulo(context, 'A cargo'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
          child: Wrap(spacing: 16, runSpacing: 12, children: [
            for (final p in aCargo)
              Column(mainAxisSize: MainAxisSize.min, children: [
                RkAvatar(iniciales: p.iniciales, colorHex: p.color),
                const SizedBox(height: 6),
                Text(p.primerNombre, style: RkType.small.copyWith(color: c.texto)),
              ]),
          ]),
        ),
      ],
      const SizedBox(height: 16),
      const SelectorApariencia(), // trae su propio rótulo «Apariencia»
      RkFila(titulo: 'Cambiar contraseña', final_: Padding(padding: const EdgeInsets.only(right: 12), child: Icon(Symbols.password_sharp, color: c.texto3)), onTap: () => cambiarClaveHoja(context, ref)),
      RkFila(
        titulo: 'Salir',
        final_: Padding(padding: const EdgeInsets.only(right: 12), child: Icon(Symbols.logout_sharp, color: c.esClaro ? c.texto : RkColors.rosa)),
        onTap: () => ref.read(cuentaProvider).salir(),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(RkSpace.g, 20, RkSpace.g, 32),
        child: Text('RAKÜN Studio · portal del cliente', style: RkType.mono12.copyWith(color: c.texto3)),
      ),
    ]);
  }

  Widget _titulo(BuildContext context, String t) {
    final c = RkColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 28, RkSpace.g, 12),
      child: Text(mayus(t), style: RkType.display(24, height: .95).copyWith(color: c.texto)),
    );
  }
}

class _Contacto extends StatelessWidget {
  const _Contacto({required this.icono, required this.color, required this.texto, required this.onTap});
  final IconData icono;
  final Color color;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      button: true,
      label: texto,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 96,
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CuadroIcono(icono, color: color),
            const SizedBox(height: 10),
            Text(texto.toUpperCase(), style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto)),
          ]),
        ),
      ),
    );
  }
}
