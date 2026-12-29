// Il telefono del comandante (modalità TV e telefoni): si entra con il QR code della propria parte,
// si vedono le proprie carte e una piccola mappa; si gioca toccando i riquadri della carta e poi i bersagli.
// La TV (il gioco Godot) tiene la partita: il telefono riceve lo stato e gli ordini possibili, e manda quello scelto.
import { creaRete, RADICE, svela } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const FAZ = { us: ['USA', '#1f6d3a'], ge: ['Germania', '#12616b'], lr: ['LRDG', '#9e7317'], it: ['Italia', '#452a18'], br: ['Breakers', '#d49905'], lf: ['LFA', '#0094ad'], su: ['URSS', '#9e2124'], de: ['Germania', '#2e7873'] };
const L = 200;
const ALRIPARO = 30, RIPRENDI = 40, SCAMBIA = 20, VEIC = 10, EQUIP = 50, TRASP = 60;
const NOMI = { muovi: 'Muovi', attacca: 'Attacca', controlla: 'Controlla', esplora: 'Esplora', ricognizione: 'Ricognizione', nascondi: 'Nascondi', sopprimi: 'Sopprimi', rinforza: 'Rinforza',
  ispira: 'Ispira', comanda: 'Comanda', dirigi: 'Dirigi', infiltra: 'Infiltra', punta: 'Punta', bombarda: 'Bombarda', ripara: 'Ripara', anticarro: 'Anticarro', demolisci: 'Demolisci',
  mitraglia: 'Mitraglia', sorveglia: 'Sorveglia', naviga: 'Naviga', guida: 'Guida', mina: 'Mina', granata: 'Granata', bomba: 'Bomba', aereo: 'Supporto Aereo',
  traccia: 'Traccia', impulso: 'Impulso', porte: 'Porte', assalto: 'Assalto', riposiziona: 'Riposiziona', perlustra: 'Perlustra', sostegno: 'Sostegno', forza: 'Forza',
  pronti: 'Pronti', contraerea: 'Contraerea', fumo: 'Fumo', vigila: 'Vigila', fiamme: 'Fiamme', missione: 'Punto missione' };

let D = null;             // dati.json
let rete = null;
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let posto = q.has('p') ? Number(q.get('p')) : 0;
let nome = carica('undaunted_nome');
let errore = '';
let entrato = false;
let dati = null, P = null;   // stato pubblico e parte privata
let versione = '';
let sel = null;              // {c, o, x, b, tipo}
let inviato = false;
let vista = null;            // {x, y, w, h} riquadro della mappa
let stacca = [];

function carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
function salva(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ok */ } }
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const nomePedina = (b) => (b.startsWith('v_') ? D.veicoli[b].nome : D.pedine[b].nome);
const NOMI_EXTRA = { 30: 'Al riparo (in riserva)', 45: 'Punto missione' };

// ---------------------------------------------------------------- ingresso
function disegnaIngresso() {
  app.innerHTML = `<div class="ingresso"><div class="logo">UNDAUNTED</div>
    <input id="nome" class="campo" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <input id="codice" class="campo" maxlength="4" placeholder="CODICE" value="${esc(codice)}" autocomplete="off" autocapitalize="characters" style="letter-spacing:8px">
    <button id="entra" class="bottone rosso" style="font-size:25px;padding:12px 44px">ENTRA</button>
    <div class="errore">${esc(errore)}</div>
    <div class="piccolo">Il campo di battaglia è sulla TV; qui tieni le carte e dai gli ordini.</div></div>`;
  document.getElementById('nome').addEventListener('input', (e) => { nome = e.target.value; });
  document.getElementById('codice').addEventListener('input', (e) => { codice = e.target.value.toUpperCase(); });
  document.getElementById('entra').addEventListener('click', entra);
}

async function entra() {
  sbloccaAudio();
  nome = (nome || '').trim().slice(0, 14);
  codice = (codice || '').trim().toUpperCase();
  if (!nome) { errore = 'Scrivi il tuo nome.'; return disegnaIngresso(); }
  if (codice.length !== 4) { errore = 'Scrivi il codice di 4 lettere che vedi sulla TV.'; return disegnaIngresso(); }
  errore = '';
  salva('undaunted_nome', nome);
  try {
    if (!D) {
      D = await (await fetch('dati.json')).json();
      // Callisto 2200: carte e missioni in un file a parte
      try { const c = await (await fetch('callisto.json')).json(); Object.assign(D.tipi, c.tipi); Object.assign(D.pedine, c.pedine); D.scenari = D.scenari.concat(c.scenari); } catch (e) { /* senza Callisto */ }
      // Stalingrad: carte e pedine (gli scenari li compone la campagna e arrivano con lo stato)
      try { const c = await (await fetch('stalingrad.json')).json(); Object.assign(D.tipi, c.tipi); Object.assign(D.pedine, c.pedine); } catch (e) { /* senza Stalingrad */ }
    }
    if (!rete) { rete = creaRete(); await rete.init(); }
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) throw new Error('Stanza non trovata: controlla il codice.');
    const s = await rete.get(`${RADICE}/${codice}/seats/${posto}`);
    if (s && s.uid && s.uid !== rete.uid) throw new Error(`Questa parte è già presa da ${s.name}: inquadra l'altro codice.`);
    await rete.set(`${RADICE}/${codice}/seats/${posto}`, { uid: rete.uid, name: nome });
    rete.set(`${RADICE}/${codice}/members/${rete.uid}`, true).catch(() => {});
    entrato = true;
    try { if ('wakeLock' in navigator) navigator.wakeLock.request('screen').catch(() => {}); } catch (e) { /* ok */ }
    for (const f of stacca) f();
    stacca = [rete.on(`${RADICE}/${codice}/game`, (v) => { if (v && v.d) ricevi(v.d); })];
    disegna();
  } catch (e) { errore = String(e?.message || e); disegnaIngresso(); }
}

