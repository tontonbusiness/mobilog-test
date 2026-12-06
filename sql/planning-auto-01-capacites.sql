-- PiloteFret — planification automatique : capacités des véhicules (ajouts seulement, aucune donnée modifiée)
-- Appliqué d'abord sur la copie de test (mobilog-test). Production : uniquement après accord.
alter table public.camions   add column if not exists cap_palettes integer check (cap_palettes is null or cap_palettes between 0 and 99);
alter table public.camions   add column if not exists cap_metres numeric(5,2) check (cap_metres is null or cap_metres between 0 and 30);
alter table public.camions   add column if not exists poids_max integer check (poids_max is null or poids_max between 0 and 60000);
alter table public.camions   add column if not exists chargement_cote boolean;
alter table public.remorques add column if not exists cap_palettes integer check (cap_palettes is null or cap_palettes between 0 and 99);
alter table public.remorques add column if not exists cap_metres numeric(5,2) check (cap_metres is null or cap_metres between 0 and 30);
alter table public.remorques add column if not exists poids_max integer check (poids_max is null or poids_max between 0 and 60000);
alter table public.remorques add column if not exists chargement_cote boolean;
-- retour arrière :
-- alter table public.camions drop column cap_palettes, drop column cap_metres, drop column poids_max, drop column chargement_cote;
-- alter table public.remorques drop column cap_palettes, drop column cap_metres, drop column poids_max, drop column chargement_cote;
