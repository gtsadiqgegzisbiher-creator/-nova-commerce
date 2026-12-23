-- Tighten seller payout privileges: sellers may read their own rows, only admins may mutate.
drop policy if exists "payouts admin manage" on public.seller_payouts;
create policy "payouts admin insert" on public.seller_payouts
  for insert to authenticated with check ((select private.is_admin()));
create policy "payouts admin update" on public.seller_payouts
  for update to authenticated using ((select private.is_admin()))
  with check ((select private.is_admin()));
create policy "payouts admin delete" on public.seller_payouts
  for delete to authenticated using ((select private.is_admin()));
grant select, insert, update, delete on public.seller_payouts to authenticated;