function ricevi(testo) {
  let d; try { d = JSON.parse(testo); } catch (e) { return; }
  if (!d || d.fase !== 'gioco') return;
  let p = null;
  const v = d.priv?.[String(posto)];
  if (v) { try { p = JSON.parse(svela(v, rete.uid + codice)); } catch (e) { p = null; } }
  const primaMio = tocca();
  const nuovaMappa = !dati || dati.sc !== d.sc;
  dati = d; P = p; sel = null; inviato = false;
  if (nuovaMappa) vista = null;
  document.body.className = scen().gioco === 'africa' ? 'africa' : (scen().gioco === 'callisto' ? 'callisto' : (scen().gioco === 'stalingrado' ? 'stalingrado' : ''));
  document.documentElement.style.setProperty('--faz', FAZ[scen().faz[io()]]?.[1] || '#1f6d3a');
  for (const e of d.ev || []) if (e.e === 'dadi') suona(e.ok ? 'colpo' : 'tocca');
  if (tocca() && !primaMio) { suona('turno'); try { navigator.vibrate?.(120); } catch (e) { /* ok */ } }
  disegna();
}
const scen = () => dati.pub.sc_st || D.scenari.find((s) => s.id === dati.sc);
const st = () => scen().gioco === 'stalingrado';
const imgPed = (b) => (st() ? 'st_' + b : b);
function io() { if (!dati) return posto; for (let g = 0; g < 2; g++) if (dati.gp[g].tipo === 'telefono' && Number(dati.gp[g].slot) === posto) return g; return posto; }
function tocca() {
  if (!dati || !P || inviato) return false;
  const S = dati.pub; const g = io();
  if (S.fase === 'iniziativa') return P.sc === -1;
  return (S.fase === 'turno' || S.fase === 'posa') && S.turno === g;
}

function manda(cmd) {
  if (inviato) return;
  inviato = true; sel = null;
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k: 'c', v: JSON.stringify(cmd) }).catch(() => { inviato = false; disegna(); });
  suona('carta');
  setTimeout(() => { if (inviato) { inviato = false; disegna(); } }, 6000);
  disegna();
}
const ordina = (x) => manda(x === undefined ? { t: 'az', c: sel.c, i: sel.o.i } : { t: 'az', c: sel.c, i: sel.o.i, x });

// ---------------------------------------------------------------- mappa
const tav = () => !!scen().tavola;
const angolo = (t) => { const z = scen().tessere[t]; if (tav()) return [z.c[0] - L / 2, z.c[1] - L / 2]; return [z.c * L, z.r * L]; };
const mezzo = (t) => { const [x, y] = angolo(t); return [x + L / 2, y + L / 2]; };
const dentro = (x, y, P) => { let c = false; for (let i = 0, j = P.length - 1; i < P.length; j = i++) { const [xi, yi] = P[i], [xj, yj] = P[j]; if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) c = !c; } return c; };
const parola = (s) => (tav() ? s.replace('le tessere verdi', 'gli spazi verdi').replace('la tessera verde', 'lo spazio verde').replace('la tessera', 'lo spazio').replace('tessere', 'spazi').replace('tessera', 'spazio') : s);
let _adj = {};
function adj(t) {
  const k = dati.sc; if (!_adj[k]) {
    const T = scen().tessere;
    if (tav()) { _adj[k] = T.map((z) => z.adj); return _adj[k][t]; }
    _adj[k] = T.map((a, i) => T.map((b, j) => j).filter((j) => { const b = T[j]; const c = Math.abs(a.c - b.c), r = Math.abs(a.r - b.r); return i !== j && ((c === 1 && r < 0.99) || (r === 1 && c < 0.99)); }));
  }
  return _adj[k][t];
}
const aBordo = (v) => { const r = ['', '', '']; for (const b in dati.pub.u) { const u = dati.pub.u[b]; if (u.st === 1 && u.v === v) r[u.p] = b; } return r; };
const visto = (b) => (!b.startsWith('v_') && dati.pub.u[b].v ? dati.pub.u[b].v : b);

function evidenze() {
  const t = {}, p = {}, bordi = [];
  if (!tocca()) return { t, p, bordi };
  const S = dati.pub;
  if (S.fase === 'posa') {
    for (const o of P.posa || []) { if (o.y === undefined) t[o.x] = '#73f266'; else if (o.z === (sel?.tipo || (S.posa.u ? 'u' : 'c'))) bordi.push([o.x, o.y, o]); }
    return { t, p, bordi };
  }
  if (!sel?.o) return { t, p, bordi };
  const o = sel.o, x = sel.x;
  if (o.m === 'passi') { for (const w of o.l) if (w.length > x.length && x.every((k, i) => w[i] === k) && w[x.length] >= 0) t[w[x.length]] = '#73f266'; }
  else if (o.m === 'meta') { for (const w of o.l) if (w.length && w[w.length - 1] >= 0) t[w[w.length - 1]] = '#73f266'; }
  else if (o.m === 'dirigi') { for (const w of o.l) { if (sel.b) { if (w.b === sel.b && w.p[w.p.length - 1] >= 0) t[w.p[w.p.length - 1]] = '#73f266'; } else p[visto(w.b)] = ['#73f266', '']; } }
  else if (o.m === 'bersaglio') {
    for (const w of o.l) {
      const da = S.u[carta(sel.c).ped]?.t;
      if (w.b === 'str' && tav()) t[Number(w.o)] = '#ff5233';
      else if (w.b === 'porta') { const pp = S.porte[Number(w.o)]; t[pp[0] === da ? pp[1] : pp[0]] = '#ff5233'; }
      else if (w.b === 'str') t[da] = '#ff5233';
      else if (w.b.includes(':')) t[Number(w.b.split(':')[1])] = '#ff5233';
      else p[w.b] = ['#ff5233', Math.round(w.p * 100) + '%'];
    }
  }
  else if (o.m === 'traccia') { if (x.length < o.x) for (const k of o.l) if (!x.includes(k) && (!x.length || x.some((z) => adj(z).includes(k)))) t[k] = '#73f266'; }
  else if (o.m === 'tessera') for (const k of o.l) t[k] = '#ffd140';
  else if (o.m === 'unita') for (const b of o.l) p[visto(b)] = ['#73f266', ''];
  else if (o.m === 'naviga') { if (x.length < o.x) { for (const k of adj(o.da)) t[k] = '#73f266'; for (const z of x) for (const k of adj(z)) t[k] = '#73f266'; } for (const z of x) delete t[z]; }
  else if (o.m === 'sorveglia') { if (x.length < o.x) for (const k of o.l) if (!x.includes(k)) t[k] = '#73f266'; }
  else if (o.m === 'mina') for (const k of o.l) if (k[1] === sel.tipo) bordi.push([o.da, k[0], k]);
  return { t, p, bordi };
}

