-- Angemeldete Nutzer brauchen die Hilfsfunktionen für die RLS-Policies.
-- (Auf Supabase durch Default-Privilegien ohnehin gesetzt; hier ausdrücklich,
-- damit die Migrationen auch auf einer frischen Datenbank funktionieren.)
grant execute on function public.can_edit_indizio(uuid) to authenticated;
grant execute on function public.can_read_indizio(uuid) to authenticated;
grant execute on function public.indizio_role_of(uuid, uuid) to authenticated;
grant execute on function public.is_global_admin(uuid) to authenticated;
grant execute on function public.is_indizio_author(uuid) to authenticated;
