// Genera test/paridad/metricas.json ejecutando el JS ORIGINAL de rakun-web: metas.js (compute, status, val,
// rangos), admin-meta.js (loadAds) y admin-campanas.js (groupCampaigns, orden, día de campaña, vencimientos,
// regla de los leads, pista de la revisión). Con un reloj fijo y la hora de Colombia.
// Uso (desde rakun-app):  node test/paridad/generar_metricas.mjs "C:/Users/wburi/PÁGINA WEB RAKÜN"
// (se relanza solo con TZ=America/Bogota). Algunas funciones no se exportan: se copian los archivos a una
// carpeta temporal y se les agrega el export, sin tocar la web.
import { writeFileSync, readFileSync, mkdtempSync, copyFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { spawnSync } from 'node:child_process';

if (process.env.TZ !== 'America/Bogota') {
  const r = spawnSync(process.execPath, [...process.argv.slice(1)], { stdio: 'inherit', env: { ...process.env, TZ: 'America/Bogota' } });
  process.exit(r.status ?? 1);
}

const web = process.argv[2] || 'C:/Users/wburi/PÁGINA WEB RAKÜN';
const tmp = mkdtempSync(join(tmpdir(), 'rk-metricas-'));
for (const f of ['util.js', 'supa.js', 'config.js', 'metas.js', 'admin-meta.js', 'admin-campanas.js']) copyFileSync(`${web}/app/${f}`, join(tmp, f));
writeFileSync(join(tmp, 'admin-campanas.js'), `${readFileSync(join(tmp, 'admin-campanas.js'), 'utf8')}\nexport { sortCampaigns, bucketOf, hintOf };\n`);

// reloj fijo: viernes 27 nov 2026, 10:30 a. m. en Colombia
const AHORA = Date.parse('2026-11-27T15:30:00Z');
const RealDate = Date;
class FakeDate extends RealDate {
  constructor(...a) { if (a.length) super(...a); else super(AHORA); }
  static now() { return AHORA; }
}
globalThis.Date = FakeDate;
globalThis.document = { addEventListener() {} };
const mem = {};
globalThis.localStorage = { getItem: (k) => mem[k] ?? null, setItem: (k, v) => { mem[k] = String(v); } };

const imp = (f) => import(pathToFileURL(join(tmp, f)).href);
const M = await imp('metas.js');
const { loadAds } = await imp('admin-meta.js');
const C = await imp('admin-campanas.js');

/* ---------- metas ---------- */
const totales = [
  {}, { spend: null, impressions: 1000 }, { spend: 0, impressions: 0 },
  { spend: 125000, impressions: 30000, reach: 12000, clicks: 400, link_clicks: 310, video_3s: 7600, thruplay: 900, visitors: 150, leads: 6 },
  { spend: '98000.5', impressions: '15000', reach: '4000', clicks: '150', link_clicks: 0, video_3s: 0, thruplay: null, visitors: 0, leads: 2 },
  { spend: 19000, impressions: 1234, reach: 1234, link_clicks: 9, video_3s: 333, thruplay: 12, visitors: 40, leads: 1 },
  { spend: 7, impressions: 3, reach: 1, clicks: 1, video_3s: 3, thruplay: 3, visitors: 1, leads: 1 },
];
const calc = totales.map((t) => {
  const v = M.compute(t);
  return { t, v, st: Object.fromEntries(Object.keys(v).map((k) => [k, M.status(k, v[k])])), val: Object.fromEntries(Object.keys(v).map((k) => [k, M.val(k, v[k])])) };
});
const formatos = [0, 1, 999, 1000, 1234.5, 2.45, 1.25, 0.05, 15000.4, 1234567.89, 4499.5].flatMap((n) => Object.keys(M.METRICS).map((k) => [k, n, M.METRICS[k].fmt(n)]));
const guardados = { cpm: { good: 4000, bad: 7000 }, ctr: { good: 2 }, nada: { good: 1 }, hook: { good: 'x', bad: 10 } };
M.applyRanges(guardados);
const conRangos = calc.map(({ v }) => Object.fromEntries(Object.keys(v).map((k) => [k, M.status(k, v[k])])));
const rangos = Object.fromEntries(Object.entries(M.METRICS).map(([k, m]) => [k, [m.good, m.bad]]));

/* ---------- loadAds (con un sb de mentira) ---------- */
const filas = [
  { campaign: 'RAK%C3%9CN+%7C+Leads', ad: 'Video+1', visitors: 10, views: 12, leads: 1, won: 0, sold: 0, spend: 20000, impressions: 5000, reach: 3000, clicks: 80, link_clicks: 60, video_3s: 1200, thruplay: 150, adset: 'Conjunto A', first_day: '2026-11-20', last_day: '2026-11-26' },
  { campaign: 'RAKÜN | Leads', ad: 'Video 1', visitors: 5, views: 6, leads: 2, won: 1, sold: 1990000, spend: 10000, impressions: 2000, reach: 1500, clicks: 30, link_clicks: 25, video_3s: 600, thruplay: 70, whatsapp: 2 },
  { campaign: 'RAKÜN | Leads', ad: 'Video 2', visitors: 0, leads: 0, spend: 30000, impressions: 9000, reach: 5000, link_clicks: 20, video_3s: 900, thruplay: 40, adset: 'Conjunto A', first_day: '2026-11-20', last_day: '2026-11-26' },
  { campaign: 'Otra campaña', ad: 'Carrusel', visitors: 0, leads: 0, spend: 5000, impressions: 3000, reach: 2900, link_clicks: 2, adset: 'Conjunto B', first_day: '2026-10-01', last_day: '2026-10-20' },
  { campaign: 'Nombre viejo', ad: 'Carrusel', visitors: 4, leads: 1, spend: null },
  { campaign: '120200000000000001', ad: '120211111111111111', visitors: 3, leads: 0, spend: null },
  { campaign: 'Sin gasto', ad: 'Reel', visitors: 7, leads: 0, spend: null },
];
const leads = [
  { id: 'l1', name: 'Ana', plan: 'Redes', status: 'nueva', created_at: '2026-11-27T15:00:00Z', utm_source: 'meta', utm_campaign: 'RAKÜN | Leads', utm_content: 'Video 1' },
  { id: 'l2', name: 'Bea', plan: 'Web', status: 'contactado', created_at: '2026-11-26T15:00:00Z', utm_source: 'meta', utm_campaign: 'RAK%C3%9CN+%7C+Leads', utm_content: 'Video+1' },
  { id: 'l3', name: 'Caro', plan: null, status: 'nueva', created_at: '2026-11-27T13:00:00Z', utm_source: 'meta', utm_campaign: 'Nueva', utm_content: 'Story' },
  { id: 'l4', name: 'Dani', status: 'nueva', created_at: '2026-11-27T15:20:00Z', utm_source: null, utm_campaign: 'X', utm_content: 'Y' },
  { id: 'l5', name: 'Eli', status: 'nueva', created_at: '2026-11-25T20:00:00Z', utm_source: 'meta', utm_campaign: 'Otra campaña', utm_content: null },
];
const nombres = [{ ad_id: '120211111111111111', ad_name: 'Reel ID', campaign_name: 'RAKÜN | Leads' }];
const chain = (data) => { const p = Promise.resolve({ data, error: null }); const o = new Proxy(function () {}, { get: (_, k) => (k === 'then' ? p.then.bind(p) : () => o), apply: () => o }); return o; };
const sb = {
  rpc: async () => ({ data: JSON.parse(JSON.stringify(filas)), error: null }),
  from: (t) => chain(t === 'leads' ? leads : t === 'meta_insights' ? nombres : []),
};
const cargados = await loadAds(sb, { ads: [] }, 30);
const ads = cargados.ads.map((a) => ({ ...a, list: a.list.map((x) => x.id) }));

/* ---------- campañas ---------- */
const grupos = C.groupCampaigns(cargados.ads);
const resumen = (gs) => gs.map((c) => ({ name: c.name, t: c.t, first: c.first, last: c.last, sets: [...c.sets.values()].map((s) => ({ name: s.name, t: s.t, ads: s.ads.map((a) => a._i) })), ads: c.ads.map((a) => a._i), day: C.campDay(c), state: C.campState(c)[0] }));
const ordenes = {};
for (const by of ['recientes', 'gasto', 'formularios', 'nombre']) {
  for (const pins of [[], ['Otra campaña'], ['Sin gasto', 'RAKÜN | Leads']]) {
    mem['rakun:cp:sort'] = JSON.stringify(by);
    mem['rakun:cp:pins:rakun'] = JSON.stringify(pins);
    ordenes[`${by}|${pins.join(',')}`] = C.sortCampaigns(grupos, 'rakun').map((c) => c.name);
  }
}
const tareas = [
  { id: 't1', kind: 'tarea', due_at: '2026-11-27T14:00:00Z' },
  { id: 't2', kind: 'tarea', due_at: '2026-11-27T22:00:00Z' },
  { id: 't3', kind: 'revision', camp_day: 7, campaign: 'RAKÜN | Leads' },
  { id: 't4', kind: 'revision', camp_day: 3, campaign: 'RAKÜN | Leads' },
  { id: 't5', kind: 'config', camp_day: 30, campaign: 'RAKÜN | Leads' },
  { id: 't6', kind: 'tarea' },
  { id: 't7', kind: 'tarea', due_at: '2026-11-28T20:00:00Z' },
  { id: 't8', kind: 'tarea', due_at: '2026-12-04T20:00:00Z' },
  { id: 't9', kind: 'tarea', due_at: '2026-11-20T20:00:00Z' },
  { id: 't10', kind: 'tarea', due_at: '2026-11-26T20:00:00Z' },
  { id: 't11', kind: 'tarea', due_at: '2026-11-27T15:50:00Z' },
  { id: 't12', kind: 'regla', campaign: 'RAKÜN | Leads', rule: { sla: 15, from: 8, to: 19, days: [1, 2, 3, 4, 5, 6] } },
  { id: 't13', kind: 'regla', rule: { sla: 120, from: 11, to: 12, days: [0] } },
  { id: 't14', kind: 'regla', campaign: 'Nada', rule: null },
  { id: 't15', kind: 'tarea', due_at: '2026-11-20T20:00:00Z', done_at: '2026-11-21T20:00:00Z' },
  { id: 't16', kind: 'revision', camp_day: 6, campaign: 'RAKÜN | Leads' },
];
const camp = grupos.find((c) => c.name === 'RAKÜN | Leads');
const seg = tareas.map((f) => {
  const due = C.dueOf(f, camp.first);
  const [big, , cls] = C.dueLabel(due, f.done_at);
  const rule = f.kind === 'regla' ? C.ruleStatus(f, leads) : null;
  const hint = C.hintOf(f, camp, {});
  return {
    id: f.id, due: due ? due.toISOString() : null, big, cls, bucket: C.bucketOf(f, due),
    rule: rule ? { n: rule.n, text: rule.text, due: [rule.due[0], rule.due[2]] } : null,
    hint: hint ? [...hint.matchAll(/<b>([^<]*)<\/b>(?: \(([^)]*)\))?/g)].map((m) => [m[1], m[2] || null]) : null,
  };
});
const pend = C.pendingCount(tareas);

