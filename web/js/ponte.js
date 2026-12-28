// Ponte tra il tavolo (Godot, versione web) e il resto: stanza su Firebase, giocatori online, salvataggio, suoni, QR code.
// Godot lo usa con JavaScriptBridge.get_interface("FR"). Tutto passa come testo JSON.
import { creaRete, nuovoCodice, RADICE, BASE } from './rete.js';
import { suona } from './suoni.js';

const coda = [];
const q = new URLSearchParams(location.search);
let rete = null;
let codice = '';
let stacca = [];

function base() {
  return location.href.split('?')[0].split('#')[0].replace(/index\.html$/, '');
}
async function pronta() {
  if (!rete) { const r = creaRete(); await r.init(); rete = r; }
  return rete;
}

window.FR = {
  codice() { return codice; },
  parametri() { return JSON.stringify(Object.fromEntries(q)); },
  preleva() {
    if (!coda.length) return '[]';
    const s = JSON.stringify(coda);
    coda.length = 0;
    return s;
  },
  // collega la rete e cerca una partita salvata da riprendere
  async inizia() {
    try {
      await pronta();
      let salvato = '';
      try { const s = await rete.get(`${BASE}/salvataggi/${rete.uid}`); salvato = s?.stato || ''; } catch (e) { /* nessun salvataggio */ }
      coda.push({ e: 'pronto', uid: rete.uid, salvato });
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  async avvia(riprendi) {
    try {
      await pronta();
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      let c = '';
      const vecchi = {};
      if (riprendi) {
        const h = await rete.get(`${RADICE}/${riprendi}/host`);
        if (h === rete.uid) {
          c = riprendi;
          const a = await rete.get(`${RADICE}/${c}/acts`);
          for (const k of Object.keys(a || {})) vecchi[k] = 1;
        }
      }
      const ripresa = !!c;
      if (!c) {
        for (let i = 0; i < 30 && !c; i++) {
          const k = nuovoCodice();
          const h = await rete.get(`${RADICE}/${k}/host`);
          if (!h) c = k;
        }
        await rete.set(`${RADICE}/${c}/host`, rete.uid);
        await rete.set(`${RADICE}/${c}/created`, Date.now());
      }
      codice = c;
      const url = base() + 'index.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      const casa = base() + 'index.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      const tel = base() + 'telefono.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      coda.push({ e: 'stanza', codice: c, url, casa, tel, uid: rete.uid, ripresa });
      const posto = (k, v) => coda.push({ e: 'posto', s: Number(k), uid: v?.uid || '', nome: v?.name || '', casa: !!v?.casa });
      stacca.push(rete.onFigli(`${RADICE}/${c}/seats`, {
        aggiunto: posto, cambiato: posto,
        tolto: (k) => coda.push({ e: 'via', s: Number(k) }),
      }));
      stacca.push(rete.onFigli(`${RADICE}/${c}/acts`, {
        aggiunto: (k, v) => { if (!vecchi[k] && v) coda.push({ e: 'atto', s: Number(v.s), k: String(v.k || ''), v: String(v.v ?? '') }); },
      }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  stato(j) { if (q.has('debug')) console.log('stato', j.length, j.slice(0, 80)); if (rete && codice) rete.set(`${RADICE}/${codice}/game`, { d: j }).catch((e) => console.warn(e)); },
  togli(s) { if (rete && codice) rete.remove(`${RADICE}/${codice}/seats/${s}`).catch((e) => console.warn(e)); },
  // partita salvata su Firebase (la legge solo chi l'ha scritta)
  salvaRemoto(j) {
    if (!rete) return;
    const p = `${BASE}/salvataggi/${rete.uid}`;
    (j ? rete.set(p, { stato: j, t: Date.now() }) : rete.remove(p)).catch((e) => console.warn(e));
  },
  suono(n) { suona(n); },
  schermoIntero() {
    const d = document.documentElement;
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) (document.exitFullscreen || document.webkitExitFullscreen).call(document);
      else (d.requestFullscreen || d.webkitRequestFullscreen).call(d);
    } catch (e) { /* ok */ }
  },
  qr(testo) {
    /* global qrcode */
    try {
      const qq = qrcode(0, 'M');
      qq.addData(testo);
      qq.make();
      const n = qq.getModuleCount();
      let s = '';
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += qq.isDark(y, x) ? '1' : '0';
      return s;
    } catch (e) { return ''; }
  },
  // ---- partita online da casa: questo schermo entra come giocatore nella stanza di un altro
  async entra(c, nome, voluto) {
    try {
      await pronta();
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      c = String(c || '').toUpperCase();
      const host = await rete.get(`${RADICE}/${c}/host`);
      if (!host) { coda.push({ e: 'errore_stanza', msg: 'Stanza non trovata: controlla il codice.' }); return; }
      codice = c;
      const attuali = (await rete.get(`${RADICE}/${c}/seats`)) || {};
      let slot = -1;
      for (let i = 0; i < 2; i++) if (attuali[i]?.uid === rete.uid) slot = i;
      if (slot < 0) {
        const ordine = [];
        if (voluto >= 0) ordine.push(voluto);
        for (let i = 0; i < 2; i++) if (!ordine.includes(i)) ordine.push(i);
        for (const i of ordine) {
          if (slot >= 0) break;
          if (attuali[i]) continue;
          try { await rete.set(`${RADICE}/${c}/seats/${i}`, { uid: rete.uid, name: nome, casa: true }); slot = i; } catch (e) { /* preso */ }
        }
        rete.set(`${RADICE}/${c}/members/${rete.uid}`, true).catch(() => {});
      } else {
        await rete.set(`${RADICE}/${c}/seats/${slot}`, { uid: rete.uid, name: nome, casa: true });
      }
      if (slot < 0) { coda.push({ e: 'errore_stanza', msg: 'La partita è al completo: ci sono già due giocatori.' }); return; }
      coda.push({ e: 'seduto', codice: c, slot, uid: rete.uid });
      stacca.push(rete.on(`${RADICE}/${c}/game`, (v) => { if (v && v.d) coda.push({ e: 'gioco', d: v.d }); }));
      stacca.push(rete.on(`${RADICE}/${c}/seats/${slot}`, (v) => { if (!v) coda.push({ e: 'cacciato' }); }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore_stanza', msg: String(e?.message || e) });
    }
  },
  atto(slot, k, v) { if (rete && codice) rete.push(`${RADICE}/${codice}/acts`, { s: slot, k, v }).catch((e) => console.warn(e)); },
  // scarica un file di testo (il log della partita)
  scarica(nome, testo) {
    const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([testo], { type: 'application/json' })); a.download = nome;
    document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 30000);
  },
  copia(t) { try { navigator.clipboard.writeText(t); } catch (e) { /* ok */ } },
  salva(k, v) { try { if (v) localStorage.setItem(k, v); else localStorage.removeItem(k); } catch (e) { /* ok */ } },
  carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } },
};
