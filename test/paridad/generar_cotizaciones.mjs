// Genera test/paridad/cotizaciones.json ejecutando el JS ORIGINAL de rakun-web (rama fase-19: descuento
// proporcional y H6): quote-sources (loadSources), quote-calc, planes/piezas + quote-plan (cambios al plan),
// pagos.js (manager, equipo, reglas) y comisiones.js (filas de comisión).
// Uso (desde rakun-app):  node test/paridad/generar_cotizaciones.mjs "C:/Users/wburi/PÁGINA WEB RAKÜN"
import { writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const web = process.argv[2] || 'C:/Users/wburi/PÁGINA WEB RAKÜN';
const imp = (p) => import(pathToFileURL(`${web}/${p}`).href);
globalThis.document = { addEventListener() {} };                  // util.js
let publicado = {};                                                // lo que "responde" plan_catalog
globalThis.fetch = async (url) => {
  const id = decodeURIComponent(String(url).match(/id=eq\.([^&]+)/)?.[1] || '');
  return { ok: true, json: async () => (publicado[id] ? [{ content: publicado[id] }] : []) };
};

const { loadSources } = await imp('app/quote-sources.js');
const { totals, monthly, blockMonthly, partLabel } = await imp('app/quote-calc.js');
const { applyPlan } = await imp('app/quote-plan.js');
const { piecePrice, isCount, alternatives, pieceName } = await imp('planes/piezas.js');
const { mergePagos, planManager, oneTimeManager, planTeam, partsForPlan, planOfLine } = await imp('app/pagos.js');
const { mergePiezas } = await imp('planes/piezas.js');
const { REDES } = await imp('planes/data.js');
const { commissionRows, planCommission } = await imp('app/comisiones.js');

const clone = (o) => JSON.parse(JSON.stringify(o));
const sbCon = (piezas) => ({ from: () => ({ select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: piezas ? { content: piezas } : null }) }) }) }) });

/* ---------- 1. fuentes: de fábrica y con un catálogo publicado ---------- */
const src = await loadSources(sbCon(null));
const itemsDe = (s) => Object.fromEntries(Object.entries(s.tabs).map(([w, tabs]) => [w, tabs.map(([n, items]) => [n, items])]));
const marcaPub = clone(REDES);
marcaPub.cats[0].plans[0].ed = '1.500.000'; marcaPub.cats[0].plans[1].hidden = true; marcaPub.carta[0].items[0][2] = 77000;
publicado = { marca: marcaPub, web: { plans: [{ name: 'Landing', price: 'desde $3.500.000', list: ['a', 'b'] }, { name: 'Oculto', price: 1, hidden: true }] }, produccion: { rates: [['Director', 'Rodaje', 'día', '900000']] }, recibo: { nit: '123' } };
const piezasPub = clone(mergePiezas(null)); piezasPub.items.guion.price = 41000; piezasPub.plans['gestion|Ritmo'][2] = ['guion', 12, 41000];
const src2 = await loadSources(sbCon(piezasPub));
publicado = {};
const fuentes = [
  { caso: 'fabrica', entrada: {}, tabs: itemsDe(src), recibo: src.recibo, piezas: src.piezas },
  { caso: 'publicado', entrada: { marca: marcaPub, web: { plans: [{ name: 'Landing', price: 'desde $3.500.000', list: ['a', 'b'] }, { name: 'Oculto', price: 1, hidden: true }] }, produccion: { rates: [['Director', 'Rodaje', 'día', '900000']] }, recibo: { nit: '123' }, piezas: piezasPub }, tabs: itemsDe(src2), recibo: src2.recibo, piezas: src2.piezas },
];

