#!/usr/bin/env python3
"""Prova della versione web con TV e telefoni nello stesso browser (rete locale di prova, senza Firebase).

Uso: tools/costruisci_web.sh godot && python3 tests/web.py [cartella foto]
Apre il tavolo, crea la stanza, fa entrare due telefoni, comincia la partita e gioca qualche mossa dai telefoni.
"""
import sys, os, threading, http.server, functools, time
from playwright.sync_api import sync_playwright

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'web')
OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/web'
os.makedirs(OUT, exist_ok=True)

class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8765), functools.partial(H, directory=R))
threading.Thread(target=srv.serve_forever, daemon=True).start()
B = 'http://127.0.0.1:8765/'
errori = []

def gioca_telefono(p, nome, mosse=1):
    """Fa una scelta sensata sul telefono, se tocca a lui. Restituisce True se ha giocato."""
    box = p.locator('.box.mio')
    if box.count() == 0:
        return False
    bottoni = box.locator('button:not([disabled])')
    testi = [bottoni.nth(i).inner_text() for i in range(bottoni.count())]
    # preferisce conferme e azioni vere a rinunce e annulli
    for i, t in enumerate(testi):
        if t in ('Conferma', 'Prendi la carta', 'Costruisci', 'Paga con le risorse'):
            bottoni.nth(i).click(); return True
    for i, t in enumerate(testi):
        if not any(x in t for x in ('Rinuncia', 'Perdi', 'Annulla', 'Cambia luogo', 'Usa le 2', '+', '-')):
            bottoni.nth(i).click(); return True
    if testi:
        bottoni.nth(len(testi) - 1).click(); return True
    return False

with sync_playwright() as pw:
    br = pw.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    ctx = br.new_context(viewport={'width': 1920, 'height': 1080})
    tv = ctx.new_page()
    tv.on('console', lambda m: errori.append(m.text) if m.type == 'error' else None)
    tv.on('pageerror', lambda e: errori.append(str(e)))
    tv.goto(B + 'index.html?rete=locale')
    tv.wait_for_selector('#avvio', state='detached', timeout=180000)
    time.sleep(6)
    tv.screenshot(path=OUT + '/tv_1_menu.png')
    tv.mouse.click(960, 609)          # Tavolo sulla TV con i telefoni
    for k in range(40):
        time.sleep(0.5)
        codice = tv.evaluate('FR.codice()')
        if codice: break
    print('stanza', codice)
    assert codice and len(codice) == 4
    tel = []
    for nome in ['Anna', 'Bruno']:
        p = ctx.new_page()
        p.set_viewport_size({'width': 390, 'height': 844})
        p.on('pageerror', lambda e: errori.append('telefono: ' + str(e)))
        p.add_init_script("try { localStorage.removeItem('stoneage_nome'); } catch (e) {}")
        p.goto(B + f'telefono.html?s={codice}&rete=locale')
        p.fill('input[placeholder="Il tuo nome"]', nome)
        p.click('button:has-text("Entra")')
        p.wait_for_selector('text=Sei dentro', timeout=20000)
        tel.append(p)
    time.sleep(3)
    tv.screenshot(path=OUT + '/tv_2_stanza.png')
    tel[0].screenshot(path=OUT + '/tel_1_dentro.png')
    if len(sys.argv) > 2:
        x, y = sys.argv[2].split(',')
        tv.mouse.click(int(x), int(y))     # Comincia
        time.sleep(12)
        tv.screenshot(path=OUT + '/tv_3_partita.png')
        giocate = 0
        t0 = time.time()
        fatte_foto = set()
        while giocate < int(sys.argv[3] if len(sys.argv) > 3 else 12) and time.time() - t0 < 400:
            mosso = False
            for i, p in enumerate(tel):
                tit = p.locator('.box.mio .titolo')
                if tit.count():
                    testo = tit.first.inner_text()
                    chiave = testo.split(':')[-1][:12]
                    if chiave not in fatte_foto:
                        fatte_foto.add(chiave)
                        p.screenshot(path=OUT + f'/tel_{len(fatte_foto) + 1}.png', full_page=True)
                if gioca_telefono(p, i):
                    giocate += 1
                    mosso = True
                    time.sleep(0.4)
            if not mosso:
                time.sleep(1.0)
        print('mosse dai telefoni', giocate)
        time.sleep(4)
        tv.screenshot(path=OUT + '/tv_4_dopo.png')
        tel[0].screenshot(path=OUT + '/tel_fine.png', full_page=True)
    br.close()
print('errori:', errori[:8])
