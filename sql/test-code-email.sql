-- Tests du code par e-mail (copie de test) — tout est annulé à la fin (exception volontaire)
do $$
declare
  r text[] := '{}';
  u uuid := gen_random_uuid(); u2 uuid := gen_random_uuid();
  e uuid; e2 uuid;
  s1 uuid := gen_random_uuid(); s2 uuid := gen_random_uuid(); s3 uuid := gen_random_uuid(); s4 uuid := gen_random_uuid();
  t text; t2 text; ok boolean; n int; maintenant bigint := extract(epoch from now())::bigint;
  procedure_claims text;
begin
  -- données fictives
  insert into auth.users(id, instance_id, aud, role, email, encrypted_password, created_at, updated_at)
    values (u, '00000000-0000-0000-0000-000000000000','authenticated','authenticated','test-code-email@exemple.invalid','', now(), now()),
           (u2,'00000000-0000-0000-0000-000000000000','authenticated','authenticated','test-autre@exemple.invalid','', now(), now());
  insert into entreprises(nom) values ('Société fictive A (test code e-mail)') returning id into e;
  insert into entreprises(nom) values ('Société fictive B (sans code e-mail)') returning id into e2;
  delete from membres where user_id in (u,u2);
  insert into membres(user_id, entreprise_id, role) values (u, e, 'admin'), (u2, e2, 'admin');
  update entreprises set exige_code_email = true where id = e;

  -- helper : se mettre dans la peau d'une session
  -- s1 = mot de passe ; s2 = code e-mail récent ; s3 = code e-mail ancien (20 min) ; s4 = société B, mot de passe
  set local role authenticated;

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s1,'amr',json_build_array(json_build_object('method','password','timestamp',maintenant)))::text, true);
  r := r || ('01 mot de passe seul -> accès aux données refusé : ' || case when not public.mfa_ok() and not public.est_membre(e) then 'OK' else 'ECHEC' end);
  r := r || ('02 état : code requis, non validé : ' || case when (public.code_email_etat()->>'requis')::bool and not (public.code_email_etat()->>'valide')::bool then 'OK' else 'ECHEC' end);
  t := public.code_email_demarrer();
  r := r || ('03 jeton créé depuis la session mot de passe : ' || case when length(t)=48 then 'OK' else 'ECHEC' end);
  begin perform public.code_email_valider(t); r := r || '04 valider depuis la session mot de passe (sans code) : ECHEC';
  exception when others then r := r || ('04 valider sans code e-mail refusé : ' || case when sqlerrm='code_email_requis' then 'OK' else 'ECHEC '||sqlerrm end); end;

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s2,'amr',json_build_array(json_build_object('method','otp','timestamp',maintenant)))::text, true);
  begin perform public.code_email_demarrer(); r := r || '05 boîte mail seule : jeton obtenu : ECHEC';
  exception when others then r := r || ('05 boîte mail seule -> pas de jeton : ' || case when sqlerrm='mot_de_passe_requis' then 'OK' else 'ECHEC '||sqlerrm end); end;
  r := r || ('06 boîte mail seule -> données refusées : ' || case when not public.mfa_ok() and not public.est_membre(e) then 'OK' else 'ECHEC' end);
  begin perform public.code_email_valider('faux'); r := r || '07 mauvais jeton accepté : ECHEC';
  exception when others then r := r || ('07 mauvais jeton refusé : ' || case when sqlerrm='jeton_invalide' then 'OK' else 'ECHEC '||sqlerrm end); end;
  ok := public.code_email_valider(t);
  r := r || ('08 mot de passe + code -> accès aux données : ' || case when ok and public.mfa_ok() and public.est_membre(e) and public.est_staff(e) then 'OK' else 'ECHEC' end);

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s3,'amr',json_build_array(json_build_object('method','otp','timestamp',maintenant)))::text, true);
  begin perform public.code_email_valider(t); r := r || '09 jeton réutilisé : ECHEC';
  exception when others then r := r || ('09 jeton à usage unique : ' || case when sqlerrm='jeton_invalide' then 'OK' else 'ECHEC '||sqlerrm end); end;

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s1,'amr',json_build_array(json_build_object('method','password','timestamp',maintenant)))::text, true);
  r := r || ('10 la session mot de passe reste bloquée : ' || case when not public.mfa_ok() then 'OK' else 'ECHEC' end);
  t2 := public.code_email_demarrer();
  reset role; update code_email_jetons set expire_le = now() - interval '1 minute' where user_id = u and utilise_le is null; set local role authenticated;
  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s3,'amr',json_build_array(json_build_object('method','otp','timestamp',maintenant)))::text, true);
  begin perform public.code_email_valider(t2); r := r || '11 jeton expiré accepté : ECHEC';
  exception when others then r := r || ('11 jeton expiré refusé : ' || case when sqlerrm='jeton_invalide' then 'OK' else 'ECHEC '||sqlerrm end); end;

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s1,'amr',json_build_array(json_build_object('method','password','timestamp',maintenant)))::text, true);
  t2 := public.code_email_demarrer();
  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s3,'amr',json_build_array(json_build_object('method','otp','timestamp',maintenant-1200)))::text, true);
  begin perform public.code_email_valider(t2); r := r || '12 code e-mail trop ancien accepté : ECHEC';
  exception when others then r := r || ('12 code e-mail de plus de 15 min refusé : ' || case when sqlerrm='code_email_requis' then 'OK' else 'ECHEC '||sqlerrm end); end;

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s1,'amr',json_build_array(json_build_object('method','password','timestamp',maintenant)))::text, true);
  n := 0; begin for i in 1..6 loop perform public.code_email_demarrer(); n := n+1; end loop;
  exception when others then null; end;
  r := r || ('13 limite de 5 demandes par quart d''heure : ' || case when n < 6 then 'OK ('||n||' acceptées en plus)' else 'ECHEC' end);

  perform set_config('request.jwt.claims', json_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s2,'amr',json_build_array(json_build_object('method','otp','timestamp',maintenant)))::text, true);
  begin update entreprises set exige_code_email = false where id = e; r := r || '14 désactivation par simple mise à jour : ECHEC';
  exception when others then r := r || ('14 désactivation directe refusée : ' || case when sqlerrm='interdit' then 'OK' else 'ECHEC '||sqlerrm end); end;
  ok := public.regler_code_email(false);
  r := r || ('15 l''administrateur peut désactiver par le réglage : ' || case when ok=false and not (select exige_code_email from entreprises where id=e) then 'OK' else 'ECHEC' end);

  perform set_config('request.jwt.claims', json_build_object('sub',u2,'role','authenticated','aal','aal1','session_id',s4,'amr',json_build_array(json_build_object('method','password','timestamp',maintenant)))::text, true);
  r := r || ('16 autre société sans le réglage : rien ne change : ' || case when public.mfa_ok() and public.est_membre(e2) and not public.est_membre(e) then 'OK' else 'ECHEC' end);
  begin perform public.regler_code_email(true); exception when others then r := r || ('17 ECHEC '||sqlerrm); end;

  reset role;
  r := r || ('17 un admin ne règle que sa propre société : ' || case when not (select exige_code_email from entreprises where id=e) and (select exige_code_email from entreprises where id=e2) then 'OK' else 'ECHEC' end);
  raise exception 'RESULTATS%', E'\n' || array_to_string(r, E'\n');
end $$;
