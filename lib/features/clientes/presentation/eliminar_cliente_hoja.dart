import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errores/errores.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/clientes_repo.dart';
import '../domain/cliente.dart';

/// deleteClient de admin.js: muestra qué se borra y pide escribir el nombre. Solo admin.
/// Devuelve true si se eliminó.
Future<bool?> mostrarEliminarCliente(BuildContext context, Cliente x) => mostrarHoja<bool>(context, titulo: 'Eliminar cliente', cuerpo: _Eliminar(x));

/// Se habilita solo si el texto coincide con el nombre (sin importar mayúsculas ni espacios al borde).
bool nombreConfirma(String escrito, String nombre) => escrito.trim().toLowerCase() == nombre.trim().toLowerCase();

class _Eliminar extends ConsumerStatefulWidget {
  const _Eliminar(this.x);
  final Cliente x;

  @override
  ConsumerState<_Eliminar> createState() => _EliminarState();
}

class _EliminarState extends ConsumerState<_Eliminar> {
  final _nombre = TextEditingController();
  late final Future<Map<String, int>> _cuentas = ref.read(clientesRepoProvider).loQueSeBorra(widget.x.id);
  bool _borrando = false;
  String? _msg;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _borrar() async {
    setState(() => (_borrando = true, _msg = 'Eliminando…'));
    try {
      await ref.read(clientesRepoProvider).eliminar(widget.x.id);
      ref.invalidate(clientesProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => (_borrando = false, _msg = RegExp('delete_client').hasMatch('$e') && RegExp('does not exist|PGRST202').hasMatch('$e') ? 'Falta correr supabase/fase5.sql en Supabase.' : textoDeError(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RkColors.of(context);
    final x = widget.x;
    final ok = nombreConfirma(_nombre.text, x.nombre);
    Widget item(String n, String que) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text.rich(TextSpan(children: [TextSpan(text: n, style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: ' $que')]), style: RkType.body.copyWith(color: c.texto)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(
        TextSpan(children: [const TextSpan(text: '¿Eliminar a '), TextSpan(text: x.nombre, style: TextStyle(color: c.rosaTexto)), const TextSpan(text: '?')]),
        style: RkType.bodyMedio.copyWith(color: c.texto, fontSize: 20),
      ),
      const SizedBox(height: 8),
      Text('Se borra para siempre, junto con todo lo suyo:', style: RkType.body.copyWith(color: c.texto2)),
      const SizedBox(height: 8),
      FutureBuilder<Map<String, int>>(
        future: _cuentas,
        builder: (_, s) {
          final n = s.data;
          String v(String k) => n == null ? '…' : '${n[k] ?? 0}';
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            item(v('projects'), 'proyectos'),
            item(v('posts'), 'piezas de parrilla'),
            item(v('documents'), 'documentos (y sus archivos)'),
            item(v('shoots'), 'grabaciones'),
            item(v('meetings'), 'reuniones'),
            if (x.conAcceso) item('Su acceso al portal:', 'ya no podrá iniciar sesión'),
          ]);
        },
      ),
      const SizedBox(height: 8),
      Text('La solicitud original, si la hay, se conserva en Solicitudes.', style: RkType.small.copyWith(color: c.texto2)),
      const SizedBox(height: 16),
      Text.rich(TextSpan(children: [const TextSpan(text: 'Para confirmar, escribe el nombre: '), TextSpan(text: x.nombre, style: const TextStyle(fontWeight: FontWeight.w600))]), style: RkType.small.copyWith(color: c.texto)),
      const SizedBox(height: 8),
      TextField(
        controller: _nombre,
        autocorrect: false,
        enableSuggestions: false,
        enabled: !_borrando,
        decoration: const InputDecoration(hintText: 'Escribe el nombre'),
        onChanged: (_) => setState(() {}),
      ),
      if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, style: RkType.small.copyWith(color: c.texto2))),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: RkColors.rosa, foregroundColor: RkColors.navy),
        onPressed: ok && !_borrando ? _borrar : null,
        child: const Text('ELIMINAR PARA SIEMPRE'),
      ),
    ]);
  }
}
