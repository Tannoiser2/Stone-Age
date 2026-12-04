// Il telefono del giocatore: entra nella stanza con il QR code, vede la sua tribù e decide da qui.
// Il tabellone resta sullo schermo grande (TV, iPad o computer): qui niente mappa.
import { creaRete, RADICE, unisci } from './rete.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const NOMI = { l: 'Legno', a: 'Argilla', p: 'Pietra', o: 'Oro', cibo: 'Cibo', d: 'Denti' };
const VALORI = { l: 3, a: 4, p: 5, o: 6 };
const FASI = { piazza: '1. Piazzare i lavoratori', azioni: '2. Usare i lavoratori', cibo: '3. Sfamare la tribù', fine: 'Fine' };
const VOCI = [['Percorso dei punti', 'percorso'], ['Risorse rimaste', 'risorse'], ['Carte verdi', 'verdi'], ['Contadini', 'contadini'],
  ['Fabbricanti di attrezzi', 'attrezzi'], ['Costruttori', 'costruttori'], ['Sciamani', 'sciamani'], ['Commercianti', 'commercianti'], ['Totale', 'totale']];

let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('stoneage_nome') || ''; } catch (e) { /* ok */ }
let stato = null;      // ultimo stato arrivato dal tavolo
let dentro = false;
let inviata = -1;      // numero dello stato a cui ho già risposto
let errore = '';
let grande = '';
let luogo = '';        // luogo scelto per piazzare
let paga = { l: 0, a: 0, p: 0, o: 0, d: 0 };
let attrezzi = [];
let jolly = false;
let jolly1 = false;
let chiavePaga = '';

function el(tag, attr, figli) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attr || {})) {
    if (k === 'testo') e.textContent = v;
    else if (k === 'tocca') e.addEventListener('click', v);
    else if (k === 'classe') e.className = v;
    else if (k === 'spento') { if (v) e.disabled = true; }
    else e.setAttribute(k, v);
  }
  for (const f of figli || []) if (f) e.appendChild(f);
  return e;
}

async function entra() {
  errore = '';
  try {
    if (!rete) { rete = creaRete(); uid = await rete.init(); }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = 'La stanza ' + codice + ' non esiste. Controlla il codice sulla TV.'; disegna(); return; }
    try { localStorage.setItem('stoneage_nome', nome); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome.slice(0, 16) || 'Giocatore' });
    dentro = true;
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      let nuovo = null;
      try { nuovo = JSON.parse(j); } catch (e) { return; }
      if (!stato || stato.n !== nuovo.n) { luogo = ''; attrezzi = []; jolly = false; jolly1 = false; }
      stato = nuovo;
      disegna();
    });
  } catch (e) {
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
  }
  disegna();
}

function decidi(a) {
  if (!stato || inviata === stato.n) return;
  const n = stato.n;
  inviata = n;
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k: 'a', v: JSON.stringify({ n, a }) });
  disegna();
  // se il tavolo non risponde (rete caduta, scelta arrivata tardi) dopo un po' si può scegliere di nuovo
  setTimeout(() => { if (stato && stato.n === n && inviata === n) { inviata = -1; disegna(); } }, 12000);
}

function testoPaga() { return 'l'.repeat(paga.l) + 'a'.repeat(paga.a) + 'p'.repeat(paga.p) + 'o'.repeat(paga.o) + 'd'.repeat(paga.d || 0); }
function valorePaga(p) { let t = 0; for (const ch of p) t += (ch === 'd' ? 4 : VALORI[ch]); return t; }

function disegna() {
  app.innerHTML = '';
  if (grande) {
    app.appendChild(el('div', { id: 'grande', tocca: () => { grande = ''; disegna(); } }, [el('img', { src: 'img/' + grande })]));
  }
  app.appendChild(el('h1', { testo: 'Stone Age' }));
  if (!dentro) { paginaIngresso(); return; }
  if (!stato) {
    app.appendChild(el('div', { classe: 'sotto', testo: 'Stanza ' + codice + ' - ' + nome }));
    app.appendChild(el('div', { classe: 'box', testo: 'Sei dentro. La partita comincia dalla TV: aspetta che tutti siano entrati.' }));
    return;
  }
  paginaGioco();
}

