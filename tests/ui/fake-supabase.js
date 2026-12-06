/* Faux Supabase EN MÉMOIRE pour tester l'écran sans toucher aucune base réelle. Données 100 % fictives. */
(function(){
const J="2026-12-08", EID="te500000-0000-4000-8000-000000000001";
const G={"Évry":"91000","Massy":"91300","Wissous":"91320","Nanterre":"92000","Gennevilliers":"92230","Rueil-Malmaison":"92500","Saint-Quentin":"02100","Gonesse":"95500","Roissy-en-France":"95700","Rungis":"94150","Créteil":"94000","Meaux":"77100","Lieusaint":"77127","Orléans":"45000","Lille":"59000","Saint-Denis":"93200","Aulnay-sous-Bois":"93600"};
let n=0; const C=(id,donneur,ev,eh,lv,lh,pal,x={})=>Object.assign({id,entreprise_id:EID,statut:"a_planifier",donneur,ref:"TEST-"+id,prix:400+(n++)*35,enl_nom:"Entrepôt fictif",enl_adresse:"",enl_cp:G[ev],enl_ville:ev,enl_date:J,enl_heure:eh,liv_nom:"Client fictif",liv_adresse:"",liv_cp:G[lv],liv_ville:lv,liv_date:J,liv_heure:lh,palettes:pal,docs:[],incidents:[]},x);
const DB={
 entreprises:[{id:EID,nom:"Transports Fictifs (test)",abonnement:"actif"}],
 membres:[{user_id:"u1",entreprise_id:EID,role:"admin",conducteur_id:null}],
 courses:[
  C("M1","Client Fictif A","Évry","07:00","Nanterre","10:00",33), C("A1","Client Fictif B","Gennevilliers","13:00","Gonesse","15:30",20),
  C("A2","Client Fictif C","Saint-Quentin","13:00","Roissy-en-France","16:00",24), C("M2","Client Fictif D","Massy","08:00","Rungis","10:00",10),
  C("A3","Client Fictif E","Créteil","13:30","Lieusaint","15:30",8), C("M3","Client Fictif F","Gonesse","06:30","Saint-Denis","08:30",30,{instructions:"Chargement par le côté uniquement"}),
  C("A4","Client Fictif G","Aulnay-sous-Bois","12:30","Meaux","14:30",26), C("M4","Client Fictif H","Roissy-en-France","07:00","Lille","12:00",33),
  C("M5","Client Fictif I","Wissous","07:30","Rueil-Malmaison","10:00",36), C("A5","Client Fictif J","Rueil-Malmaison","14:00","Orléans","17:30",12),
  C("M6","Client Fictif K","Rungis","06:00","Créteil","07:30",4), C("A6","Client Fictif L","Massy","12:00","Évry","14:00",5),
  C("F1","Client Fictif déjà affecté","Saint-Denis","07:00","Rungis","09:30",9,{statut:"envoyee",conducteur_id:"k6",camion_id:"c6"}) ],
 conducteurs:[["k1","Karim (fictif)","c1"],["k2","Sofiane (fictif)","c2"],["k3","Mehdi (fictif)","c3"],["k4","Yanis (fictif)","c4"],["k5","Nabil (fictif)","c5"],["k6","Lucas (fictif)","c6"]].map(([id,nom,cam])=>({id,entreprise_id:EID,nom,tel:"0600000000",camion_id:cam,actif:true,repos:[]})),
 camions:[["c1","TR-001-AA","Tracteur","r1"],["c2","TR-002-AA","Tracteur","r2"],["c3","PO-019-AA","Porteur 19 T",null],["c4","VL-020-AA","VL 20 m3 hayon",null],["c5","TR-003-AA","Tracteur","r3"],["c6","PO-012-AA","Porteur 12 T",null]].map(([id,immat,type,rem])=>({id,entreprise_id:EID,immat,type,remorque_id:rem,actif:true,cap_palettes:null,cap_metres:null,poids_max:null,chargement_cote:null})),
 remorques:[["r1","SR-TAUT-01",true],["r2","SR-FOURG-01",false],["r3","SR-TAUT-02",true]].map(([id,immat,cote])=>({id,entreprise_id:EID,immat,actif:true,cap_palettes:null,cap_metres:null,poids_max:null,chargement_cote:cote})),
 course_affectations:[], acces_conducteurs:[]
};
window.__DB=DB; window.__writes=[];
function Q(t){ this.t=t; this.f=[]; this.op="select"; this.v=null; this.one=false; }
Q.prototype={ select(){ if(this.op==="insert") this.ret=true; return this; }, eq(k,v){ this.f.push(r=>r[k]===v); return this; }, in(k,a){ this.f.push(r=>a.includes(r[k])); return this; },
 or(){ return this; }, order(){ return this; }, limit(){ return this; }, single(){ this.one=true; return this; }, maybeSingle(){ this.one=true; return this; },
 update(v){ this.op="update"; this.v=v; return this; }, insert(v){ this.op="insert"; this.v=v; return this; }, delete(){ this.op="delete"; return this; },
 then(res,rej){ const T=DB[this.t]||(DB[this.t]=[]); let data;
   if(this.op==="select"){ data=T.filter(r=>this.f.every(f=>f(r))).map(r=>Object.assign({},r)); if(this.one) data=data[0]||null; }
   else if(this.op==="update"){ const rows=T.filter(r=>this.f.every(f=>f(r))); rows.forEach(r=>Object.assign(r,this.v)); window.__writes.push({t:this.t,op:"update",n:rows.length,v:this.v}); data=null; }
   else if(this.op==="insert"){ const L=[].concat(this.v).map(x=>Object.assign({id:"new"+Math.random().toString(36).slice(2,8)},x)); T.push(...L); window.__writes.push({t:this.t,op:"insert",n:L.length}); data=this.ret?L:null; }
   else { data=null; }
   return Promise.resolve({data,error:null}).then(res,rej); } };
const LECTURES={"confirmation-1.pdf":[{donneur:"Client Fictif M",ref:"PDF-001",enlVille:"Gennevilliers",enlCp:"92230",enlDate:J,enlHeure:"14:00",livVille:"Meaux",livCp:"77100",livHeure:"16:30",palettes:18,prix:520}],
 "confirmation-2.pdf":[{donneur:"Client Fictif N",ref:"PDF-002",enlVille:"Évry",enlCp:"91000",enlDate:J,enlHeure:"07:30",livVille:"Nanterre",livCp:"92000",livHeure:"10:30",palettes:26,prix:480},{donneur:"Client Fictif O",ref:"PDF-003",enlVille:"Rungis",enlCp:"94150",enlDate:J,enlHeure:"13:00",livVille:"Créteil",livCp:"94000",palettes:6,prix:210}],
 "confirmation-3.pdf":[{donneur:"Client Fictif A",ref:"TEST-M1",enlVille:"Évry",enlCp:"91000",enlDate:J,enlHeure:"07:00",livVille:"Nanterre",livCp:"92000",palettes:33,prix:400}]};
let lastFile=null;
const sb={ auth:{ getSession:async()=>({data:{session:{user:{id:"u1",email:"test@exemple.invalid"}}}}), getUser:async()=>({data:{},error:null}), onAuthStateChange(){},
   mfa:{ getAuthenticatorAssuranceLevel:async()=>({data:{currentLevel:"aal1",nextLevel:"aal1"}}) }, signOut:async()=>({}) },
 from:t=>new Q(t), rpc:async()=>({data:[],error:null}), channel:()=>({on(){return this;},subscribe(){return this;}}), removeChannel(){},
 functions:{ invoke:async(name,{body})=>{ if(name!=="lire-confirmation") return {data:{},error:null}; await new Promise(r=>setTimeout(r,300)); return {data:{courses:LECTURES[window.__lastUpload]||[]},error:null}; } },
 storage:{ from:()=>({ upload:async(p)=>{ window.__lastUpload=p.split("/").pop().replace(/^\d+-/,""); return {data:{},error:null}; }, createSignedUrl:async()=>({data:{signedUrl:"about:blank"}}) }) } };
window.supabase={ createClient:()=>sb };
})();
