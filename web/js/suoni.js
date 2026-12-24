// Piccoli suoni sintetici (niente file audio): fucili, raffiche, cannoni, passi, motori, carte.
let ctx = null;
export function sbloccaAudio() {
  try {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
  } catch (e) { /* ok */ }
}
function nota(freq, da, durata, tipo = 'sine', vol = 0.12) {
  if (!ctx) return;
  const o = ctx.createOscillator(); const g = ctx.createGain();
  o.type = tipo; o.frequency.value = freq;
  const t = ctx.currentTime + da;
  g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + 0.015); g.gain.exponentialRampToValueAtTime(0.001, t + durata);
  o.connect(g); g.connect(ctx.destination); o.start(t); o.stop(t + durata + 0.05);
}
function rumore(da, durata, vol = 0.2, filtro = 900, tipo = 'lowpass') {
  if (!ctx) return;
  const n = Math.floor(ctx.sampleRate * durata); const buf = ctx.createBuffer(1, n, ctx.sampleRate); const d = buf.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 3);
  const src = ctx.createBufferSource(); src.buffer = buf;
  const f = ctx.createBiquadFilter(); f.type = tipo; f.frequency.value = filtro;
  const g = ctx.createGain(); g.gain.value = vol;
  src.connect(f); f.connect(g); g.connect(ctx.destination); src.start(ctx.currentTime + da);
}
const SUONI = {
  tocca: () => nota(620, 0, 0.05, 'triangle', 0.05),
  carta: () => rumore(0, 0.09, 0.12, 2600, 'bandpass'),
  passo: () => { rumore(0, 0.07, 0.12, 700); rumore(0.13, 0.07, 0.1, 600); },
  motore: () => { nota(62, 0, 0.5, 'sawtooth', 0.05); nota(78, 0.12, 0.45, 'sawtooth', 0.04); rumore(0, 0.5, 0.06, 300); },
  sparo: () => { rumore(0, 0.16, 0.3, 2400); rumore(0.02, 0.35, 0.1, 500); },
  raffica: () => { for (let i = 0; i < 6; i++) rumore(i * 0.075, 0.09, 0.2, 2000); },
  cannone: () => { rumore(0, 0.5, 0.42, 700); nota(70, 0, 0.35, 'sine', 0.2); },
  botto: () => { rumore(0, 0.8, 0.42, 420); nota(48, 0, 0.6, 'sine', 0.22); },
  colpo: () => { rumore(0, 0.12, 0.22, 900); nota(150, 0, 0.16, 'square', 0.04); },
  bandiera: () => { nota(392, 0, 0.14, 'triangle', 0.09); nota(523, 0.1, 0.14, 'triangle', 0.09); nota(659, 0.2, 0.28, 'triangle', 0.09); },
  turno: () => { nota(523, 0, 0.1, 'square', 0.03); nota(784, 0.1, 0.2, 'square', 0.03); },
  no: () => nota(170, 0, 0.18, 'square', 0.05),
  vittoria: () => { [392, 392, 523, 659, 784].forEach((f, i) => nota(f, i * 0.15, 0.4, 'triangle', 0.1)); },
  sconfitta: () => { [330, 294, 262, 196].forEach((f, i) => nota(f, i * 0.22, 0.6, 'sine', 0.09)); },
};
export function suona(n) { try { sbloccaAudio(); SUONI[n]?.(); } catch (e) { /* ok */ } }