function paginaIngresso() {
  app.appendChild(el('div', { classe: 'sotto', testo: 'La tua tribù sul telefono' }));
  const box = el('div', { classe: 'box' });
  box.appendChild(el('div', { classe: 'titolo', testo: 'Entra nella stanza' }));
  const ic = el('input', { placeholder: 'Codice di 4 lettere', maxlength: '4', value: codice, autocapitalize: 'characters' });
  ic.addEventListener('input', () => { codice = ic.value.toUpperCase(); });
  const inn = el('input', { placeholder: 'Il tuo nome', maxlength: '16', value: nome });
  inn.addEventListener('input', () => { nome = inn.value; });
  box.appendChild(ic);
  box.appendChild(inn);
  box.appendChild(el('button', { testo: 'Entra', tocca: () => { if (codice.length === 4 && nome.trim()) entra(); else { errore = 'Scrivi il codice della stanza e il tuo nome.'; disegna(); } } }));
  if (errore) box.appendChild(el('div', { classe: 'errore', testo: errore }));
  app.appendChild(box);
}

function ris(classe, n, v) {
  return el('div', { classe: 'ris ' + classe }, [el('b', { testo: String(v) }), document.createTextNode(n)]);
}

function dadi(valori) {
  return el('div', { classe: 'dadi' }, valori.map((v) => el('div', { classe: 'dado', testo: String(v) })));
}

function passi(ho, max) {
  // righe con - e + per scegliere le risorse da pagare
  const out = [];
  for (const r of ['l', 'a', 'p', 'o', 'd']) {
    if (!(ho[r] > 0)) continue;
    out.push(el('div', { classe: 'passo' }, [
      el('button', { classe: 'chiaro', testo: '-', tocca: () => { paga[r] = Math.max(0, paga[r] - 1); disegna(); } }),
      el('div', { classe: 'q', testo: `${NOMI[r]}: ${paga[r]} di ${ho[r]}` }),
      el('button', { classe: 'chiaro', testo: '+', tocca: () => { paga[r] = Math.min(ho[r], paga[r] + 1); disegna(); } }),
    ]));
  }
  return out;
}

function sceltaJolly(box) {
  box.appendChild(el('div', { classe: 'titolo', testo: 'Carta delle 2 risorse: quali prendi?' }));
  const R = ['l', 'a', 'p', 'o'];
  for (let i = 0; i < 4; i++) for (let j = i; j < 4; j++) {
    box.appendChild(el('button', { classe: 'chiaro', testo: `${NOMI[R[i]]} + ${NOMI[R[j]]}`, tocca: () => { jolly = false; decidi({ t: 'jolly', r: R[i] + R[j] }); } }));
  }
  box.appendChild(el('button', { classe: 'spento', testo: 'Annulla', tocca: () => { jolly = false; disegna(); } }));
}

function sceltaJolly1(box) {
  box.appendChild(el('div', { classe: 'titolo', testo: 'Risorsa a scelta: quale prendi?' }));
  for (const r of ['l', 'a', 'p', 'o']) box.appendChild(el('button', { classe: 'chiaro', testo: NOMI[r], tocca: () => { jolly1 = false; decidi({ t: 'jolly1', r }); } }));
  box.appendChild(el('button', { classe: 'spento', testo: 'Annulla', tocca: () => { jolly1 = false; disegna(); } }));
}