/* ---------- 2. cotizaciones armadas con esas fuentes, con cambios al plan ---------- */
const pick = (world, tab, i) => {
  const it = src.tabs[world][tab][1][i];
  const line = { name: it.name, detail: it.detail || '', source: it.source, qty: 1, unit: it.unit || '', price: it.price || 0 };
  if (it.pz) Object.assign(line, { pz: clone(it.pz), changes: [] });
  return line;
};
const pz = src.piezas;
const carta = src.carta;
// las mismas mutaciones que wirePlanParts (quote-plan.js)
const edit = (l, op) => {
  const x = op.k !== undefined ? l.pz.parts[op.k] : null;
  if (op.op === 'key') { x.k = op.v; x.p = x.k === x.o.k ? x.o.p : piecePrice(pz, x.k); if (!isCount(pz, x.k)) x.q = x.k === x.o.k ? x.o.q : 1; }
  if (op.op === 'qty') x.q = Math.max(1, Math.min(99, parseInt(op.v, 10) || 1));
  if (op.op === 'off') x.off = true;
  if (op.op === 'undo') Object.assign(x, { k: x.o.k, q: x.o.q, p: x.o.p, off: false });
  if (op.op === 'add') (l.pz.adds ||= []).push({ name: carta[op.v].name, qty: 1, price: carta[op.v].price });
  if (op.op === 'aqty') l.pz.adds[op.a].qty = Math.max(1, Math.min(99, parseInt(op.v, 10) || 1));
  if (op.op === 'adel') l.pz.adds.splice(op.a, 1);
  applyPlan(l, pz);
};
const planes = src.tabs.marca[0][1];
const escenarios = [];
const nPlanes = planes.length;
const ops = [
  [],
  [{ op: 'qty', k: 2, v: '20' }],
  [{ op: 'off', k: 0 }],
  [{ op: 'key', k: 1, v: 'ventas' }],
  [{ op: 'key', k: 5, v: 'pack:p12a4p' }, { op: 'qty', k: 2, v: 'abc' }],
  [{ op: 'add', v: 3 }, { op: 'aqty', a: 0, v: '3' }],
  [{ op: 'add', v: 0 }, { op: 'add', v: 5 }, { op: 'adel', a: 0 }],
  [{ op: 'off', k: 0 }, { op: 'undo', k: 0 }, { op: 'qty', k: 3, v: '0' }],
  [{ op: 'key', k: 6, v: 'reporte_reunion' }, { op: 'key', k: 6, v: 'reporte_basico' }],
];
for (let i = 0; i < nPlanes; i++) {
  for (let j = 0; j < ops.length; j++) {
    if ((i + j) % 3) continue;                                    // una muestra de combinaciones
    const l = pick('marca', 0, i);
    const pasos = ops[j].filter((op) => op.k === undefined || (l.pz && op.k < l.pz.parts.length));
    if (l.pz) pasos.forEach((op) => edit(l, op));
    escenarios.push({ plan: i, pasos, linea: l });
  }
}
// quita la grabación a cada plan «con grabación» (el caso H6)
planes.forEach((it, i) => {
  if (!/con grabación/.test(it.name) || !it.pz) return;
  const l = pick('marca', 0, i);
  const k = l.pz.parts.findIndex((x) => x.k === 'grabacion');
  edit(l, { op: 'off', k });
  escenarios.push({ plan: i, pasos: [{ op: 'off', k }], linea: l });
});

const lineasDe = (k) => escenarios[k % escenarios.length].linea;
const cots = [];
const splits = [[50, 50], [40, 30, 30], [100], [33, 33, 34], [30, 70], [], null];
for (let k = 0; k < 40; k++) {
  const blocks = [];
  if (k % 4 !== 3) blocks.push({ world: 'marca', title: 'Redes', lines: [clone(lineasDe(k)), ...(k % 2 ? [pick('marca', 2, k % carta.length), pick('marca', 1, k % src.tabs.marca[1][1].length)] : []), ...(k % 5 === 0 ? [pick('marca', 3, k % 7)] : [])], meta: {} });
  if (k % 3 === 0) blocks.push({ world: 'web', title: 'Web', lines: [pick('web', 0, k % 3), { name: 'Página interna adicional', detail: '', source: 'libre', qty: 2 + (k % 3), unit: 'página', price: 450000 }], meta: {} });
  if (k % 4 === 1 || k % 4 === 3) blocks.push({ world: 'produccion', title: 'Prod', lines: [{ name: 'Director', source: 'Rodaje', qty: 1.5, unit: 'día', price: 833333 }, { name: 'Montaje', source: 'Postproducción', qty: k % 3, unit: 'proyecto', price: '1200000' }], meta: { tipo: 'Videoclip', dias: 1 } });
  if (k % 7 === 0) blocks.push({ world: 'marca', title: 'Redes 2', lines: [clone(lineasDe(k + 3))], meta: {} });
  const q = {
    id: `q${k}`, owner_id: k % 2 ? 'U1' : 'U9', status: 'enviada', blocks,
    discount: [0, 300000, 123457, 9e9, '50000', ''][k % 6], iva: k % 3 === 1, split: splits[k % splits.length],
    sent_at: '2026-11-01T15:00:00.000Z', created_at: '2026-10-30T15:00:00.000Z', valid_days: 15,
  };
  cots.push(q);
}

