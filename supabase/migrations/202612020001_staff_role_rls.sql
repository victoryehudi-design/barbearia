-- Segurança de acesso BARBER. Faça backup e confira políticas antes de aplicar.
alter table public.services enable row level security;
alter table public.business_hours enable row level security;
alter table public.blocked_dates enable row level security;
alter table public.appointments enable row level security;
alter table public.payments enable row level security;
drop policy if exists "staff manage services" on public.services;
drop policy if exists "staff manage hours" on public.business_hours;
drop policy if exists "staff manage blocks" on public.blocked_dates;
drop policy if exists "staff read appointments" on public.appointments;
drop policy if exists "staff update appointments" on public.appointments;
drop policy if exists "staff read payments" on public.payments;
create policy "staff manage services" on public.services for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin') with check ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff manage hours" on public.business_hours for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin') with check ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff manage blocks" on public.blocked_dates for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin') with check ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff read appointments" on public.appointments for select to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff update appointments" on public.appointments for update to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin') with check ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff read payments" on public.payments for select to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