function decisione(box, att, io) {
  box.className = 'box mio';
  if (jolly) { sceltaJolly(box); return; }
  if (jolly1) { sceltaJolly1(box); return; }
  box.appendChild(el('div', { classe: 'titolo', testo: att.titolo }));
  if (att.tipo === 'piazza') {
    if (!luogo) {
      for (const p of att.posti) {
        const b = el('button', { testo: p.nome + (p.max > 1 ? (p.min === p.max ? ` (${p.max} lavoratori)` : ` (fino a ${p.max})`) : ''), tocca: () => { if (p.min === p.max) decidi({ t: 'piazza', l: p.l, n: p.min }); else { luogo = p.l; disegna(); } } });
        box.appendChild(p.img ? el('div', { classe: 'op' }, [el('img', { src: 'img/' + p.img, tocca: () => { grande = p.img; disegna(); } }), b]) : b);
      }
    } else {
      const p = att.posti.find((x) => x.l === luogo);
      box.appendChild(el('div', { testo: p.nome + ': quanti lavoratori?' }));
      const riga = el('div', { classe: 'numeri' });
      for (let k = p.min; k <= p.max; k++) riga.appendChild(el('button', { testo: String(k), tocca: () => decidi({ t: 'piazza', l: p.l, n: k }) }));
      box.appendChild(riga);
      box.appendChild(el('button', { classe: 'spento', testo: 'Cambia luogo', tocca: () => { luogo = ''; disegna(); } }));
    }
  } else if (att.tipo === 'attiva' || att.tipo === 'dado' || att.tipo === 'monili' || att.tipo === 'scelta') {
    if (att.tipo === 'dado' && stato.S.attesa?.dadi) box.appendChild(dadi(stato.S.attesa.dadi));
    for (const o of att.op) {
      const b = el('button', { testo: o.t, tocca: () => decidi(o.a) });
      box.appendChild(o.img ? el('div', { classe: 'op' }, [el('img', { src: 'img/' + o.img, tocca: () => { grande = o.img; disegna(); } }), b]) : b);
    }
  } else if (att.tipo === 'attrezzi') {
    box.appendChild(dadi(att.dadi));
    let extra = 0;
    const riga = el('div', { classe: 'numeri' });
    for (const a of att.attr) {
      const acceso = attrezzi.includes(a.u);
      if (acceso) extra += a.v;
      riga.appendChild(el('button', { classe: acceso ? 'acceso' : 'spento', testo: '+' + a.v + (a.unico ? ' una volta' : ''), tocca: () => { if (acceso) attrezzi = attrezzi.filter((x) => x !== a.u); else attrezzi.push(a.u); disegna(); } }));
    }
    box.appendChild(el('div', { classe: 'piccolo', testo: 'Tocca gli attrezzi che vuoi aggiungere al tiro.' }));
    box.appendChild(riga);
    const tot = att.somma + extra;
    box.appendChild(el('div', { classe: 'titolo', testo: `Totale ${tot}: ${Math.floor(tot / att.val)} ${att.ris}` }));
    box.appendChild(el('button', { testo: 'Conferma', tocca: () => decidi({ t: 'attrezzi', u: att.attr.map((a) => a.u).filter((u) => attrezzi.includes(u)) }) }));
  } else if (att.tipo === 'carta' || att.tipo === 'edif' || att.tipo === 'cibo') {
    const chiave = stato.n + '_' + att.opzioni.length + '_' + io.jolly;
    if (chiave !== chiavePaga) {
      chiavePaga = chiave;
      paga = { l: 0, a: 0, p: 0, o: 0, d: 0 };
      if (att.opzioni.length) {
        // proposta: il pagamento meno caro (per le capanne quello che vale di più)
        let s = att.opzioni[0];
        for (const o of att.opzioni) if (att.tipo === 'edif' ? valorePaga(o) > valorePaga(s) : valorePaga(o) < valorePaga(s)) s = o;
        for (const ch of s) paga[ch]++;
      }
    }
    if (att.img) box.appendChild(el('img', { classe: 'carta', src: 'img/' + att.img, tocca: () => { grande = att.img; disegna(); } }));
    for (const t of String(att.testo || '').split('\n')) box.appendChild(el('div', { testo: t }));
    for (const p of passi(att.ho)) box.appendChild(p);
    const ok = att.opzioni.includes(testoPaga());
    if (att.tipo === 'edif' && ok) box.appendChild(el('div', { classe: 'titolo', testo: 'Vale ' + valorePaga(testoPaga()) + ' punti' }));
    if (!ok) box.appendChild(el('div', { classe: 'errore', testo: att.opzioni.length ? 'Scegli le risorse giuste con + e -.' : 'Non hai le risorse che servono.' }));
    box.appendChild(el('button', { testo: att.tipo === 'carta' ? 'Prendi la carta' : (att.tipo === 'edif' ? 'Costruisci' : 'Paga con le risorse'), spento: !ok, tocca: () => decidi({ t: 'paga', p: testoPaga() }) }));
    box.appendChild(el('button', { classe: 'chiaro', testo: att.no, tocca: () => decidi(att.tipo === 'cibo' ? { t: 'fame' } : { t: 'lascia' }) }));
    if (att.scambi && att.scambi.length) {
      box.appendChild(el('div', { classe: 'piccolo', testo: 'Uno scambio per round:' }));
      for (const o of att.scambi) box.appendChild(el('button', { classe: 'chiaro', testo: o.t, tocca: () => decidi(o.a) }));
    }
  }
  if (att.jolly) box.appendChild(el('button', { classe: 'chiaro', testo: 'Usa le 2 risorse a scelta', tocca: () => { jolly = true; disegna(); } }));
  if (att.jolly1) box.appendChild(el('button', { classe: 'chiaro', testo: 'Usa la risorsa a scelta', tocca: () => { jolly1 = true; disegna(); } }));
}

