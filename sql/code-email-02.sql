-- Le réglage « code par e-mail » ne se change que par regler_code_email() (administrateur), pas par une simple mise à jour.
create or replace function public.proteger_code_email()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.exige_code_email is distinct from old.exige_code_email
     and coalesce(current_setting('pf.reglage_code_email', true), '') <> 'oui'
     and current_user in ('authenticated','anon') then
    raise exception 'interdit';
  end if;
  return new;
end $$;
drop trigger if exists proteger_code_email on public.entreprises;
create trigger proteger_code_email before update on public.entreprises for each row execute function public.proteger_code_email();

create or replace function public.regler_code_email(p_actif boolean)
returns boolean language plpgsql volatile security definer set search_path = public as $$
declare eid uuid;
begin
  select m.entreprise_id into eid from membres m where m.user_id = auth.uid() and m.role = 'admin' limit 1;
  if eid is null or not public.mfa_ok() then raise exception 'interdit'; end if;
  if eid = 'de000000-0000-4000-8000-000000000001' then raise exception 'demo'; end if;
  perform set_config('pf.reglage_code_email', 'oui', true);
  update entreprises set exige_code_email = p_actif where id = eid;
  perform set_config('pf.reglage_code_email', '', true);
  return p_actif;
end $$;
revoke all on function public.regler_code_email(boolean) from public, anon;
grant execute on function public.regler_code_email(boolean) to authenticated;
-- retour arrière : drop trigger proteger_code_email on public.entreprises; drop function public.proteger_code_email();