// Callisto: la tavola originale (1400 x 1400) con gli spazi disegnati sopra
function svgTavola() {
  const S = dati.pub, sc = scen(), T = sc.tessere;
  if (!vista) { let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9; for (const z of T) for (const [x, y] of z.p) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); } vista = { x: x0 - 20, y: y0 - 20, w: x1 - x0 + 40, h: y1 - y0 + 40 }; }
  const ev = evidenze();
  const img = (f, x, y, w, h, extra = '') => `<image href="img/${f}.webp" x="${x}" y="${y}" width="${w}" height="${h}" ${extra}/>`;
  let s = `<svg viewBox="${vista.x} ${vista.y} ${vista.w} ${vista.h}" preserveAspectRatio="xMidYMid meet">` + img(sc.tavola, 0, 0, 1400, 1400);
  for (const t in ev.t) s += `<polygon points="${T[t].p.map((q) => q.join(',')).join(' ')}" fill="${ev.t[t]}" fill-opacity=".28" stroke="${ev.t[t]}" stroke-width="6"/>`;
  T.forEach((z, t) => {
    const [cx, cy] = z.c, r = z.rag || 60;
    if (S.str[t]) s += img(`segnalini/c_${S.str[t]}`, cx + r * 0.55 - 26, cy - r * 0.55 - 26, 52, 52);
    if (S.civ && S.civ[t]) s += img(`segnalini/c_${S.civ[t]}`, cx - r * 0.55 - 24, cy + r * 0.55 - 24, 48, 48);
    let k = 0;
    for (let g = 0; g < 2; g++) if (S.ct[t][g] > 0) { const d = S.ct[t][g] === 2 ? 40 : 30; s += img(`segnalini/${sc.faz[g]}_${S.ct[t][g]}`, cx - r * 0.62 + k * 36 - d / 2, cy - r * 0.62 - d / 2, d, d); k++; }
  });
  for (const q of S.porte || []) s += img('segnalini/c_porta', q[2] - 37, q[3] - 9, 74, 18);
  (sel?.x && Array.isArray(sel.x) ? sel.x : []).forEach((t, i) => { if (t >= 0) { const [x, y] = T[t].c; s += `<circle cx="${x}" cy="${y}" r="20" fill="#59f2ff"/><text x="${x}" y="${y + 9}" text-anchor="middle" font-size="26" font-family="Stencil" fill="#04202a">${i + 1}</text>`; } });
  const per = {};
  for (const b in S.u) { const u = S.u[b]; if (u.st === 1 && u.t >= 0) (per[u.t] ||= []).push(b); }
  const mia = sel ? carta(sel.c)?.ped : '';
  for (const t in per) {
    const l = per[t].sort((a, b) => S.u[a].g - S.u[b].g || (a < b ? -1 : 1));
    const n = l.length, z = T[t], r = z.rag || 60, d = Math.max(42, Math.min(76, r * (n === 1 ? 1.05 : n <= 2 ? 0.8 : 0.62))), col = Math.min(n, 3), righe = Math.ceil(n / col);
    l.forEach((b, i) => {
      const rr = Math.floor(i / col), nr = Math.min(col, n - rr * col);
      const cx = z.c[0] + (i % col - (nr - 1) / 2) * d * 1.04, cy = z.c[1] + 8 + (rr - (righe - 1) / 2) * d * 0.98;
      const giu = S.u[b].s === 1, arm = D.pedine[b]?.arm === 1;
      const e = ev.p[b]; const c = e ? e[0] : (mia === b ? '#ffe65a' : '');
      s += `<g class="ped" data-b="${b}">${c ? `<circle cx="${cx}" cy="${cy}" r="${d / 2 + 7}" fill="${c}"/>` : ''}`;
      if (arm) s += (giu ? `<circle cx="${cx}" cy="${cy + d * 0.45}" r="${d * 0.46}" fill="#d81e19d9"/>` : '') + img(`pedine/${b}`, cx - d * 0.6, cy - d * 0.7, d * 1.2, d * 1.3, 'preserveAspectRatio="xMidYMid meet"');
      else s += `<circle cx="${cx + 2}" cy="${cy + 4}" r="${d / 2}" fill="#0007"/>` + img(`pedine/${b}${giu ? '_s' : ''}`, cx - d / 2, cy - d / 2, d, d);
      if (e && e[1]) s += `<rect x="${cx - 32}" y="${cy - d / 2 - 22}" width="64" height="32" fill="#04161cf0" stroke="${e[0]}" stroke-width="2"/><text x="${cx}" y="${cy - d / 2 + 3}" text-anchor="middle" font-size="25" font-family="Stencil" fill="#e8fbff">${e[1]}</text>`;
      s += '</g>';
    });
  }
  return s + '</svg>';
}

