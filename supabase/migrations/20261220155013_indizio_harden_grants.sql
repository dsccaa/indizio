-- Hilfs- und Triggerfunktionen nicht über die API für anonyme Nutzer aufrufbar machen.
-- get_indizio_by_code bleibt öffentlich (Scan ohne Anmeldung).
revoke execute on function public.can_edit_indizio(uuid) from public, anon;
revoke execute on function public.can_read_indizio(uuid) from public, anon;
revoke execute on function public.indizio_role_of(uuid, uuid) from public, anon;
revoke execute on function public.is_global_admin(uuid) from public, anon;
revoke execute on function public.is_indizio_author(uuid) from public, anon;
revoke execute on function public.handle_new_indizio() from public, anon, authenticated;
revoke execute on function public.keep_last_author() from public, anon, authenticated;
