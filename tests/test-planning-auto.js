// Test du moteur « Proposer le planning » — données 100 % fictives
const M = require("../app/planauto.js");
const G = { "Évry":[2.441,48.629],"Massy":[2.274,48.731],"Wissous":[2.326,48.733],"Nanterre":[2.206,48.892],"Gennevilliers":[2.295,48.933],"Rueil-Malmaison":[2.178,48.877],
  "Saint-Quentin":[3.287,49.847],"Gonesse":[2.449,48.987],"Roissy-en-France":[2.517,49.004],"Rungis":[2.349,48.748],"Créteil":[2.456,48.790],"Meaux":[2.878,48.960],
  "Lieusaint":[2.550,48.630],"Orléans":[1.909,47.903],"Lille":[3.057,50.629],"Saint-Denis":[2.358,48.936],"Aulnay-sous-Bois":[2.497,48.938] };
const CP = { "Évry":"91000","Massy":"91300","Wissous":"91320","Nanterre":"92000","Gennevilliers":"92230","Rueil-Malmaison":"92500","Saint-Quentin":"02100","Gonesse":"95500",
  "Roissy-en-France":"95700","Rungis":"94150","Créteil":"94000","Meaux":"77100","Lieusaint":"77127","Orléans":"45000","Lille":"59000","Saint-Denis":"93200","Aulnay-sous-Bois":"93600" };
const J="2026-12-08";
const C=(id,donneur,ev,eh,lv,lh,pal,extra={})=>Object.assign({id,donneur,ref:"TEST-"+id,enlDate:J,livDate:J,enlVille:ev,enlCp:CP[ev],enlHeure:eh,livVille:lv,livCp:CP[lv],livHeure:lh,palettes:pal,enlGps:G[ev],livGps:G[lv],statut:"a_planifier"},extra);
const courses=[
  C("M1","Client Fictif A","Évry","07:00","Nanterre","10:00",33),
  C("A1","Client Fictif B","Gennevilliers","13:00","Gonesse","15:30",20),
  C("A2","Client Fictif C","Saint-Quentin","13:00","Roissy-en-France","16:00",24),
  C("M2","Client Fictif D","Massy","08:00","Rungis","10:00",10),
  C("A3","Client Fictif E","Créteil","13:30","Lieusaint","15:30",8),
  C("M3","Client Fictif F","Gonesse","06:30","Saint-Denis","08:30",30,{instructions:"Chargement par le côté uniquement"}),
  C("A4","Client Fictif G","Aulnay-sous-Bois","12:30","Meaux","14:30",26),
  C("M4","Client Fictif H","Roissy-en-France","07:00","Lille","12:00",33),
  C("M5","Client Fictif I","Wissous","07:30","Rueil-Malmaison","10:00",36),
  C("A5","Client Fictif J","Rueil-Malmaison","14:00","Orléans","17:30",12),
  C("M6","Client Fictif K","Rungis","06:00","Créteil","07:30",4),
  C("A6","Client Fictif L","Massy","12:00","Évry","14:00",5),
];
const cam=(immat,type,x={})=>Object.assign({id:immat,immat,type},x), rem=(immat,x={})=>Object.assign({id:immat,immat},x);
const K=(id,nom,c,r,fixes=[])=>({id,nom,cam:c,rem:r,cap:M.capEnsemble(c,r),fixes});
const chauffeurs=[
  K("k1","Karim (fictif)",cam("TR-001","Tracteur"),rem("SR-TAUT-1",{chargementCote:true})),
  K("k2","Sofiane (fictif)",cam("TR-002","Tracteur"),rem("SR-FOURG-1",{chargementCote:false})),
  K("k3","Mehdi (fictif)",cam("PO-019","Porteur 19 T"),null),
  K("k4","Yanis (fictif)",cam("VL-020","VL 20 m3 hayon"),null),
  K("k5","Nabil (fictif)",cam("TR-003","Tracteur"),rem("SR-TAUT-2",{chargementCote:true})),
  K("k6","Lucas (fictif)",cam("PO-012","Porteur 12 T"),null,[C("F1","Client Fictif déjà affecté","Saint-Denis","07:00","Rungis","09:30",9,{statut:"envoyee",conducteurId:"k6"})]),
];
const r=M.planifier({courses,chauffeurs,params:{rayon:30,rayonMax:50}});
const L=it=>it?`${it.fixe?"[déjà affectée] ":""}${it.c.id} ${it.c.enlVille} (${M.dep(it.c.enlCp)}) ${it.c.enlHeure} → ${it.c.livVille} (${M.dep(it.c.livCp)}) ${it.c.palettes} pal.`:"libre";
const out=[];
out.push(`PROPOSITION ${J} — ${r.stats.placees}/${r.stats.courses} courses placées, ${r.stats.chauffeurs} chauffeurs, ${r.stats.paires} matin+après-midi, ≈ ${r.stats.kmVide} km à vide`,"");
r.chauffeurs.forEach(d=>{ out.push(`■ ${d.k.nom} — ${[d.k.cam&&d.k.cam.immat,d.k.rem&&d.k.rem.immat].filter(Boolean).join(" + ")} (${d.k.cap.pal} pal.)`);
  out.push("   Matin      : "+L(d.matin));
  if(d.apm&&d.apm.lien) out.push(`   ↳ ${d.apm.lien.km} km à vide, sur place vers ${M.hhmm(d.apm.lien.arrivee)}${d.apm.lien.elargi?" (rayon élargi)":""}`);
  out.push("   Après-midi : "+L(d.apm)); d.notes.forEach(n=>out.push("   ! "+n)); out.push(""); });