function svgMappa() {
  if (tav()) return svgTavola();
  const S = dati.pub, sc = scen(), T = sc.tessere;
  let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  T.forEach((_, t) => { const [x, y] = angolo(t); x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x + L); y1 = Math.max(y1, y + L); });
  if (!vista) vista = { x: x0 - 8, y: y0 - 8, w: x1 - x0 + 16, h: y1 - y0 + 16 };
  const ev = evidenze();
  let s = `<svg viewBox="${vista.x} ${vista.y} ${vista.w} ${vista.h}" preserveAspectRatio="xMidYMid meet">`;
  const img = (f, x, y, w, h, extra = '') => `<image href="img/${f}.webp" x="${x}" y="${y}" width="${w}" height="${h}" ${extra}/>`;
  T.forEach((z, t) => {
    const [x, y] = angolo(t); const [cx, cy] = mezzo(t);
    s += img(`tessere/${z.id}`, x, y, L, L, `preserveAspectRatio="none" transform="rotate(${z.rot * 90} ${cx} ${cy})"`) + `<rect x="${x}" y="${y}" width="${L}" height="${L}" fill="none" stroke="#0007" stroke-width="2"/>`;
    if (S.str[t]) s += img(`segnalini/${S.str[t]}`, x + 28, y + 40, 144, 120);
    if (z.fuga) s += img('segnalini/fuga', x + 152, y + 6, 44, 44);
    if (st()) {
      let k2 = 0; const pos = () => [x + 152, y + 64 + 40 * k2++];
      if (S.tun[t] && !(S.tun_via || []).includes(t)) s += img('segnalini/st_tunnel', x + 6, y + 146, 48, 40);
      if (S.mis[t]) { const [a, b] = pos(); s += img('segnalini/st_mp0', a, b, 40, 40); }
      if (S.fuga[t]) { const [a, b] = pos(); s += img('segnalini/st_fuga', a, b, 38, 38); }
      if (S.mpt[t] > 0) { const [a, b] = pos(); s += img('segnalini/st_mp1', a, b, 40, 40) + (S.mpt[t] > 1 ? `<text x="${a + 34}" y="${b + 40}" font-size="24" font-family="Stencil" fill="#fff" stroke="#000" stroke-width="1">${S.mpt[t]}</text>` : ''); }
      if (S.fumo[t]) s += img(`segnalini/st_${S.fumo[t].slice(0, 2)}_fumo${['A', 'B'].includes(D.pedine[S.fumo[t]]?.sq?.[0]) ? D.pedine[S.fumo[t]].sq[0] : 'A'}`, x + 58, y + 58, 84, 84, 'opacity=".8"');
      for (const mg in S.vig || {}) if (S.vig[mg] === t) s += img(`segnalini/st_vig_${mg.slice(0, 2)}${['A', 'B'].includes(D.pedine[mg]?.sq?.[0]) ? D.pedine[mg].sq[0] : 'A'}`, x + 72, y + 140, 52, 52);
    }
    if (S.ob[t] > 0) s += S.ob[t] <= 3 ? img(`segnalini/${st() ? 'st_ob' : 'ob'}${S.ob[t]}`, x + 150, y + 4, 48, 40) : `<rect x="${x + 150}" y="${y + 4}" width="48" height="40" fill="#9e5c29"/><text x="${x + 174}" y="${y + 34}" font-size="30" text-anchor="middle" fill="#fff" font-family="Stencil">${S.ob[t]}</text>`;
    if (z.radio) s += img('segnalini/radio', x + 152, y + 52, 40, 40);
    let k = 0;
    for (let g = 0; g < 2; g++) if (S.ct[t][g] > 0) { const d = S.ct[t][g] === 2 ? 48 : 34; s += img(`segnalini/${sc.faz[g]}_${S.ct[t][g]}`, x + 27 - d / 2, y + 27 - d / 2 + k * 43, d, d); k++; }
  });
  const conf = (a, b) => { const [ax, ay] = angolo(a), [bx, by] = angolo(b); return [(Math.max(ax, bx) + Math.min(ax, bx) + L) / 2, (Math.max(ay, by) + Math.min(ay, by) + L) / 2]; };
  for (const m of S.mine) { const [x, y] = conf(m[0], m[1]); s += st() ? img(`segnalini/${minaSt(m)}`, x - 22, y - 22, 44, 44) : img(`segnalini/mina_${m[2]}`, x - 19, y - 17, 38, 34); }
  for (const t in ev.t) { const [x, y] = angolo(Number(t)); s += `<rect x="${x + 4}" y="${y + 4}" width="${L - 8}" height="${L - 8}" fill="${ev.t[t]}" fill-opacity=".25" stroke="${ev.t[t]}" stroke-width="8"/>`; }
  (sel?.x && Array.isArray(sel.x) ? sel.x : []).forEach((t, i) => { if (t >= 0) { const [x, y] = mezzo(t); s += `<circle cx="${x}" cy="${y}" r="22" fill="#ffd94d"/><text x="${x}" y="${y + 10}" text-anchor="middle" font-size="28" font-family="Stencil" fill="#2b2205">${i + 1}</text>`; } });
  for (let g = 0; g < 2; g++) if (S.p[g].mira >= 0) { const [x, y] = mezzo(S.p[g].mira); s += img(`segnalini/${sc.faz[g]}_mira`, x + 26, y + 26, 68, 68); }
  // pedine
  const per = {};
  for (const v in S.v) if (S.v[v].st === 1) (per[S.v[v].t] ||= []).push(v);
  for (const b in S.u) { const u = S.u[b]; let t = u.t; if (S.nasc === b && P?.nt !== undefined) t = P.nt; if (u.st === 1 && !u.v && t >= 0) (per[t] ||= []).push(b); }
  const mia = sel ? carta(sel.c)?.ped : '';
  for (const t in per) {
    const l = per[t].sort((a, b) => { const ga = (S.v[a] || S.u[a]).g, gb = (S.v[b] || S.u[b]).g; return ga - gb || (a < b ? -1 : 1); });
    const n = l.length, col = n <= 4 ? 2 : 3, d = (n > 6 ? 0.29 : [0, 0.58, 0.47, 0.44, 0.44, 0.34, 0.34][n]) * L, righe = Math.ceil(n / col); const [x, y] = angolo(Number(t));
    l.forEach((b, i) => {
      const r = Math.floor(i / col), nr = Math.min(col, n - r * col);
      const cx = x + L * 0.5 + (i % col - (nr - 1) / 2) * (d + 4), cy = y + L * 0.56 + (r - (righe - 1) / 2) * (d * 0.94 + 2);
      const vei = b.startsWith('v_'); const giu = vei ? S.v[b].d >= 3 : S.u[b].s === 1;
      const e = ev.p[b]; const c = e ? e[0] : (mia && visto(mia) === b ? '#ffe65a' : '');
      const sopr = giu && !(st() && D.pedine[b]?.arm === 1);
      s += `<g class="ped" data-b="${b}"><circle cx="${cx + 2}" cy="${cy + 4}" r="${d / 2}" fill="#0007"/>${c ? `<circle cx="${cx}" cy="${cy}" r="${d / 2 + 7}" fill="${c}"/>` : ''}` + img(`pedine/${imgPed(b)}${sopr ? '_s' : ''}`, cx - d / 2, cy - d / 2, d, d);
      if (st() && S.u[b]?.r === 1) s += img('segnalini/st_rotta', cx + d * 0.1, cy - d * 0.6, d * 0.6, d * 0.5);
      if (vei) { aBordo(b).forEach((o, k) => { const ox = cx + (k - 1) * d * 0.36, oy = cy + d * 0.52, r2 = d * 0.18; s += o ? `<circle cx="${ox}" cy="${oy}" r="${r2 + 2}" fill="#1f140a"/>` + img(`pedine/${o}${S.u[o].s ? '_s' : ''}`, ox - r2, oy - r2, r2 * 2, r2 * 2) : `<circle cx="${ox}" cy="${oy}" r="${r2 * 0.8}" fill="#1f140a99" stroke="#f3e8d0" stroke-width="1.5"/>`; });
        for (let k = 0; k < S.v[b].d; k++) s += img('segnalini/danno', cx - d * 0.55 + k * d * 0.2, cy - d * 0.55, d * 0.26, d * 0.26); }
      if (e && e[1]) s += `<rect x="${cx - 32}" y="${cy - d / 2 - 22}" width="64" height="32" fill="#1f140af0" stroke="${e[0]}" stroke-width="2"/><text x="${cx}" y="${cy - d / 2 + 3}" text-anchor="middle" font-size="25" font-family="Stencil" fill="#fff5db">${e[1]}</text>`;
      s += '</g>';
    });
  }
  ev.bordi.forEach(([a, b], i) => { const [x, y] = conf(a, b); s += `<g class="bordo" data-i="${i}"><circle cx="${x}" cy="${y}" r="26" fill="#ffd94d" stroke="#33200a" stroke-width="3"/><text x="${x}" y="${y + 13}" text-anchor="middle" font-size="40" font-family="Stencil" fill="#2b2205">+</text></g>`; });
  return s + '</svg>';
}