const reglasFabrica = { pagos: mergePagos(null), piezas: mergePiezas(null), redes: REDES };
const reglasCover = { pagos: mergePagos({ v: 2, cover: { venta: 'U1', operacion: 'U2' }, manager: { video: 9 } }), piezas: mergePiezas(null), redes: REDES };
const reglasV1 = { pagos: mergePagos({ cover: { manager: 'U1', estrategia: 'U3' } }), piezas: mergePiezas(null), redes: REDES };

const calculos = cots.map((q) => {
  const t = totals(q);
  const t2 = totals({ ...q, split: q.split ?? undefined });
  const pagos = [Math.round(t.total / 2), t.total, 1, Math.round(t.total * 0.37) || 1];
  return {
    q,
    totals: t,
    totalsSinSplit: t2,
    monthly: monthly(q),
    blockMonthly: q.blocks.map((b) => blockMonthly(q, b)),
    comisiones: [reglasFabrica, reglasCover, reglasV1].map((rules) => pagos.flatMap((amount, i) => [
      commissionRows({ quote: q, payment: { id: `p${i}`, amount, paid_on: '2026-11-27' }, rules, first: i === 0 }),
      commissionRows({ quote: q, payment: { id: `m${i}`, amount, paid_on: '2026-12-03' }, rules, monthly: true, projectId: 'P1' }),
    ])),
    planCommission: q.blocks.flatMap((b) => b.lines.filter((l) => b.world === 'marca' && l.source === 'plan')).map((l) => planCommission(reglasCover, l)),
  };
});

/* ---------- 3. pagos.js suelto ---------- */
const managers = [];
for (const c of REDES.cats) for (const pl of c.plans) for (const rec of [false, true]) for (const price of [null, 1234567, 0]) {
  managers.push({ cat: c.key, plan: pl.name, rec, price, r: planManager(reglasCover.pagos, REDES, c.key, pl.name, rec, price) });
}
managers.push({ cat: 'gestion', plan: 'No existe', rec: false, price: null, r: planManager(reglasCover.pagos, REDES, 'gestion', 'No existe', false, null) });
const unaVez = ['Campaña extra', 'Retargeting extra', 'Video ágil', 'Video Pro', 'Recorte vertical', 'Carrusel', 'Página de citas', ''].flatMap((name) => [0, 1, 99999, 1234567.5].map((amount) => ({ name, amount, r: oneTimeManager(reglasCover.pagos, name, amount) })));
const equipos = REDES.cats.flatMap((c) => c.plans.flatMap((pl) => [false, true].map((rec) => {
  const parts = partsForPlan(reglasFabrica.piezas, REDES, c.key, pl.name, rec);
  const adds = rec ? [{ name: 'Video Premium', qty: '2' }, { name: 'Carrusel', qty: 1 }] : [];
  return { cat: c.key, plan: pl.name, rec, parts, adds, r: planTeam(reglasCover.pagos, reglasFabrica.piezas, parts, adds) };
})));
const lineas = ['Gestión completa · Equilibrio · con grabación', 'Solo contenido · Ritmo · solo edición', 'Nada · X', 'Gestión completa', '', 'Solo contenido · Impacto · CON GRABACIÓN'].map((name) => ({ name, r: planOfLine(REDES, { name }) }));
const unir = [null, {}, { cover: { manager: 'A', edicion: 'B' } }, { v: 2, cover: { venta: 'X' }, editor: { pct: 40 }, diseno: { guion: 1 } }].map((g) => ({ g, r: mergePagos(g) }));
const etiquetas = [[0, 1], [0, 2], [1, 2], [1, 3], [2, 3]].map(([i, n]) => [i, n, partLabel(i, n)]);
const nombres = Object.keys(pz.items).concat(['grabacion', 'pack:p16', 'pack:nada', 'raro']).map((k) => [k, pieceName(pz, k), piecePrice(pz, k), alternatives(pz, k), isCount(pz, k)]);

writeFileSync(new URL('./cotizaciones.json', import.meta.url), `${JSON.stringify({ origen: 'rakun-web (rama fase-19)', fuentes, escenarios, calculos, managers, unaVez, equipos, lineas, unir, etiquetas, nombres })}\n`);
console.log(`cotizaciones.json: ${escenarios.length} planes editados · ${calculos.length} cotizaciones · ${calculos.reduce((s, c) => s + c.comisiones.flat().length, 0)} juegos de comisiones · ${managers.length} manager · ${equipos.length} equipos`);
