// Genera lib/core/datos/catalogo_web.dart desde los archivos ORIGINALES de la web:
// planes/data.js (REDES, WEB, PIECES), planes/piezas.js (PIEZAS), app/quote-sources.js (tarifas, recibo,
// plantillas de entregables, tipos), app/pagos.js (PAGOS_BASE) y app/content.js (STAGES).
// Son los datos "de fábrica": lo publicado en el gestor 09 (plan_catalog / app_settings) va encima, igual que en la web.
// Uso: node tool/generar_catalogo.mjs
import { writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const WEB = 'C:/Users/wburi/PÁGINA WEB RAKÜN';
const imp = (p) => import(pathToFileURL(`${WEB}/${p}`).href);
const { REDES, WEB: WEBP, PIECES } = await imp('planes/data.js');
const { PIEZAS } = await imp('planes/piezas.js');
const { BASE_RATES, BASE_RECIBO, TEMPLATES, KINDS, PROD_TYPES } = await imp('app/quote-sources.js');
const { PAGOS_BASE } = await imp('app/pagos.js');
const { STAGES } = await imp('app/content.js');

// WEB_EXTRAS no se exporta: se lee del archivo
const src = (await import('node:fs')).readFileSync(`${WEB}/app/quote-sources.js`, 'utf8');
const m = src.match(/const WEB_EXTRAS = (\[[\s\S]*?\n\]);/);
if (!m) throw new Error('No encontré WEB_EXTRAS en quote-sources.js');
const WEB_EXTRAS = new Function(`return ${m[1]}`)();

const datos = { REDES, WEB: WEBP, PIECES, PIEZAS, BASE_RATES, BASE_RECIBO, WEB_EXTRAS, TEMPLATES, KINDS, PROD_TYPES, PAGOS_BASE, STAGES };
const json = JSON.stringify(datos);
if (json.includes("'''")) throw new Error("El JSON trae ''' y rompería la cadena de Dart");
const out = `// GENERADO por tool/generar_catalogo.mjs desde planes/data.js, planes/piezas.js, app/quote-sources.js,
// app/pagos.js y app/content.js de la web. No editar a mano: correr \`node tool/generar_catalogo.mjs\`.
// Datos "de fábrica" de planes, piezas, tarifas y pagos. Lo publicado en el gestor 09 va encima, como en la web.
library;

import 'dart:convert';

/// Claves: REDES, WEB, PIECES, PIEZAS, BASE_RATES, BASE_RECIBO, WEB_EXTRAS, TEMPLATES, KINDS, PROD_TYPES, PAGOS_BASE, STAGES.
final Map<String, dynamic> catalogoWeb = jsonDecode(_json) as Map<String, dynamic>;

const _json = r'''${json}''';
`;
writeFileSync('lib/core/datos/catalogo_web.dart', out);
console.log('catalogo_web.dart:', Object.keys(datos).join(', '), `· ${json.length} caracteres`);
