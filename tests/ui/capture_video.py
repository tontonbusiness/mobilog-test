# Captures pour la vidéo : code de PRODUCTION (pilotefret), faux Supabase en mémoire, données de démo fictives
import json, re, pathlib, urllib.parse
from playwright.sync_api import sync_playwright
import importlib.util
spec=importlib.util.spec_from_file_location("r","run2.py")  # on réutilise les tables GPS
src=open("run2.py").read(); GEO=eval(re.search(r"GEO=(\{.*?\})\n",src).group(1)); CP=eval(re.search(r"CP=(\{.*?\})\n",src).group(1))
GEO["Massy"]=[2.274,48.731]; CP["Massy"]="91300"
APP=pathlib.Path("/home/claude/pilotefret"); OUT=pathlib.Path("/home/claude/video-quai/v2/ecrans/propres")
FAKE=pathlib.Path("fake-demo.js").read_text()
def route(r):
    u=r.request.url
    if u.startswith("https://app.local/"):
        p=urllib.parse.urlparse(u).path; f=APP/(p.lstrip("/") or "index.html")
        if f.is_file():
            body=f.read_bytes()
            if f.name=="index.html": body=re.sub(rb' integrity="[^"]*"',b"",body)
            ct={"js":"application/javascript","html":"text/html","png":"image/png","css":"text/css","svg":"image/svg+xml","json":"application/json","webmanifest":"application/json"}.get(f.suffix[1:],"application/octet-stream")
            return r.fulfill(status=200,body=body,headers={"content-type":ct+"; charset=utf-8"})
        return r.fulfill(status=404,body="")
    if "supabase-js" in u: return r.fulfill(status=200,body=FAKE,headers={"content-type":"application/javascript"})
    if "geocodage/search" in u:
        q=urllib.parse.parse_qs(urllib.parse.urlparse(u).query).get("q",[""])[0]
        feats=[{"geometry":{"coordinates":GEO[v]},"properties":{"score":0.9,"postcode":CP[v],"city":v}} for v in GEO if v.lower() in q.lower()][:1]
        return r.fulfill(status=200,body=json.dumps({"features":feats}),headers={"content-type":"application/json"})
    if u.startswith("https://cdn.jsdelivr.net/"): return r.fulfill(status=200,body="",headers={"content-type":"application/javascript"})
    return r.abort()
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=["--no-sandbox","--lang=fr-FR"])
    pg=b.new_page(viewport={"width":1366,"height":577},locale="fr-FR",device_scale_factor=2)
    errs=[]; pg.on("pageerror",lambda e:errs.append(str(e)))
    pg.route("**/*",route)
    pg.goto("https://app.local/index.html#planning"); pg.wait_for_timeout(1500)
    pg.evaluate("TP.S.date='2026-12-08'; TP.render()"); pg.wait_for_timeout(500)
    pg.add_style_tag(content="*{caret-color:transparent} ::-webkit-scrollbar{display:none}")
    pg.evaluate("document.querySelectorAll('input[type=date]').forEach(i=>{const v=i.value; if(v){i.type='text'; i.value=v.split('-').reverse().join('/');}})"); pg.screenshot(path=str(OUT/"11-auto-avant.png"))
    bb=pg.locator('[data-plan="ouvrir"]').bounding_box(); print("bouton",bb)
    pg.click('[data-plan="ouvrir"]'); pg.wait_for_timeout(300)
    pg.click('[data-plan="calculer"]'); pg.wait_for_selector('[data-plan="valider"]',timeout=20000); pg.wait_for_timeout(400)
    pg.evaluate("document.activeElement&&document.activeElement.blur()")
    h=pg.evaluate("document.querySelector('.modal').scrollHeight")+60
    pg.set_viewport_size({"width":1366,"height":h}); pg.wait_for_timeout(400)
    pg.screenshot(path=str(OUT/"12-auto-proposition.png"))
    # positions utiles (lignes « km à vide », bouton Valider)
    info=pg.evaluate("""JSON.stringify({vide:[...document.querySelectorAll('.modal div')].filter(d=>/km à vide/.test(d.innerText)&&d.children.length<=1&&d.innerText.length<90).map(d=>{const r=d.getBoundingClientRect();return [r.x,r.y,r.width,r.height]}), valider:(()=>{const r=document.querySelector('[data-plan="valider"]').getBoundingClientRect();return [r.x,r.y,r.width,r.height]})(), modal:(()=>{const r=document.querySelector('.modal').getBoundingClientRect();return [r.x,r.y,r.width,r.height]})()})""")
    print(info); open(OUT/"12-auto-proposition.json","w").write(info)
    pg.click('[data-plan="valider"]'); pg.wait_for_timeout(600)
    pg.set_viewport_size({"width":1366,"height":577}); pg.evaluate("document.querySelectorAll('.toast,#toast').forEach(t=>t.remove())"); pg.wait_for_timeout(5000)
    pg.evaluate("document.querySelectorAll('input[type=date]').forEach(i=>{const v=i.value; if(v){i.type='text'; i.value=v.split('-').reverse().join('/');}})"); pg.screenshot(path=str(OUT/"13-auto-apres.png"))
    print("erreurs",errs); b.close()