// Il punteggio che avrei se la partita finisse adesso, voce per voce, con il conto delle carte.
function punteggio(pt, io, S) {
  const m = pt.molt || {};
  const righe = [
    ['Percorso dei punti', 'percorso', 'capanne e premi già presi'],
    ['Risorse rimaste', 'risorse', '1 punto ciascuna'],
    ['Carte verdi', 'verdi', `${pt.n_verdi || 0} culture diverse`],
    ['Contadini', 'contadini', `${m.contadino || 0} x campo ${io.campo}`],
    ['Fabbricanti di attrezzi', 'attrezzi', `${m.attrezzi || 0} x attrezzi ${pt.n_attrezzi || 0}`],
    ['Costruttori', 'costruttori', `${m.costruttore || 0} x capanne ${io.edifici.length}`],
    ['Sciamani', 'sciamani', `${m.sciamano || 0} x lavoratori ${io.lav}`],
  ];
  if (S.esp) righe.push(['Commercianti', 'commercianti', `${m.commerciante || 0} x lastra ${io.scambio}`]);
  const t = el('table');
  for (const [n, k, conto] of righe) {
    t.appendChild(el('tr', {}, [el('td', { testo: n }), el('td', { classe: 'piccolo', testo: conto }), el('td', { classe: 'n', testo: String(pt[k] ?? 0) })]));
  }
  t.appendChild(el('tr', { classe: 'totale' }, [el('td', { testo: 'Totale' }), el('td'), el('td', { classe: 'n', testo: String(pt.totale ?? 0) })]));
  const dalle = ['verdi', 'contadini', 'attrezzi', 'costruttori', 'sciamani', 'commercianti'].reduce((a, k) => a + (pt[k] || 0), 0);
  return el('div', { classe: 'box' }, [
    el('div', { classe: 'titolo', testo: `Il tuo punteggio adesso: ${pt.totale ?? 0}` }),
    el('div', { classe: 'piccolo', testo: `Se la partita finisse ora. Dalle tue carte: ${dalle} punti.` }),
    t,
  ]);
}