const carta = (c) => (P?.C || []).find((k) => k.c === c);
// Stalingrad: segnalino della mina (esercito, squadra del Geniere, lato)
function minaSt(m) {
  const f = scen().faz[m[3]]; let sq = (m[4] && D.pedine[m[4]]?.sq || '').slice(0, 1);
  if (f === 'su' && !['A', 'B'].includes(sq)) sq = 'A';
  if (f === 'de' && !['A', 'B', 'C'].includes(sq)) sq = '';
  return `st_mina_${f}_${sq}${m[2] === 'c' ? 'x' : ''}`;
}

function toccaTessera(t) {
  if (!tocca()) return;
  const ev = evidenze(); const S = dati.pub;
  if (S.fase === 'posa') { const o = (P.posa || []).find((k) => k.y === undefined && k.x === t); if (o) manda(o); return; }
  if (!sel?.o) return;
  const o = sel.o;
  if (o.m === 'passi') { if (!ev.t[t]) return; sel.x.push(t); if (!o.l.some((w) => w.length > sel.x.length && sel.x.every((k, i) => w[i] === k))) return ordina(sel.x); return disegna(); }
  if (o.m === 'meta') { const w = o.l.find((k) => k.length && k[k.length - 1] === t); if (w) ordina(w); return; }
  if (o.m === 'dirigi' && sel.b) { const w = o.l.find((k) => k.b === sel.b && k.p[k.p.length - 1] === t); if (w) ordina(w); return; }
  if (o.m === 'tessera') { if (o.l.includes(t)) ordina(t); return; }
  if (o.m === 'bersaglio') {
    if (!ev.t[t]) return;
    if (tav()) { const da = S.u[carta(sel.c).ped]?.t; const w = o.l.find((k) => (k.b === 'str' && Number(k.o) === t) || (k.b === 'porta' && t !== da && S.porte[Number(k.o)].slice(0, 2).includes(t))); if (w) ordina({ b: w.b, o: w.o }); return; }
    if (st()) { const l = o.l.filter((k) => k.b.includes(':') && Number(k.b.split(':')[1]) === t); if (l.length === 1) ordina({ b: l[0].b, o: '' }); else if (l.length > 1) { sel.bersagliT = l; disegna(); } return; }
    ordina({ b: 'str', o: '' }); return;
  }
  if (o.m === 'naviga' || o.m === 'sorveglia' || o.m === 'traccia') {
    if (sel.x.includes(t)) sel.x = sel.x.filter((k) => k !== t); else if (ev.t[t]) { sel.x.push(t); if (sel.x.length >= o.x) return ordina(sel.x); }
    return disegna();
  }
}
function toccaPedina(b) {
  if (!tocca()) return;
  const S = dati.pub;
  if (sel?.o) {
    const o = sel.o;
    if (o.m === 'bersaglio') {
      const l = o.l.filter((w) => w.b === b);
      if (l.length === 1) return ordina({ b, o: l[0].o });
      if (l.length > 1) { sel.vittime = l; return disegna(); }
      return toccaTessera((S.v[b] || S.u[b]).t);
    }
    if (o.m === 'unita') { const k = o.l.find((z) => z === b || visto(z) === b); if (k) ordina(k); return; }
    if (o.m === 'dirigi' && !sel.b) { const w = o.l.find((k) => k.b === b); if (w) { sel.b = b; disegna(); } return; }
    return toccaTessera((S.v[b] || S.u[b]).t);
  }
  const c = (P.C || []).find((k) => k.ped === b);
  if (c && S.fase === 'turno') { sel = { c: c.c }; disegna(); }
}

