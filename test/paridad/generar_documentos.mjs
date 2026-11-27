// Genera test/paridad/documentos.json con el content.js ORIGINAL de rakun-web (safeFileName, fileSize, DOC_CATS, DOC_STATUS).
// Uso (desde rakun-app):  node test/paridad/generar_documentos.mjs "C:/Users/wburi/PÁGINA WEB RAKÜN"
import { writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const web = process.argv[2] || 'C:/Users/wburi/PÁGINA WEB RAKÜN';
const { safeFileName, fileSize, DOC_CATS, DOC_STATUS, MAX_FILE } = await import(pathToFileURL(`${web}/app/content.js`).href);

const nombres = [
  'Contrato firmado.pdf', 'Cotización Ñandú 2026 (final).PDF', 'foto de mamá.jpg', '', null, 'a   b///c.png',
  'ÁÉÍÓÚ áéíóú ü ç.docx', '--raro--nombre--.txt', '😀 emoji.png', `${'x'.repeat(120)}.pdf`, 'IMG_20261127_101010.HEIC', 'archivo',
];
const pesos = [0, null, 1, 500, 1023, 1024, 1536, 2047, 1048575, 1048576, 1258291, 3984588, 26214400];

const casos = {
  safeFileName: nombres.map((x) => [x, safeFileName(x)]),
  fileSize: pesos.map((x) => [x, fileSize(x)]),
  DOC_CATS: Object.entries(DOC_CATS),
  DOC_STATUS: DOC_STATUS.map(([k, n]) => [k, n]),
  MAX_FILE,
};
writeFileSync(new URL('./documentos.json', import.meta.url), `${JSON.stringify({ origen: 'rakun-web/app/content.js', casos }, null, 2)}\n`);
console.log('documentos.json:', Object.entries(casos).map(([k, v]) => `${k} ${Array.isArray(v) ? v.length : v}`).join(' · '));
