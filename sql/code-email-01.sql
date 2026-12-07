-- PiloteFret — double authentification par code e-mail (réglage par entreprise)
-- Principe : la connexion demande le MOT DE PASSE puis un CODE reçu par e-mail.
--   1. session « mot de passe »  -> code_email_demarrer()   : crée un jeton à usage unique (10 min)
--   2. Supabase Auth envoie le code (signInWithOtp, modèle « Magic Link » avec {{ .Token }})
--   3. session « code e-mail »    -> code_email_valider(jeton) : la session est marquée vérifiée
--   La base refuse les données tant que la session n'est pas vérifiée (mfa_ok, utilisée par toutes les règles d'accès).
--   Mot de passe seul : pas de code. Boîte mail seule : pas de jeton (il faut une session « mot de passe »).
-- Ajouts uniquement. Appliqué d'abord sur la copie de test.

alter table public.entreprises add column if not exists exige_code_email boolean not null default false;

create table if not exists public.code_email_jetons (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  jeton_hash text not null,
  cree_le timestamptz not null default now(),
  expire_le timestamptz not null default now() + interval '10 minutes',
  utilise_le timestamptz
);
create index if not exists code_email_jetons_user on public.code_email_jetons(user_id, cree_le desc);
alter table public.code_email_jetons enable row level security;           -- aucune règle : accès seulement par les fonctions ci-dessous
revoke all on public.code_email_jetons from anon, authenticated;

create table if not exists public.code_email_sessions (
  session_id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  valide_le timestamptz not null default now()
);
alter table public.code_email_sessions enable row level security;
revoke all on public.code_email_sessions from anon, authenticated;

-- méthodes de connexion de la session courante (jeton JWT)
create or replace function public.session_methode(m text, max_age_sec int default null)
returns boolean language sql stable set search_path = public as $$
  select exists (
    select 1 from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) a
    where a ->> 'method' = m
      and (max_age_sec is null or (a ->> 'timestamp')::bigint >= extract(epoch from now())::bigint - max_age_sec)
  ) $$;

create or replace function public.code_email_requis()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from membres m join entreprises e on e.id = m.entreprise_id
                 where m.user_id = auth.uid() and m.role in ('admin','exploitant') and e.exige_code_email) $$;

create or replace function public.code_email_session_ok()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from code_email_sessions s
                 where s.session_id = nullif(auth.jwt() ->> 'session_id','')::uuid and s.user_id = auth.uid()) $$;

-- contrôle central : appli d'authentification (si activée) ET code e-mail (si l'entreprise l'exige)
create or replace function public.mfa_ok()
returns boolean language sql stable security definer set search_path = public, auth as $$
  select (coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
          or not exists (select 1 from auth.mfa_factors f where f.user_id = auth.uid() and f.status = 'verified'))
     and (coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
          or not public.code_email_requis()
          or public.code_email_session_ok()) $$;

-- état pour l'écran de connexion
create or replace function public.code_email_etat()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('requis', public.code_email_requis(), 'valide', public.code_email_session_ok(),
                            'mot_de_passe', public.session_methode('password')) $$;

-- étape 1 : depuis la session « mot de passe » uniquement
create or replace function public.code_email_demarrer()
returns text language plpgsql volatile security definer set search_path = public, extensions as $$
declare j text;
begin
  if auth.uid() is null then raise exception 'non_connecte'; end if;
  if not public.session_methode('password', 1800) then raise exception 'mot_de_passe_requis'; end if;
  if (select count(*) from code_email_jetons where user_id = auth.uid() and cree_le > now() - interval '15 minutes') >= 5
    then raise exception 'trop_de_demandes'; end if;
  j := encode(gen_random_bytes(24), 'hex');
  insert into code_email_jetons(user_id, jeton_hash) values (auth.uid(), encode(digest(j, 'sha256'), 'hex'));
  delete from code_email_jetons where cree_le < now() - interval '1 day';
  return j;
end $$;

-- étape 3 : depuis la session ouverte par le code e-mail (méthode « otp » de moins de 15 min)
create or replace function public.code_email_valider(p_jeton text)
returns boolean language plpgsql volatile security definer set search_path = public, extensions as $$
declare jid bigint; sid uuid;
begin
  if auth.uid() is null then raise exception 'non_connecte'; end if;
  if not (public.session_methode('otp', 900) or public.session_methode('magiclink', 900)) then raise exception 'code_email_requis'; end if;
  sid := nullif(auth.jwt() ->> 'session_id','')::uuid;
  if sid is null then raise exception 'session_inconnue'; end if;
  select id into jid from code_email_jetons
   where user_id = auth.uid() and jeton_hash = encode(digest(coalesce(p_jeton,''), 'sha256'), 'hex')
     and utilise_le is null and expire_le > now()
   for update;
  if jid is null then raise exception 'jeton_invalide'; end if;
  update code_email_jetons set utilise_le = now() where id = jid;
  insert into code_email_sessions(session_id, user_id) values (sid, auth.uid()) on conflict (session_id) do nothing;
  delete from code_email_sessions where valide_le < now() - interval '60 days';
  return true;
end $$;

-- réglage par l'administrateur de l'entreprise
create or replace function public.regler_code_email(p_actif boolean)
returns boolean language plpgsql volatile security definer set search_path = public as $$
declare eid uuid;
begin
  select m.entreprise_id into eid from membres m where m.user_id = auth.uid() and m.role = 'admin' limit 1;
  if eid is null or not public.mfa_ok() then raise exception 'interdit'; end if;
  if eid = 'de000000-0000-4000-8000-000000000001' then raise exception 'demo'; end if;
  update entreprises set exige_code_email = p_actif where id = eid;
  return p_actif;
end $$;

revoke all on function public.session_methode(text,int), public.code_email_requis(), public.code_email_session_ok(),
  public.code_email_etat(), public.code_email_demarrer(), public.code_email_valider(text), public.regler_code_email(boolean) from public, anon;
grant execute on function public.code_email_etat(), public.code_email_demarrer(), public.code_email_valider(text),
  public.regler_code_email(boolean) to authenticated;
grant execute on function public.session_methode(text,int), public.code_email_requis(), public.code_email_session_ok() to authenticated;

-- retour arrière :
-- (1) remettre l'ancienne mfa_ok :
--   create or replace function public.mfa_ok() returns boolean language sql stable security definer set search_path = public, auth as $$
--     select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2' or not exists (select 1 from auth.mfa_factors f where f.user_id = auth.uid() and f.status = 'verified') $$;
-- (2) drop function public.regler_code_email(boolean), public.code_email_valider(text), public.code_email_demarrer(), public.code_email_etat(),
--       public.code_email_session_ok(), public.code_email_requis(), public.session_methode(text,int);
--     drop table public.code_email_sessions, public.code_email_jetons; alter table public.entreprises drop column exige_code_email;