function scegliAzione(o) {
  suona('tocca');
  sel = { c: sel.c, o, x: [] };
  if (o.m === 'no') return ordina();
  if (o.m === 'unita' && o.l.length === 1) return ordina(o.l[0]);
  if (o.m === 'mina') { sel.tipi = [...new Set(o.l.map((k) => k[1]))]; sel.tipo = sel.tipi[0]; }
  disegna();
}

// ---------------------------------------------------------------- disegno
function celle(k) {
  const t = D.tipi[k], n = t.az.length, a = 526, b = 591; let l;
  if (t.lay) { l = []; const rr = t.lay.length === 2 ? [a, b] : [(a + b) / 2]; t.lay.forEach((q, i) => { if (q === 1) l.push([60, 396, rr[i]]); else { l.push([12, 226, rr[i]]); l.push([234, 446, rr[i]]); } }); return l; }
  if (t.cmd && n === 2) l = [[106, 350, a], [106, 350, b]]; else if (t.cmd) l = [[88, 226, a], [234, 370, a], [106, 350, b]]; else l = [[12, 226, a], [234, 446, a], [12, 226, b], [234, 446, b]];
  if (k === 'lr_sa') l = [l[0], l[1], l[3]]; if (k === 'it_ce') l = [l[0], l[1], [60, 400, b]];
  return l;
}
function istruzione() {
  const o = sel.o;
  switch (o.m) {
    case 'passi': return 'Tocca le tessere verdi in cui esplorare.';
    case 'meta': return 'Tocca la tessera verde in cui andare.';
    case 'dirigi': return sel.b ? 'Tocca la tessera di arrivo.' : 'Tocca la pedina da spostare.';
    case 'bersaglio': return 'Tocca un bersaglio: la percentuale è la probabilità.';
    case 'tessera': return 'Tocca una tessera gialla.';
    case 'gioco': return 'Scegli la carta giocata da usare di nuovo.';
    case 'unita': return 'Tocca la pedina.';
    case 'naviga': return `Tocca fino a ${o.x} tessere collegate.`;
    case 'sorveglia': return `Tocca fino a ${o.x} tessere.`;
    case 'mina': return 'Scegli il tipo e tocca un segno +.';
    case 'traccia': return `Tocca fino a ${o.x} spazi collegati fra loro.`;
    case 'porta': return 'Scegli la porta da aprire.';
  }
  return '';
}

