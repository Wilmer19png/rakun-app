import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/errores/errores.dart';
import '../../../core/supabase/sesion.dart';
import '../../../core/sync/en_vivo.dart';
import '../../../core/utils/abrir.dart';
import '../../../core/utils/fechas.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../../agenda/domain/agenda.dart';
import '../data/portal_repo.dart';
import '../domain/portal.dart';
import 'portal_widgets.dart';
import '../../../core/utils/soltar.dart';

/// Una grabación o reunión del cliente como fila con bloque de fecha.
class FilaEventoPortal extends ConsumerWidget {
  const FilaEventoPortal(this.e, {super.key, this.pasada = false});
  final Evento e;
  final bool pasada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = RkColors.of(context);
    final g = e.g;
    if (g != null) {
      final responder = sePuedeResponder(g, reloj());
      return FilaEvento(
        fecha: g.inicio,
        colorFecha: pasada ? null : RkColors.amarillo,
        titulo: 'Grabación${(g.lugar ?? '').isEmpty ? '' : ' · ${g.lugar}'}',
        datos: [
          DatoIcono(Symbols.schedule_sharp, horaCorta(g.inicio)),
          DatoIcono(Symbols.timer_sharp, g.duracion),
          if (pasada)
            DatoIcono(Symbols.history_sharp, nombreEstadoGrabacion(g.estado))
          else if (responder && g.respuesta == null)
            DatoIcono(Symbols.help_sharp, 'confírmanos', color: c.esClaro ? c.texto : RkColors.rosa)
          else if (g.confirmo)
            DatoIcono(Symbols.check_sharp, 'confirmaste', color: c.ok)
          else if (g.pideOtraFecha)
            const DatoIcono(Symbols.event_repeat_sharp, 'pediste otra fecha'),
        ],
        onTap: () => context.push('/portal/grabacion/${g.id}'),
      );
    }
    final r = e.r!;
    final quien = ref.watch(portalEquipoProvider).value?[r.conQuien];
    final enlace = (r.enlace ?? '').trim();
    return FilaEvento(
      fecha: r.inicio,
      colorFecha: pasada ? null : RkColors.azul,
      titulo: r.titulo,
      datos: [
        if (r.inicio != null) DatoIcono(Symbols.schedule_sharp, horaCorta(r.inicio!)),
        DatoIcono(Symbols.timer_sharp, '${r.minutos} min'),
        if (quien != null) DatoIcono(Symbols.person_sharp, quien.primerNombre),
        if (pasada) DatoIcono(Symbols.history_sharp, nombreEstadoReunion(r.estado)),
      ],
      onTap: (r.acuerdos ?? '').isEmpty ? null : () => _acuerdos(context, r),
      final_: !pasada && enlace.isNotEmpty
          ? Semantics(
              button: true,
              label: 'Entrar a la reunión',
              child: Material(
                color: RkColors.rosa,
                child: InkWell(
                  onTap: () => Abrir.enlace(enlace),
                  child: const SizedBox(width: 48, height: 48, child: Icon(Symbols.videocam_sharp, color: RkColors.navy)),
                ),
              ),
            )
          : null,
    );
  }

  void _acuerdos(BuildContext context, Reunion r) {
    final c = RkColors.of(context);
    mostrarHoja<void>(context, titulo: r.titulo, cuerpo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('ACUERDOS', style: RkType.mono12.copyWith(color: c.texto3)),
      const SizedBox(height: 8),
      Text(r.acuerdos ?? '', style: RkType.body.copyWith(color: c.texto)),
    ]));
  }
}

/// Agenda del portal: contadores, próximas por fecha, pedidas y anteriores.
class AgendaPortalPage extends ConsumerStatefulWidget {
  const AgendaPortalPage({super.key});
  @override
  ConsumerState<AgendaPortalPage> createState() => _AgendaPortalPageState();
}

class _AgendaPortalPageState extends ConsumerState<AgendaPortalPage> {
  bool _anteriores = false;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final gs = ref.watch(portalGrabacionesProvider);
    final rs = ref.watch(portalReunionesProvider);
    final cargando = !gs.hasValue || !rs.hasValue;
    final error = gs.error ?? rs.error;
    final a = agendaCliente(grabaciones: gs.value?.valor ?? const [], reuniones: rs.value?.valor ?? const [], ahora: reloj());
    final nG = a.proximas.where((e) => e.g != null).length;
    final nR = a.proximas.where((e) => e.r != null).length;

