-- Allow a customer to see their own workspace identity after a grant expires,
-- so the UI can show a locked/expired state. Projects, devices and readings
-- remain protected by the active-grant membership helper.
create policy "members can view their own workspace identity after expiry"
on public.organizations for select to authenticated
using (exists(select 1 from public.organization_members m
  where m.organization_id=organizations.id and m.user_id=(select auth.uid())));
