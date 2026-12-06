import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/ojo/ojo.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'agenda_portal_page.dart';
import 'portal_widgets.dart';

/// Inicio del portal (variante B): 01 Te toca · 02 Tus proyectos · 03 Lo próximo · 04 ¿Hablamos?
class InicioPortalPage extends ConsumerWidget {
  const InicioPortalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final perfil = ref.watch(perfilProvider).value;
    final proyectos = ref.watch(portalProyectosProvider);
    final porAprobar = ref.watch(portalPorAprobarProvider).value ?? const [];
    final grabaciones = ref.watch(portalGrabacionesProvider).value?.valor ?? const [];
    final reuniones = ref.watch(portalReunionesProvider).value?.valor ?? const [];
    final ahora = reloj();
    final toca = teToca(piezas: porAprobar, grabaciones: grabaciones, ahora: ahora);
    final proximo = loProximo(grabaciones: grabaciones, reuniones: reuniones, ahora: ahora);
    final top = MediaQuery.paddingOf(context).top;
    // sin nada todavía: el ojo grande va en el estado vacío (no dos ojos en pantalla)
    final vacio = proyectos.hasValue && proyectos.value!.valor.isEmpty && toca.nada && proximo.isEmpty;

    return RefreshIndicator(
      onRefresh: () async => ref.read(revisionesProvider.notifier).subir(tablasEnVivo),
      child: ListView(padding: EdgeInsets.only(top: top), children: [
        // saludo
        Padding(
          padding: const EdgeInsets.fromLTRB(RkSpace.g, 20, RkSpace.g, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${diaCorto(ahora).toUpperCase()} · TU PORTAL', style: RkType.mono12.copyWith(color: c.texto2))),
              if (!vacio) const RakunOjo(ancho: 88),
            ]),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'HOLA, '),
                TextSpan(text: mayus(perfil?.primerNombre ?? ''), style: const TextStyle(color: RkColors.rosa)),
                const TextSpan(text: '.'),
              ]),
              style: RkType.saludo.copyWith(color: c.texto),
            ),
          ]),
        ),
        ...switch (proyectos) {
          AsyncData(:final value) when value.valor.isEmpty && toca.nada && proximo.isEmpty => [
              const RkVacio(antes: 'Estamos preparando', rosa: 'tu tablero.', texto: 'Muy pronto vas a ver aquí tu proyecto, tu parrilla y tus grabaciones.'),
            ],
          AsyncError(:final error) when !proyectos.hasValue => [
              RkError(mensaje: textoDeError(error), onReintentar: () => ref.invalidate(portalProyectosProvider)),
            ],
          _ when !proyectos.hasValue => [const RkEsqueleto(filas: 4)],
          _ => [
              if (!toca.nada)
                Bloque(children: [
                  EncabezadoBloque(numero: '01', titulo: 'Te toca', icono: Symbols.notifications_sharp, color: RkColors.rosa, cuenta: toca.total),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
                    child: IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (toca.porAprobar.isNotEmpty)
                          Expanded(
                            child: Recuadro(
                              icono: Symbols.thumb_up_sharp,
                              color: RkColors.rosa,
                              destacado: true,
                              titulo: 'Aprobar',
                              detalle: toca.porAprobar.length == 1
                                  ? '1 pieza · ${diaSemanaYNumero(toca.porAprobar.first.publica)}'
                                  : '${toca.porAprobar.length} piezas',
                              onTap: () => context.go('/portal/parrilla'),
                            ),
                          ),
                        if (toca.porAprobar.isNotEmpty && toca.porConfirmar.isNotEmpty) const SizedBox(width: 8),
                        if (toca.porConfirmar.isNotEmpty)
                          Expanded(
                            child: Recuadro(
                              icono: Symbols.event_available_sharp,
                              color: RkColors.amarillo,
                              titulo: 'Confirmar',
                              detalle: 'grabación · ${diaSemanaYNumero(toca.porConfirmar.first.inicio)}',
                              onTap: () => context.push('/portal/grabacion/${toca.porConfirmar.first.id}'),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ]),
              if (proyectos.value!.valor.isNotEmpty)
                Bloque(alterno: true, children: [
                  EncabezadoBloque(numero: toca.nada ? '01' : '02', titulo: 'Tus proyectos', icono: Symbols.folder_open_sharp, color: RkColors.amarillo, cuenta: proyectos.value!.valor.length),
                  for (final p in proyectos.value!.valor) TarjetaProyecto(p),
                ]),
              if (proximo.isNotEmpty)
                Bloque(children: [
                  EncabezadoBloque(
                    numero: '0${(toca.nada ? 0 : 1) + (proyectos.value!.valor.isEmpty ? 0 : 1) + 1}',
                    titulo: 'Lo próximo',
                    icono: Symbols.calendar_month_sharp,
                    color: RkColors.azul,
                    accion: 'Agenda',
                    onAccion: () => context.go('/portal/agenda'),
                  ),
                  Container(decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea)))),
                  for (final e in proximo) FilaEventoPortal(e),
                ]),
              Bloque(children: [
                EncabezadoBloque(
                  numero: '0${(toca.nada ? 0 : 1) + (proyectos.value!.valor.isEmpty ? 0 : 1) + (proximo.isEmpty ? 0 : 1) + 1}',
                  titulo: '¿Hablamos?',
                  icono: Symbols.forum_sharp,
                  color: RkColors.rosa,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: RkSpace.g),
                  child: Recuadro(
                    icono: Symbols.forum_sharp,
                    color: RkColors.rosa,
                    relleno: true,
                    flecha: true,
                    titulo: 'Pide una reunión',
                    detalle: '15 min con tu manager',
                    onTap: () => pedirReunion(context, ref),
                  ),
                ),
              ]),
            ],
        },
        const SizedBox(height: 32),
      ]),
    );
  }
}