    return Scaffold(
      floatingActionButton: RkFab(onPressed: () => pedirReunion(context, ref), etiqueta: 'Pedir una reunión'),
      body: RefreshIndicator(
        onRefresh: () async => ref.read(revisionesProvider.notifier).subir(['shoots', 'meetings']),
        child: CustomScrollView(slivers: [
          RkBarraGrande(titulo: 'Agenda', acciones: [
            IconButton(
              tooltip: _anteriores ? 'Ver próximas' : 'Ver anteriores',
              isSelected: _anteriores,
              onPressed: () => setState(() => _anteriores = !_anteriores),
              icon: Icon(_anteriores ? Symbols.upcoming_sharp : Symbols.history_sharp),
            ),
          ]),
          SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (error != null && cargando)
                RkError(mensaje: textoDeError(error), onReintentar: () => ref.invalidate(portalGrabacionesProvider))
              else if (cargando)
                const RkEsqueleto()
              else if (_anteriores) ...[
                const SizedBox(height: 8),
                if (a.anteriores.isEmpty)
                  const RkVacio(antes: 'Nada', rosa: 'todavía.', texto: 'Aquí verás las grabaciones y reuniones que ya pasaron.')
                else ...[
                  Container(decoration: BoxDecoration(border: Border(top: BorderSide(color: c.linea)))),
                  for (final e in a.anteriores) FilaEventoPortal(e, pasada: true),
                ],
              ] else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(RkSpace.g, 12, RkSpace.g, 0),
                  child: Row(children: [
                    Expanded(child: _Contador(icono: Symbols.videocam_sharp, color: RkColors.amarillo, n: nG, texto: nG == 1 ? 'grabación' : 'grabaciones')),
                    const SizedBox(width: 8),
                    Expanded(child: _Contador(icono: Symbols.groups_sharp, color: RkColors.azul, n: nR, texto: nR == 1 ? 'reunión' : 'reuniones')),
                  ]),
                ),
                if (a.proximas.isEmpty && a.pedidas.isEmpty)
                  const RkVacio(antes: 'Agenda', rosa: 'libre.', texto: 'Cuando agendemos una grabación o reunión, aquí verás la fecha, el lugar, quién va y qué preparar.')
                else ...[
                  if (a.proximas.isNotEmpty) ...[
                    _Titulo('Próximas', cuenta: a.proximas.length),
                    for (final e in a.proximas) FilaEventoPortal(e),
                  ],
                  if (a.pedidas.isNotEmpty) ...[
                    _Titulo('Pediste', cuenta: a.pedidas.length),
                    for (final r in a.pedidas)
                      FilaEvento(
                        fecha: null,
                        titulo: r.titulo,
                        datos: const [DatoIcono(Symbols.hourglass_top_sharp, 'te confirmamos pronto')],
                      ),
                  ],
                ],
              ],
              const SizedBox(height: 96),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Contador extends StatelessWidget {
  const _Contador({required this.icono, required this.color, required this.n, required this.texto});
  final IconData icono;
  final Color color;
  final int n;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      label: '$n $texto',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: c.linea2)),
        child: Row(children: [
          CuadroIcono(icono, color: color, lado: 40, tam: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n', style: RkType.cifraGrande.copyWith(fontWeight: FontWeight.w600, color: c.texto, height: 1)),
              Text(texto.toUpperCase(), style: RkType.mono11.copyWith(fontWeight: FontWeight.w600, color: c.texto2)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, {this.cuenta});
  final String texto;
  final int? cuenta;
  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(RkSpace.g, 28, RkSpace.g, 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
      child: Row(children: [
        Expanded(child: Text(mayus(texto), style: RkType.display(24, height: .95).copyWith(color: c.texto))),
        if (cuenta != null) Text('$cuenta', style: RkType.mono12.copyWith(color: c.texto3)),
      ]),
    );
  }
}

/// Hoja «¿Hablamos?»: elegir horario en el calendario (Cal.com) o escribirnos.
Future<void> pedirReunion(BuildContext context, WidgetRef ref) async {
  final tema = TextEditingController();
  final cuando = TextEditingController();
  String? error;
  var enviando = false;
  await mostrarHoja<void>(
    context,
    titulo: '¿Hablamos?',
    cuerpo: StatefulBuilder(builder: (ctx, set) {
      final c = RkColors.of(ctx);
      Future<void> enviar() async {
        final cliente = await ref.read(miClienteProvider.future);
        final yo = ref.read(perfilProvider).value?.id;
        if (tema.text.trim().isEmpty) return set(() => error = 'Cuéntanos el tema.');
        if (cliente == null || yo == null) return set(() => error = 'Tu cuenta aún no está ligada a un proyecto. Escríbenos.');
        set(() {
          enviando = true;
          error = null;
        });
        try {
          await ref.read(portalRepoProvider).pedirReunion(clienteId: cliente.id, yo: yo, titulo: tema.text, nota: cuando.text);
          ref.invalidate(portalReunionesProvider);
          if (ctx.mounted) Navigator.pop(ctx);
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reunión pedida · te confirmamos pronto')));
        } catch (e) {
          set(() {
            enviando = false;
            error = textoDeError(e);
          });
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _BotonGrande(icono: Symbols.calendar_month_sharp, color: RkColors.rosa, texto: 'Elegir horario en el calendario', onTap: () => Abrir.enlace(calendarioRakun)),
        const SizedBox(height: 12),
        Text('O cuéntanos aquí y te confirmamos con el link de la videollamada:', style: RkType.small.copyWith(color: c.texto2)),
        const SizedBox(height: 12),
        TextField(controller: tema, maxLength: 160, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'TEMA *', hintText: 'Dudas sobre la parrilla', counterText: '')),
        const SizedBox(height: 12),
        TextField(controller: cuando, maxLength: 1000, maxLines: 2, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'CUÁNDO TE SIRVE', hintText: 'Martes o jueves en la tarde', counterText: '')),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: RkType.small.copyWith(color: c.texto))),
        const SizedBox(height: 16),
        FilledButton(onPressed: enviando ? null : enviar, child: Text(enviando ? 'ENVIANDO…' : 'PEDIR REUNIÓN')),
      ]);
    }),
  );
  soltarAlCerrar([tema, cuando]);
}

/// Botón contorneado alto con el ícono en cuadrito de color (Foto · Galería · Calendario…).
class _BotonGrande extends StatelessWidget {
  const _BotonGrande({required this.icono, required this.color, required this.texto, required this.onTap});
  final IconData icono;
  final Color color;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Row(children: [
            CuadroIcono(icono, color: color, lado: 40, tam: 24),
            const SizedBox(width: 12),
            Expanded(child: Text(texto.toUpperCase(), style: RkType.boton.copyWith(color: c.texto))),
            Icon(Symbols.open_in_new_sharp, size: 20, color: c.texto3),
          ]),
        ),
      ),
    );
  }
}