function paginaGioco() {
  const d = stato;
  const S = d.S;
  const posto = d.posti ? d.posti[uid] : undefined;
  if (posto === undefined) {
    app.appendChild(el('div', { classe: 'box', testo: 'La partita è già cominciata senza questo telefono. Guarda la TV.' }));
    return;
  }
  const io = S.G[posto];
  app.appendChild(el('div', { classe: 'sotto', testo: `${io.nome} - Round ${S.round} - ${FASI[S.fase] || ''}` }));
  // la mia tribù
  const liberi = S.fase === 'piazza' ? io.liberi : io.lav;
  app.appendChild(el('div', { classe: 'box' }, [
    el('div', { classe: 'riga' }, [ris('', 'Punti', io.pv), ris('', 'Lavoratori', liberi + '/' + io.lav), ris('cibo', 'Cibo', io.cibo), ris('cibo', 'Campo', '+' + io.campo)]),
    el('div', { classe: 'riga', style: 'margin-top:6px' }, [ris('l', 'Legno', io.l), ris('a', 'Argilla', io.a), ris('p', 'Pietra', io.p), ris('o', 'Oro', io.o)]),
    S.esp ? el('div', { classe: 'piccolo', style: 'margin-top:6px', testo: `Denti: ${io.d} - lastra degli scambi: casella ${io.scambio}${io.jolly1 ? ' - risorse a scelta: ' + io.jolly1 : ''}` }) : el('span'),
    el('div', { classe: 'piccolo', style: 'margin-top:6px', testo: `Attrezzi: ${io.attrezzi.length ? io.attrezzi.join(', ') : 'nessuno'}${io.unici.length ? ' - da usare una volta: ' + io.unici.join(', ') : ''}${io.jolly ? ' - carte 2 risorse a scelta: ' + io.jolly : ''}` }),
  ]));
  // il mio punteggio adesso, con le carte che ho
  if (d.punti && d.punti[posto]) app.appendChild(punteggio(d.punti[posto], io, S));
  // la decisione
  const att = d.att;
  const box = el('div', { classe: 'box' });
  if (!att) {
    box.appendChild(el('div', { testo: 'Un momento...' }));
  } else if (att.tipo === 'fine') {
    box.appendChild(el('div', { classe: 'titolo', testo: 'Fine della partita: vince ' + att.classifica[0].nome }));
    const t = el('table');
    t.appendChild(el('tr', {}, [el('td')].concat(att.classifica.map((c) => el('td', { classe: 'n', testo: c.nome })))));
    for (const [n, k] of VOCI) t.appendChild(el('tr', {}, [el('td', { testo: n })].concat(att.classifica.map((c) => el('td', { classe: 'n', testo: String(c[k] ?? 0) })))));
    box.appendChild(t);
  } else if (att.uid !== uid) {
    box.appendChild(el('div', { testo: 'Tocca a ' + (att.chi || 'un altro giocatore') + '. Guarda il tabellone.' }));
  } else if (inviata === d.n) {
    box.appendChild(el('div', { testo: 'Scelta inviata...' }));
  } else {
    decisione(box, att, io);
  }
  app.appendChild(box);
  // carte e capanne
  if (io.carte.length) {
    app.appendChild(el('h2', { testo: 'Le tue carte Civiltà (' + io.carte.length + ')' }));
    app.appendChild(el('div', { classe: 'carte' }, io.carte.map((c) => el('img', { src: `img/carte/c${c}.jpg`, loading: 'lazy', tocca: () => { grande = `carte/c${c}.jpg`; disegna(); } }))));
  }
  if (io.edifici.length) app.appendChild(el('div', { classe: 'piccolo', testo: 'Capanne costruite: ' + io.edifici.length }));
  // gli altri e il diario
  app.appendChild(el('h2', { testo: 'Le tribù' }));
  S.G.forEach((g, i) => app.appendChild(el('div', { classe: 'piccolo', testo: `${g.nome}${S.primo === i ? ' (capo)' : ''}: ${g.pv} punti, ${g.lav} lavoratori, cibo ${g.cibo}, risorse ${g.l + g.a + g.p + g.o}, carte ${g.carte.length}, capanne ${g.edifici.length}` })));
  app.appendChild(el('h2', { testo: 'Diario' }));
  (S.log || []).slice(-8).forEach((t) => app.appendChild(el('div', { classe: 'piccolo', testo: t })));
}

disegna();
if (codice.length === 4 && nome) entra();
