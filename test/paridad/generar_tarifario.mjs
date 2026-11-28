// Genera test/paridad/tarifario.json con el JS ORIGINAL de rakun-web: loadProducts (app/pagos.js), el «Tu pago»
// de app/admin-tarifario.js (copiado tal cual: vive dentro de viewTarifario) y planChecks de app/admin-piezas.js.
// Uso (desde rakun-app):  node test/paridad/generar_tarifario.mjs "C:/Users/wburi/PÁGINA WEB RAKÜN"
import { writeFileSync, readFileSync, mkdtempSync, mkdirSync, copyFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const web = process.argv[2] || 'C:/Users/wburi/PÁGINA WEB RAKÜN';
globalThis.document = { addEventListener() {} };
let publicado = {};
globalThis.fetch = async (url) => {
  const id = decodeURIComponent(String(url).match(/id=eq\.([^&]+)/)?.[1] || '');
  return { ok: true, json: async () => (publicado[id] ? [{ content: publicado[id] }] : []) };
};
// planChecks no se exporta: copia temporal de la web (app/ y planes/) con el export
const tmp = mkdtempSync(join(tmpdir(), 'rk-tarifario-'));
mkdirSync(join(tmp, 'app')); mkdirSync(join(tmp, 'planes'));
for (const f of ['util.js', 'catalog.js', 'config.js', 'admin-piezas.js']) copyFileSync(`${web}/app/${f}`, join(tmp, 'app', f));
for (const f of ['data.js', 'piezas.js']) copyFileSync(`${web}/planes/${f}`, join(tmp, 'planes', f));
writeFileSync(join(tmp, 'app', 'admin-piezas.js'), `${readFileSync(join(tmp, 'app', 'admin-piezas.js'), 'utf8')}\nexport { planChecks };\n`);

const imp = (p) => import(pathToFileURL(`${web}/${p}`).href);
const { mergePagos, loadProducts, planManager, planTeam, partsForPlan, oneTimeManager, r100, ROLES } = await imp('app/pagos.js');
const { mergePiezas } = await imp('planes/piezas.js');
const { REDES } = await imp('planes/data.js');
const { planChecks } = await import(pathToFileURL(join(tmp, 'app', 'admin-piezas.js')).href);

const VIDEO_KEY = { 'Video ágil': 'agil', 'Video Pro': 'pro', 'Video Premium': 'premium', 'Video horizontal Pro': 'horizontal', 'Recorte vertical': 'recorte' };
const fabrica = await loadProducts();
const marcaPub = JSON.parse(JSON.stringify(REDES)); marcaPub.cats[0].plans[1].hidden = true; marcaPub.cats[1].plans[0].ed = 600000;
publicado = { marca: marcaPub, web: { plans: [{ name: 'Landing', price: 'desde $3.500.000', for: 'Para lanzar' }, { name: 'Oculto', price: 1, hidden: true }] }, produccion: { rates: [['Director', 'Rodaje', 'día', '900000']] } };
const publicados = await loadProducts();
publicado = {};

// «Tu pago» (el cuerpo de planPay y pay de admin-tarifario.js, copiado tal cual)
const piezas = mergePiezas(null);
const redes = REDES;
const juegos = [
  { yo: 'A', admin: true, pagos: mergePagos(null) },
  { yo: 'A', admin: false, pagos: mergePagos({ v: 2, cover: { venta: 'A', operacion: 'B', edicion: 'A' } }) },
  { yo: 'C', admin: false, pagos: mergePagos({ v: 2, cover: { camara: 'C', diseno: 'C' }, editor: { pct: 40 } }) },
  { yo: 'D', admin: false, pagos: mergePagos({ v: 2, cover: { venta: 'X' } }) },
];
const tuPago = juegos.map(({ yo, admin: isAdmin, pagos }) => {
  let mine = ROLES.map(([r]) => r).filter((r) => pagos.cover?.[r] === yo);
  const admin = !mine.length && isAdmin;
  if (admin) mine = ['venta', 'operacion'];
  const has = (r) => mine.includes(r);
  const planPay = (catKey, name, withRec) => {
    const m = planManager(pagos, redes, catKey, name, withRec);
    const t = planTeam(pagos, piezas, partsForPlan(piezas, redes, catKey, name, withRec));
    const parts = [];
    if (m && has('venta') && m.venta + m.grabacion) parts.push(['Venta', m.venta + m.grabacion]);
    if (m && has('operacion') && m.operacion) parts.push(['Operación', m.operacion]);
    if (has('edicion') && t.editor) parts.push(['Edición', t.editor]);
    if (has('camara') && t.camara) parts.push(['Grabación', t.camara]);
    if (has('diseno') && t.diseno) parts.push(['Diseño', t.diseno]);
    return parts;
  };
  const item = (it) => {
    const price = Number(it.price) || 0;
    if (!price) return null;
    const m = oneTimeManager(pagos, it.name, price);
    const parts = [];
    if (has('venta') && m.venta) parts.push(['Venta', m.venta, m.pv]);
    if (has('operacion') && m.operacion) parts.push(['Operación', m.operacion, m.po]);
    if (has('edicion') && VIDEO_KEY[it.name]) parts.push(['Edición', r100(price * (Number(pagos.editor.pct) || 0) / 100), Number(pagos.editor.pct) || 0]);
    return parts.length ? { total: parts.reduce((s, [, v]) => s + v, 0), parts } : null;
  };
  return {
    yo, isAdmin, pagos, mine, admin,
    planes: fabrica.filter((g) => g.kind === 'plan').flatMap((g) => g.items.map((it) => [planPay(it.catKey, it.name, false), planPay(it.catKey, it.name, true)])),
    items: fabrica.filter((g) => g.kind !== 'plan').flatMap((g) => g.items.map(item)),
  };
});

const piezasPub = mergePiezas(null); piezasPub.plans['gestion|Ritmo'][2] = ['guion', 12, '41.000'];
const chequeos = [planChecks(piezas, REDES), planChecks(piezasPub, marcaPub)].map((cs) => cs.map((x) => ({ key: x.key, parts: x.parts, rows: Boolean(x.rows), sum: x.sum, ed: x.ed, rec: x.rec, ok: Boolean(x.ok) })));

rmSync(tmp, { recursive: true, force: true });
writeFileSync(new URL('./tarifario.json', import.meta.url), `${JSON.stringify({ origen: 'rakun-web', fabrica, publicados, entrada: { marca: marcaPub, web: { plans: [{ name: 'Landing', price: 'desde $3.500.000', for: 'Para lanzar' }, { name: 'Oculto', price: 1, hidden: true }] }, produccion: { rates: [['Director', 'Rodaje', 'día', '900000']] } }, tuPago, piezasPub, chequeos })}\n`);
console.log(`tarifario.json: ${fabrica.length} grupos · ${fabrica.reduce((s, g) => s + g.items.length, 0)} productos · ${tuPago.length} personas · ${chequeos[0].length} planes`);
