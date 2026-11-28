import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errores/errores.dart';
import '../../../core/permisos/permisos.dart';
import '../../../core/supabase/avatar.dart';
import '../../../core/supabase/equipo.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/equipo_repo.dart';
import '../domain/equipo.dart';

/// openPerms de admin-equipo.js: rol listo o personalizado, Ver/Editar por sección y «Ve plata».
/// Solo el admin (la base de datos lo vuelve a revisar).
Future<void> mostrarPermisos(BuildContext context, Perfil p) => mostrarHoja<void>(context, titulo: 'Permisos · ${nombreDe(p)}', cuerpo: _Permisos(p: p));

class _Permisos extends ConsumerStatefulWidget {
  const _Permisos({required this.p});
  final Perfil p;

  @override
  ConsumerState<_Permisos> createState() => _PermisosState();
}

class _PermisosState extends ConsumerState<_Permisos> {
  late Map<String, String>? _perms = widget.p.perms == null ? null : Map.of(widget.p.perms!);
  bool _guardando = false;
  String? _msg;

  Future<void> _rol() async {
    final actual = rolListoDe(_perms);
    final k = await elegirEnHoja<String>(
      context,
      titulo: 'Rol listo',
      opciones: [for (final e in presets.entries) (e.key, e.value.nombre), if (actual == 'personalizado') ('personalizado', 'Personalizado')],
      actual: actual,
    );
    final p = k == null ? null : presets[k];
    if (p != null) setState(() => _perms = p.perms == null ? null : Map.of(p.perms!));
  }

  Future<void> _guardar() async {
    setState(() => (_guardando = true, _msg = 'Guardando…'));
    try {
      await ref.read(equipoRepoProvider).guardarPermisos(widget.p.id, _perms);
      ref.invalidate(equipoProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => (_guardando = false, _msg = textoDeError(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final perms = _perms;
    final todo = perms == null;
    Widget casilla(bool v, ValueChanged<bool>? cambio) => SizedBox(width: 56, child: Checkbox(value: v, onChanged: cambio == null ? null : (x) => cambio(x ?? false)));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(mayus('Rol listo'), style: RkType.mono12.copyWith(color: c.texto2)),
      const SizedBox(height: 6),
      RkCampoElegible(texto: todo ? presets['todo']!.nombre : (presets[rolListoDe(perms)]?.nombre ?? 'Personalizado'), onTap: _guardando ? null : _rol),
      if (todo)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Ve y edita todo (como ahora). Elige un rol para limitarlo.', style: RkType.small.copyWith(color: c.texto2)),
        ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: Text(mayus('Sección'), style: RkType.mono11.copyWith(color: c.texto3))),
        SizedBox(width: 56, child: Center(child: Text(mayus('Ver'), style: RkType.mono11.copyWith(color: c.texto3)))),
        SizedBox(width: 56, child: Center(child: Text(mayus('Editar'), style: RkType.mono11.copyWith(color: c.texto3)))),
      ]),
      for (final (k, n, t) in secciones.where((s) => s.$1 != 'pendientes'))
        DecoratedBox(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.linea))),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [TextSpan(text: '$n  ', style: RkType.mono11.copyWith(color: c.texto3)), TextSpan(text: t)]), style: RkType.body.copyWith(color: c.texto)),
            ),
            casilla(todo || perms[k] == 'ver' || perms[k] == 'editar', todo || _guardando ? null : (v) => setState(() => _perms = conVer(perms, k, v))),
            casilla(todo || perms[k] == 'editar', todo || _guardando ? null : (v) => setState(() => _perms = conEditar(perms, k, v))),
          ]),
        ),
      Row(children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: [const TextSpan(text: 'Ve plata', style: TextStyle(fontWeight: FontWeight.w600)), const TextSpan(text: ' · precios de cotizaciones, pagos, % y comisiones')]),
            style: RkType.body.copyWith(color: c.texto),
          ),
        ),
        casilla(todo || perms['dinero'] == 'ver', todo || _guardando ? null : (v) => setState(() => _perms = conDinero(perms, v))),
        const SizedBox(width: 56),
      ]),
      const SizedBox(height: 12),
      Text('00 · Mis pendientes siempre se ve: cada quien ve sus entregables y mensajes.', style: RkType.small.copyWith(color: c.texto3)),
      if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _guardando ? null : _guardar, child: const Text('GUARDAR PERMISOS')),
    ]);
  }
}