function disegna() {
  if (!entrato) return disegnaIngresso();
  if (!dati) { app.innerHTML = `<div class="attesa"><div class="logo">UNDAUNTED</div><div>Ciao ${esc(nome)}, sei nella stanza ${esc(codice)}.<br>Aspetta che sulla TV inizi la missione.</div></div>`; return; }
  const S = dati.pub, sc = scen(), g = io(), fa = sc.faz[g], mio = tocca();
  const [pt, sotto] = dati.pt ? dati.pt[g] : ['', ''];
  let h = `<header><img src="img/segnalini/${fa}_2.webp" alt=""><div class="chi"><b>${FAZ[fa][0]}: ${esc(nome)}</b><div>${esc(sc.titolo)}, round ${S.round}. Mazzo ${S.p[g].mazzo.length}, scarti ${S.p[g].scarti.length}</div></div><div class="punti">${pt}<small>${sotto}</small></div></header>`;
  h += `<div class="mappa">${svgMappa()}</div>`;
  let info = (dati.log || []).slice(-1)[0]?.s || '';
  if (S.fase === 'fine') info = `Vince ${FAZ[sc.faz[S.esito.v]][0]}! ${S.esito.m}`;
  else if (inviato) info = 'Ordine inviato...';
  else if (mio && S.fase === 'iniziativa') info = "Iniziativa: tocca la carta da offrire. Il valore più alto comincia.";
  else if (mio && S.fase === 'posa') info = S.turno === 0 ? 'Tocca la tessera in cui nascondere il Guastatore.' : `Posa le mine: antiuomo ${S.posa.u}, anticarro ${S.posa.c}.`;
  else if (mio && sel?.o) info = parola(istruzione());
  else if (mio) info = 'Tocca a te: scegli una carta, o chiudi il turno.';
  else if (S.fase === 'iniziativa') info = "Aspetta la scelta dell'avversario.";
  h += `<div class="info ${mio ? 'mio' : ''}">${esc(info)}</div>`;
  if (!sel?.o) {
    const C = P?.C || [];
    h += `<div class="mano" style="--n:${C.length > 5 ? Math.ceil(C.length / 2) : Math.max(C.length, 1)}">` + (C.length ? C.map((c) => {
      const ne = c.k.endsWith('_ne'); const sop = c.ped && S.u[c.ped].st === 1 && S.u[c.ped].s === 1; const gia = !(P.mano || []).includes(c.c);
      return `<div class="c ${!mio || (S.fase === 'turno' && ne) ? 'spenta' : ''} ${gia ? 'attiva' : ''}" data-c="${c.c}"><img src="img/carte/${c.img}.webp" alt="${esc(c.n)}">${sop ? '<div class="sop">Soppressa</div>' : ''}</div>`;
    }).join('') : '<div class="vuota">Nessuna carta in mano</div>') + '</div>';
  }
  const b = [];
  if (mio && S.fase === 'posa' && S.turno === 1) for (const z of ['u', 'c']) if (S.posa[z]) b.push([z === 'u' ? 'Antiuomo' : 'Anticarro', (sel?.tipo || (S.posa.u ? 'u' : 'c')) === z ? 'verde' : '', () => { sel = { tipo: z }; disegna(); }]);
  if (mio && sel?.o) {
    const o = sel.o, x = sel.x;
    if (o.m === 'passi' && x.length && o.l.some((w) => w.length === x.length && w.every((k, i) => k === x[i]))) b.push(['Fermati qui', 'verde', () => ordina(sel.x)]);
    if (o.m === 'passi' || o.m === 'meta') { const f = o.l.find((w) => w[w.length - 1] === -1 && (o.m === 'meta' || (w.length === x.length + 1 && x.every((k, i) => w[i] === k)))); if (f) b.push(['Fuggi dal campo', 'rosso', () => ordina(f)]); if (!x.length && o.l.some((w) => !w.length)) b.push(['Schiera e resta', 'verde', () => ordina([])]); }
    if (o.m === 'dirigi' && sel.b) { const f = o.l.find((w) => w.b === sel.b && w.p[w.p.length - 1] === -1); if (f) b.push(['Fuggi dal campo', 'rosso', () => ordina(f)]); }
    if ((o.m === 'naviga' || o.m === 'sorveglia' || o.m === 'traccia') && x.length) b.push(['Conferma', 'verde', () => ordina(sel.x)]);
    if (o.m === 'porta') for (const i of o.l) { const pp = dati.pub.porte[i]; b.push([`Porta ${pp[0] + 1}-${pp[1] + 1}`, 'verde', () => ordina(i)]); }
    for (const w of sel.bersagliT || []) b.push([`${w.b.startsWith('edificio') ? 'Edificio' : 'Galleria'} ${Math.round(w.p * 100)}%`, 'rosso', () => ordina({ b: w.b, o: '' })]);
    if (o.m === 'mina') for (const t of sel.tipi) b.push([{ u: 'Antiuomo', c: 'Anticarro', viau: 'Togli antiuomo', viac: 'Togli anticarro' }[t], sel.tipo === t ? 'verde' : '', () => { sel.tipo = t; disegna(); }]);
    b.push(['Annulla', '', () => { sel = { c: sel.c }; disegna(); }]);
  } else if (mio && S.fase === 'turno') { if (P.fianco) b.push(["Aggiramento", 'verde', () => manda({ t: 'fianco' })]); b.push(['Fine turno', 'rosso', () => manda({ t: 'fine' })]); }
  h += `<div class="azioni">${b.map((k, i) => `<button class="bottone ${k[1]}" data-i="${i}">${k[0]}</button>`).join('')}</div>`;
  // carta scelta in grande: i suoi riquadri sono i comandi
  const voci = [];
  if (sel && sel.c !== undefined && !sel.o && carta(sel.c)) {
    const c = carta(sel.c), n = D.tipi[c.k].az.length, ini = S.fase === 'iniziativa';
    h += `<div class="foglio"><div class="grande"><img src="img/carte/${c.img}.webp" alt="">`;
    if (!ini && c.ce) c.ce.slice(0, n).forEach(([x0, y0, w, hh], i) => { const o = mio && c.o.find((k) => k.i === i); h += `<div class="cella ${o ? '' : 'no'}" data-a="${o ? i : ''}" style="left:${x0 / 4.55}%;width:${w / 4.55}%;top:${y0 / 6.31}%;height:${hh / 6.31}%"></div>`; });
    else if (!ini) celle(c.k).slice(0, n).forEach(([x0, x1, y], i) => { const o = mio && c.o.find((k) => k.i === i); h += `<div class="cella ${o ? '' : 'no'}" data-a="${o ? i : ''}" style="left:${x0 / 4.55}%;width:${(x1 - x0) / 4.55}%;top:${(y - 31) / 6.31}%;height:${61 / 6.31}%"></div>`; });
    h += '</div><div class="voci">';
    if (mio && ini) voci.push([`Offri: ${c.ini}`, 'rosso', () => manda({ t: 'ini', c: c.c })]);
    else if (mio) {
      for (const o of c.o) if (o.i >= n) voci.push([o.i === ALRIPARO ? 'Al riparo (in riserva)' : o.i === RIPRENDI ? (st() ? 'Pronti (si riprende)' : 'Riprenditi') : o.i === SCAMBIA ? 'Scambia posto' : o.i === EQUIP ? ({ laser: 'Torretta laser', radio: 'Torre radio', porte: 'Apri una porta' }[o.eq] || 'Equipaggiamento') : o.i >= TRASP ? `${NOMI[o.a]} ${o.x} con passeggeri` : `${NOMI[o.a]}${o.x ? ' ' + o.x : ''}${o.i >= VEIC ? ' (veicolo)' : ''}`, o.i === RIPRENDI ? 'rosso' : o.i < SCAMBIA || o.i >= EQUIP ? 'verde' : '', () => scegliAzione(o)]);
      for (const v of c.v) { const p = ['guida', 'centro', 'retro'][v.p]; voci.push([{ sali: `Sali: ${nomePedina(v.v)}, ${p}`, scendi: 'Scendi dal veicolo', sposta: `Spostati: ${p}` }[v.m], 'scuro', () => manda({ t: 'vei', c: c.c, m: v.m, v: v.v, p: v.p })]); }
    }
    voci.push(['Chiudi', '', () => { sel = null; disegna(); }]);
    h += voci.map((k, i) => `<button class="bottone ${k[1]}" data-v="${i}">${esc(k[0])}</button>`).join('') + '</div></div>';
  }
  // strisce di carte: riserva, carte giocate, vittime a bordo
  const str = [];
  if (sel?.o && (sel.o.m === 'riserva' || sel.o.m === 'gioco' || sel.vittime)) {
    const o = sel.o; let tit = '';
    if (sel.vittime) { tit = 'Chi colpisci a bordo?'; for (const w of sel.vittime) str.push([`pedine/${w.o}`, nomePedina(w.o), false, () => ordina({ b: w.b, o: w.o })]); }
    else if (o.m === 'riserva') { tit = `Riserva: fino a ${o.x} carte`; for (const [k, im, n, ks] of o.l) {
      if (ks) { const pr = sel.x.filter((z) => ks.includes(z)).length; str.push([`carte/${im}`, pr ? `prendi ${pr} di ${n}` : `x${n}`, pr > 0, () => { const lib = ks.filter((z) => !sel.x.includes(z)); if (sel.x.length < o.x && lib.length) sel.x.push(lib[0]); else if (pr) sel.x = sel.x.filter((z) => !ks.includes(z)); disegna(); }]); continue; }
      const pr = sel.x.filter((z) => z === k).length; str.push([`carte/${im}`, pr ? `prendi ${pr} di ${n}` : `x${n}`, pr > 0, () => { if (sel.x.length < o.x && pr < n) sel.x.push(k); else if (pr) sel.x = sel.x.filter((z) => z !== k); disegna(); }]); } }
    else { tit = st() ? 'Quale carta usi di nuovo?' : 'Quale carta riprendi?'; for (const [k, im] of o.l) str.push([`carte/${im}`, '', false, () => ordina([k])]); }
    const n = str.length, col = innerWidth > innerHeight ? Math.min(n, 9) : n <= 2 ? n : n <= 6 ? 3 : n <= 12 ? 4 : 5; const righe = Math.ceil(n / col);
    const w = Math.min((innerWidth - 20) / col - 10, (innerHeight - 150) / righe / 1.5, 190);
    h += `<div class="foglio ${sel.vittime ? 'vittime' : ''}" style="flex-direction:column"><div class="tit">${tit}</div><div class="striscia" style="width:${col * (w + 8) + 4}px">${str.map((k, i) => `<div class="v ${k[2] ? 'presa' : ''}" data-s="${i}"><img src="img/${k[0]}.webp" style="width:${w}px" alt="">${esc(k[1])}</div>`).join('')}</div>
      <div class="voci"><button class="bottone" data-x="annulla">Annulla</button>${o.m === 'riserva' && !sel.vittime && sel.x.length ? `<button class="bottone rosso" data-x="ok">Conferma ${sel.x.length}</button>` : ''}</div></div>`;
  }
  app.innerHTML = h;
  app.querySelectorAll('.azioni .bottone').forEach((e) => e.addEventListener('click', () => b[Number(e.dataset.i)][2]()));
  app.querySelectorAll('[data-v]').forEach((e) => e.addEventListener('click', () => voci[Number(e.dataset.v)][2]()));
  app.querySelectorAll('[data-s]').forEach((e) => e.addEventListener('click', () => { suona('tocca'); str[Number(e.dataset.s)][3](); }));
  app.querySelector('[data-x=annulla]')?.addEventListener('click', () => { sel = { c: sel.c }; disegna(); });
  app.querySelector('[data-x=ok]')?.addEventListener('click', () => ordina(sel.x));
  app.querySelectorAll('.cella:not(.no)').forEach((e) => e.addEventListener('click', () => scegliAzione(carta(sel.c).o.find((o) => o.i === Number(e.dataset.a)))));
  app.querySelectorAll('.mano .c').forEach((e) => e.addEventListener('click', () => { suona('tocca'); sel = { c: Number(e.dataset.c) }; disegna(); }));
  collegaMappa();
}

