# Test local des 4 corrections rapides (badge retard, message d'erreur fixe, date du planning, bandeau démo). Faux Supabase, données fictives.
import json, re, sys, pathlib, urllib.parse
from playwright.sync_api import sync_playwright
APP=pathlib.Path("/home/claude/mobilog-test/app"); OUT=pathlib.Path(__file__).with_name("captures"); OUT.mkdir(exist_ok=True)
FAKE=pathlib.Path(__file__).with_name("fake-supabase.js").read_text()
def route(r):
    u=r.request.url
    if u.startswith("https://test.local/"):
        path=urllib.parse.urlparse(u).path; f=APP/("index.html" if path in ("/app/","") else path.replace("/app/","",1))
        if f.is_file():
            ct={"js":"application/javascript","html":"text/html","png":"image/png","json":"application/json"}.get(f.suffix[1:],"application/octet-stream")
            body=f.read_bytes()
            if f.name=="index.html": body=re.sub(rb' integrity="[^"]*"',b"",body)
            return r.fulfill(status=200,body=body,headers={"content-type":ct+"; charset=utf-8"})
        return r.fulfill(status=404,body="")
    if "supabase-js" in u: return r.fulfill(status=200,body=FAKE,headers={"content-type":"application/javascript"})
    if u.startswith("https://cdn.jsdelivr.net/") or "challenges.cloudflare" in u: return r.fulfill(status=200,body="",headers={"content-type":"application/javascript"})
    return r.abort()
R={}
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=["--no-sandbox"])
    pg=b.new_page(viewport={"width":1440,"height":1000},locale="fr-FR")
    errs=[]; pg.on("pageerror",lambda e:errs.append(str(e))); pg.on("console",lambda m: m.type=="error" and errs.append(m.text))
    pg.route("**/*",route)
    pg.goto("https://test.local/app/index.html#planning"); pg.wait_for_timeout(1500)
    if not pg.evaluate("!!window.TP"): print(errs); sys.exit(1)
    R["date_ouverture"]=pg.evaluate("TP.S.date"); R["aujourdhui"]=pg.evaluate("new Date().toISOString().slice(0,10)")
    R["champ_date_autocomplete"]=pg.get_attribute("#pDate","autocomplete")
    R["alerte_retard"]=pg.evaluate("[...document.querySelectorAll('.alert')].map(a=>a.innerText).filter(t=>/En retard/.test(t))")
    pg.screenshot(path=str(OUT/"r1-planning-aujourdhui.png"))
    pg.click("[data-day-go]"); pg.wait_for_timeout(500)
    R["date_apres_voir_ce_jour"]=pg.evaluate("TP.S.date")
    R["vue_apres_clic"]=pg.evaluate("TP.S.view+' | '+location.hash"); print(json.dumps(R,ensure_ascii=False)); pg.screenshot(path=str(OUT/"r2-debug.png"))
    R["badges_cartes"]=pg.locator(".todo .card .chip", has_text="En retard").count()
    R["kpi_a_planifier"]=pg.evaluate("[...document.querySelectorAll('.kpi')].find(k=>/planifier/i.test(k.innerText)).innerText.replace(/\\s+/g,' ')")
    R["carte_affectee_sans_badge"]=pg.evaluate("![...document.querySelectorAll('.blk')].some(b=>/En retard/.test(b.innerText))")
    pg.screenshot(path=str(OUT/"r2-planning-jour-passe.png"))
    pg.evaluate("location.hash='courses'"); pg.wait_for_timeout(700)
    R["badges_liste_courses"]=pg.locator("text=En retard").count()
    pg.screenshot(path=str(OUT/"r3-liste-courses.png"))
    pg.evaluate("location.hash='planning'"); pg.wait_for_timeout(500)
    pg.evaluate("document.querySelector('[data-act=\"new\"]') ? document.querySelector('[data-act=\"new\"]').click() : TP.newCourse && TP.newCourse()"); pg.wait_for_timeout(600)
    if not pg.locator("#cForm").count(): pg.evaluate("document.dispatchEvent(new Event('x'))")
    pg.fill("#f_donneur",""); pg.fill("#f_enlDate","")
    pg.evaluate("document.querySelector('#cForm').requestSubmit()"); pg.wait_for_timeout(5000)
    R["erreur_formulaire_apres_5s"]=pg.evaluate("(document.querySelector('#cForm .form-err')||{}).innerText||null")
    R["champs_entoures"]=pg.evaluate("[...document.querySelectorAll('#cForm [aria-invalid=true]')].map(e=>e.id)")
    pg.locator(".modal").screenshot(path=str(OUT/"r4-formulaire-vide.png"))
    pg.fill("#f_donneur","Client Fictif Z"); R["rouge_retire_en_tapant"]=pg.get_attribute("#f_donneur","aria-invalid") is None
    pg.keyboard.press("Escape"); pg.wait_for_timeout(300)
    pg.evaluate("TP.S.entreprise.id='de000000-0000-4000-8000-000000000001'; TP.onData.forEach(f=>f())"); pg.wait_for_timeout(300)
    R["bandeau_demo"]=pg.evaluate("(document.getElementById('demoBar')||{}).innerText||null")
    pg.screenshot(path=str(OUT/"r5-bandeau-demo.png"),clip={"x":0,"y":0,"width":1440,"height":200})
    R["erreurs_console"]=errs
print(json.dumps(R,ensure_ascii=False,indent=1))