out.push("NON PLACÉES :"); r.nonPlacees.forEach(x=>out.push(`   - ${x.c.id} ${x.c.enlVille} → ${x.c.livVille} : ${x.why}`));
console.log(out.join("\n"));
// --- vérifications automatiques ---
const who=id=>{ const d=r.chauffeurs.find(d=>[d.matin,d.apm].some(it=>it&&it.c.id===id)); return d&&d.k.id; };
const checks=[
 ["M1 vide dans le 92 : son chauffeur recharge dans le 92 ou à moins de 30 km", (()=>{ const d=r.chauffeurs.find(d=>d.matin&&d.matin.c.id==="M1"); return d && d.apm && (M.dep(d.apm.c.enlCp)==="92" || d.apm.lien.km<=30); })()],
 ["M4 (33 pal.) non placée : le seul chauffeur libre n'a qu'un VL", r.nonPlacees.some(x=>x.c.id==="M4"&&/Yanis.*6 places/.test(x.why))],
 ["A2 (rechargement dans le 02) n'est pas donnée après une livraison dans le 92", !["M1","M5"].some(m=>who(m)&&who(m)===who("A2"))],
 ["M3 (côté exigé) sur une remorque tautliner", ["k1","k5"].includes(who("M3"))],
 ["M5 (36 palettes) non placée avec la raison « aucun véhicule assez grand »", r.nonPlacees.some(x=>x.c.id==="M5"&&/assez grand/.test(x.why))],
 ["Lucas (course déjà affectée le matin, vide à Rungis) reçoit une 2e course proche de Rungis", (()=>{ const d=r.chauffeurs.find(d=>d.k.id==="k6"); return d.apm && d.apm.lien && d.apm.lien.km<=30; })()],
 ["La course déjà affectée de Lucas n'est pas déplacée", r.chauffeurs.find(d=>d.k.id==="k6").matin.c.id==="F1"],
 ["Aucune course placée deux fois", (()=>{ const ids=r.chauffeurs.flatMap(d=>[d.matin,d.apm].filter(Boolean).map(it=>it.c.id)); return new Set(ids).size===ids.length; })()],
 ["Aucune course placée sur un véhicule trop petit", r.chauffeurs.every(d=>[d.matin,d.apm].every(it=>!it||it.fixe||!M.horsCapacite(it.c,d.k.cap)))],
 ["Chaque 2e course est atteignable à l'heure", r.chauffeurs.every(d=>!(d.matin&&d.apm&&d.apm.lien)||d.apm.lien.arrivee<=d.apm.h.limiteEnl)],
 ["Toute course non placée a une raison", r.nonPlacees.every(x=>x.why&&x.why.length>5)],
];
console.log("\nVÉRIFICATIONS :"); let ok=0; checks.forEach(([t,v])=>{ console.log((v?"  OK   ":"  ÉCHEC ")+t); if(v) ok++; });
console.log(`\n${ok}/${checks.length} vérifications réussies`); process.exit(ok===checks.length?0:1);