// un dito sposta, due ingrandiscono; un tocco semplice sceglie
function collegaMappa() {
  const el = app.querySelector('.mappa'); if (!el) return;
  const svg = el.querySelector('svg'); const dita = new Map(); let mosso = 0;
  const a = (x, y) => { const p = svg.createSVGPoint(); p.x = x; p.y = y; return p.matrixTransform(svg.getScreenCTM().inverse()); };
  const metti = () => svg.setAttribute('viewBox', `${vista.x} ${vista.y} ${vista.w} ${vista.h}`);
  el.addEventListener('pointerdown', (e) => { dita.set(e.pointerId, [e.clientX, e.clientY]); if (dita.size === 1) mosso = 0; try { el.setPointerCapture(e.pointerId); } catch (x) { /* ok */ } });
  el.addEventListener('pointermove', (e) => {
    if (!dita.has(e.pointerId)) return;
    const prima = dita.get(e.pointerId); const ora = [e.clientX, e.clientY];
    mosso += Math.hypot(ora[0] - prima[0], ora[1] - prima[1]);
    if (dita.size === 1) { if (mosso > 8) { const p0 = a(...prima), p1 = a(...ora); vista.x += p0.x - p1.x; vista.y += p0.y - p1.y; metti(); } }
    else { const altro = [...dita].find(([k]) => k !== e.pointerId)[1]; const d0 = Math.hypot(prima[0] - altro[0], prima[1] - altro[1]), d1 = Math.hypot(ora[0] - altro[0], ora[1] - altro[1]); if (d0 > 5 && d1 > 5) { const f = d0 / d1; const c = a((ora[0] + altro[0]) / 2, (ora[1] + altro[1]) / 2); if (vista.w * f > 300 && vista.w * f < 4000) { vista.x = c.x - (c.x - vista.x) * f; vista.y = c.y - (c.y - vista.y) * f; vista.w *= f; vista.h *= f; metti(); } } mosso = 99; }
    dita.set(e.pointerId, ora);
  });
  const su = (e) => {
    const uno = dita.size === 1; dita.delete(e.pointerId);
    if (!uno || mosso > 8 || e.type !== 'pointerup') return;
    const sotto = document.elementFromPoint(e.clientX, e.clientY);
    const bo = sotto?.closest?.('.bordo');
    if (bo) { const k = evidenze().bordi[Number(bo.dataset.i)]; if (dati.pub.fase === 'posa') return manda(k[2]); return ordina([k[1], sel.tipo]); }
    const pe = sotto?.closest?.('.ped');
    if (pe) return toccaPedina(pe.dataset.b);
    const p = a(e.clientX, e.clientY);
    const t = scen().tessere.findIndex((z, i) => { if (tav()) return dentro(p.x, p.y, z.p); const [x, y] = angolo(i); return p.x >= x && p.x < x + L && p.y >= y && p.y < y + L; });
    if (t >= 0) toccaTessera(t);
  };
  el.addEventListener('pointerup', su); el.addEventListener('pointercancel', su);
}

addEventListener('resize', () => { if (entrato && dati) disegna(); });
if (codice.length === 4 && nome && q.has('subito')) entra(); else disegnaIngresso();
