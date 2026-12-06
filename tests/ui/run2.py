# Test d'écran local : l'application de la branche planning-auto, servie depuis le disque, avec un faux Supabase en mémoire.
import json, re, sys, pathlib, urllib.parse
from playwright.sync_api import sync_playwright
APP=pathlib.Path(sys.argv[1] if len(sys.argv)>1 else "/home/claude/mobilog-test/app"); OUT=pathlib.Path(sys.argv[2] if len(sys.argv)>2 else "/home/claude/mobilog-test/tests/ui/captures"); OUT.mkdir(exist_ok=True)
FAKE=pathlib.Path(__file__).with_name("fake-supabase.js").read_text()
GEO={"Évry":[2.441,48.629],"Massy":[2.274,48.731],"Wissous":[2.326,48.733],"Nanterre":[2.206,48.892],"Gennevilliers":[2.295,48.933],"Rueil-Malmaison":[2.178,48.877],"Saint-Quentin":[3.287,49.847],"Gonesse":[2.449,48.987],"Roissy-en-France":[2.517,49.004],"Rungis":[2.349,48.748],"Créteil":[2.456,48.790],"Meaux":[2.878,48.960],"Lieusaint":[2.550,48.630],"Orléans":[1.909,47.903],"Lille":[3.057,50.629],"Saint-Denis":[2.358,48.936],"Aulnay-sous-Bois":[2.497,48.938]}
CP={"Évry":"91000","Massy":"91300","Wissous":"91320","Nanterre":"92000","Gennevilliers":"92230","Rueil-Malmaison":"92500","Saint-Quentin":"02100","Gonesse":"95500","Roissy-en-France":"95700","Rungis":"94150","Créteil":"94000","Meaux":"77100","Lieusaint":"77127","Orléans":"45000","Lille":"59000","Saint-Denis":"93200","Aulnay-sous-Bois":"93600"}
calls=[]
def route(r):
    u=r.request.url; calls.append(u)
    if u.startswith("https://test.local/"):
        f=APP/urllib.parse.urlparse(u).path.replace("/app/","",1)
        if urllib.parse.urlparse(u).path in ("/app/",""): f=APP/"index.html"
        if f.is_file():
            ct={"js":"application/javascript","html":"text/html","png":"image/png","json":"application/json"}.get(f.suffix[1:],"application/octet-stream")
            body=f.read_bytes()
            if f.name=="index.html": body=re.sub(rb' integrity="[^"]*"',b"",body)
            return r.fulfill(status=200,body=body,headers={"content-type":ct+"; charset=utf-8"})
        return r.fulfill(status=404,body="")
    if "supabase-js" in u: return r.fulfill(status=200,body=FAKE,headers={"content-type":"application/javascript"})
    if "geocodage/search" in u:
        q=urllib.parse.parse_qs(urllib.parse.urlparse(u).query).get("q",[""])[0]
        feats=[{"geometry":{"coordinates":GEO[v]},"properties":{"score":0.9,"postcode":CP[v],"city":v}} for v in GEO if v.lower() in q.lower()][:1]
        return r.fulfill(status=200,body=json.dumps({"features":feats}),headers={"content-type":"application/json"})
    if u.startswith("https://cdn.jsdelivr.net/") or "challenges.cloudflare" in u: return r.fulfill(status=200,body="",headers={"content-type":"application/javascript"})
    return r.abort()
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=["--no-sandbox"])
    pg=b.new_page(viewport={"width":1440,"height":1000},locale="fr-FR")
    errs=[]; pg.on("pageerror",lambda e:errs.append(str(e))); pg.on("console",lambda m: m.type=="error" and errs.append(m.text))
    pg.route("**/*",route)
    pg.add_init_script("document.addEventListener('DOMContentLoaded',()=>{ document.querySelectorAll('script[integrity]').forEach(s=>s.removeAttribute('integrity')); });")
    pg.goto("https://test.local/app/index.html#planning"); pg.wait_for_timeout(1500)
    if not pg.evaluate("!!window.TP"): print(errs); sys.exit(1)
    pg.evaluate("TP.S.date='2026-12-08'; TP.render()"); pg.wait_for_timeout(400)
    pg.screenshot(path=str(OUT/"1-planning-avant.png"))
    pg.click('[data-plan="ouvrir"]'); pg.wait_for_timeout(300); pg.screenshot(path=str(OUT/"2-reglages.png"))
    pg.click('[data-plan="calculer"]'); pg.wait_for_selector('[data-plan="valider"]',timeout=20000); pg.wait_for_timeout(300)
    h=pg.evaluate("document.querySelector('.modal').scrollHeight")+80; pg.set_viewport_size({"width":1440,"height":h}); pg.wait_for_timeout(300)
    pg.locator(".modal").screenshot(path=str(OUT/"3-proposition.png")); pg.set_viewport_size({"width":1440,"height":1000})
    # l'exploitant modifie : la course A2 (non placée) reste ; il retire M4 de rien… on change le chauffeur de A6 vers « Ne pas affecter »
    pg.select_option('select.pp_sel[data-cid="A6"]',""); 
    pg.click('[data-plan="valider"]'); pg.wait_for_timeout(1200)
    pg.screenshot(path=str(OUT/"4-planning-apres-validation.png"))
    st=pg.evaluate("JSON.stringify(__DB.courses.map(c=>[c.id,c.statut,c.conducteur_id,c.camion_id,c.remorque_id]))")
    w=pg.evaluate("JSON.stringify(__writes)")
    # capacités
    pg.evaluate("location.hash='parametres'"); pg.wait_for_timeout(600); pg.screenshot(path=str(OUT/"5-vehicules.png"),full_page=True)
    pg.click('[data-capedit="camions:c3"]'); pg.wait_for_timeout(300); pg.locator(".modal").screenshot(path=str(OUT/"6-capacite.png"))
    pg.fill("#cp_pal","19"); pg.click('[data-capsave="camions:c3"]'); pg.wait_for_timeout(800)
    cap=pg.evaluate("JSON.stringify(__DB.camions.find(c=>c.id==='c3'))")
    # import de plusieurs PDF
    pg.evaluate("location.hash='courses'"); pg.wait_for_timeout(500)
    pdf=b"%PDF-1.4\n% fichier fictif de test\n"
    pg.set_input_files("#pdfInput",[{"name":f"confirmation-{i}.pdf","mimeType":"application/pdf","buffer":pdf} for i in (1,2,3)])
    pg.wait_for_selector('[data-act="impsave"]',timeout=20000); pg.wait_for_timeout(300)
    h=pg.evaluate("document.querySelector('.modal').scrollHeight")+80; pg.set_viewport_size({"width":1440,"height":h}); pg.wait_for_timeout(300)
    pg.locator(".modal").screenshot(path=str(OUT/"7-import-plusieurs-pdf.png")); pg.set_viewport_size({"width":1440,"height":1000})
    imp=pg.evaluate("JSON.stringify(TP.S.importList.map(c=>[c.ref,c._fichier]))")
    print(json.dumps({"erreurs":errs,"courses_apres":json.loads(st),"ecritures":json.loads(w),"camion_c3":json.loads(cap),"import":json.loads(imp),"sorties":sorted({urllib.parse.urlparse(u).netloc for u in calls})},ensure_ascii=False,indent=1))
    b.close()