/* ---------- 00 · Mis pendientes: lo asignado a mí (myFollowups con un sb de mentira) ---------- */
const inicios = [{ campaign_name: 'RAKÜN | Leads', day: '2026-11-20' }, { campaign_name: 'RAKÜN | Leads', day: '2026-11-22' }];
const abiertas = tareas.filter((f) => !f.done_at);
const sbMio = { from: (t) => chain(t === 'followups' ? abiertas : t === 'leads' ? leads : t === 'meta_insights' ? inicios : []) };
const mine = await C.myFollowups(sbMio, { id: 'yo' });
const caja = C.myFollowupsHTML(mine);
const mio = {
  inicios,
  list: mine.list.map(({ f, due }) => [f.id, due ? due.toISOString() : null]),
  rules: mine.rules.map((f) => f.id),
  badge: C.myFollowupsBadge(mine),
  hoy: caja.match(/<p class="cp__today">([\s\S]*?)<\/p>/)?.[1].replace(/<span class="mono">Hoy<\/span>/, '').replace(/<[^>]+>/g, '').replace(/&laquo;|&raquo;/g, '').trim() || null,
};

rmSync(tmp, { recursive: true, force: true });
writeFileSync(new URL('./metricas.json', import.meta.url), `${JSON.stringify({ origen: 'rakun-web (rama fase-20)', ahora: new RealDate(AHORA).toISOString(), calc, formatos, guardados, conRangos, rangos, filas, leads, nombres, ads, grupos: resumen(grupos), ordenes, tareas, seg, pend, mio })}\n`);
console.log(`metricas.json: ${calc.length} totales · ${formatos.length} formatos · ${ads.length} anuncios · ${grupos.length} campañas · ${Object.keys(ordenes).length} órdenes · ${seg.length} tareas`);
