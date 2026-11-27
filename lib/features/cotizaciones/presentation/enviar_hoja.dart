import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/abrir.dart';
import '../../../core/utils/texto.dart';
import '../../../design_system/componentes.dart';
import '../../../design_system/tipografia.dart';
import '../../../design_system/tokens.dart';
import '../data/cotizaciones_repo.dart';
import '../domain/calculo.dart';

const _mesesLargos = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

/// Enviar (sendQuote de la web): el enlace para WhatsApp, correo o copiar. El cliente la abre sin cuenta.
Future<void> mostrarEnviar(BuildContext context, {required Map<String, dynamic> q, ClienteCot? cliente}) {
  final c = RkColors.of(context);
  final url = enlaceCotizacion(q['token'] as String);
  final primero = (cliente?.nombre ?? '').split(' ').first;
  final texto = 'Hola $primero, te comparto la cotización de RAKÜN «${q['title']}» (${q['number']}). Aquí puedes verla, descargarla en PDF y aceptarla: $url';
  final hasta = validaHasta(q).toLocal();
  final tel = cliente?.telefono ?? '';
  final correo = cliente?.correo ?? '';
  return mostrarHoja<void>(
    context,
    titulo: 'Mándale el enlace',
    cuerpo: Builder(
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${q['number']} · enviada', style: RkType.mono11.copyWith(color: c.texto3)),
        const SizedBox(height: 8),
        Text(
          '${cliente?.nombre ?? 'El cliente'} la abre sin cuenta. Vas a ver cuándo la abrió y cuando la acepte pasa a «Aceptada». Es válida hasta el ${hasta.day} de ${_mesesLargos[hasta.month - 1]}.',
          style: RkType.body.copyWith(color: c.texto2),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          decoration: BoxDecoration(border: Border.all(color: c.linea2)),
          child: Row(children: [
            Expanded(child: SelectableText(url, maxLines: 1, style: RkType.mono11.copyWith(color: c.texto))),
            IconButton(
              tooltip: 'Copiar el enlace',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: url));
                if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('✓ Enlace copiado')));
              },
              icon: const Icon(Symbols.content_copy_sharp),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        RkAcciones([
          if (tel.isNotEmpty) RkAccion('WhatsApp', Symbols.chat_sharp, () => Abrir.whatsapp(tel, texto: texto), principal: true),
          if (correo.isNotEmpty) RkAccion('Correo', Symbols.mail_sharp, () => Abrir.correo(correo, asunto: 'Cotización RAKÜN · ${q['title']}', cuerpo: texto)),
          RkAccion('Compartir', Symbols.share_sharp, () => SharePlus.instance.share(ShareParams(text: texto))),
        ]),
        const SizedBox(height: 12),
        TextButton.icon(onPressed: () => Abrir.enlace(url), icon: const Icon(Symbols.open_in_new_sharp, size: 18), label: const Text('VER COMO EL CLIENTE')),
        if (tel.isEmpty) Text('Este cliente no tiene WhatsApp guardado: compártelo o cópialo.', style: RkType.small.copyWith(color: c.texto3)),
        Text('Total: ${pesos(totales(q).total)}', style: RkType.mono11.copyWith(color: c.texto3)),
      ]),
    ),
  );
}
