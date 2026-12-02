-- BARBER: esquema inicial Supabase. Execute no SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.services(
 id uuid primary key default gen_random_uuid(), name text not null,
 price numeric(10,2) not null check(price>0),
 duration_minutes int not null check(duration_minutes between 10 and 480),
 active boolean not null default true, created_at timestamptz not null default now()
);
create table if not exists public.business_hours(
 weekday int primary key check(weekday between 0 and 6), is_open boolean not null default false,
 opens_at time, closes_at time, break_start time, break_end time,
 check(not is_open or (opens_at is not null and closes_at>opens_at))
);
create table if not exists public.blocked_dates(
 id uuid primary key default gen_random_uuid(), blocked_date date not null unique,
 reason text, created_at timestamptz default now()
);
create table if not exists public.appointments(
 id uuid primary key default gen_random_uuid(),
 booking_code text unique not null default upper(substr(encode(gen_random_bytes(6),'hex'),1,10)),
 service_id uuid not null references public.services(id), customer_name text not null,
 customer_phone text not null, booking_date date not null, start_time time not null, end_time time not null,
 total_amount numeric(10,2) not null, deposit_amount numeric(10,2) not null,
 remaining_amount numeric(10,2) not null, status text not null default 'pending_payment'
 check(status in('pending_payment','confirmed','cancelled','completed','no_show')),
 payment_status text not null default 'pending' check(payment_status in('pending','paid','failed','refunded')),
 payment_provider text, provider_payment_id text unique, payment_url text, created_at timestamptz not null default now(),
 check(deposit_amount=round(total_amount*0.5,2)), check(remaining_amount=total_amount-deposit_amount)
);
create index if not exists appointments_date_idx on public.appointments(booking_date,start_time);
create table if not exists public.payments(
 id uuid primary key default gen_random_uuid(), appointment_id uuid not null references public.appointments(id) on delete cascade,
 provider text not null, provider_payment_id text unique, amount numeric(10,2) not null,
 status text not null default 'pending', raw_event jsonb, created_at timestamptz default now()
);
alter table public.services enable row level security;
alter table public.business_hours enable row level security;
alter table public.blocked_dates enable row level security;
alter table public.appointments enable row level security;
alter table public.payments enable row level security;

drop policy if exists "public read active services" on public.services;
drop policy if exists "staff manage services" on public.services;
drop policy if exists "public read hours" on public.business_hours;
drop policy if exists "staff manage hours" on public.business_hours;
drop policy if exists "public read blocked dates" on public.blocked_dates;
drop policy if exists "staff manage blocks" on public.blocked_dates;
drop policy if exists "staff read appointments" on public.appointments;
drop policy if exists "staff update appointments" on public.appointments;
drop policy if exists "staff read payments" on public.payments;
drop policy if exists "public read services" on public.services;
drop policy if exists "authenticated manage services" on public.services;
drop policy if exists "public read business hours" on public.business_hours;
drop policy if exists "authenticated manage business hours" on public.business_hours;
drop policy if exists "public read blocked dates" on public.blocked_dates;
drop policy if exists "authenticated manage blocked dates" on public.blocked_dates;
drop policy if exists "authenticated read appointments" on public.appointments;
drop policy if exists "authenticated update appointments" on public.appointments;
drop policy if exists "authenticated read payments" on public.payments;

create policy "public read active services" on public.services for select to anon,authenticated
 using(active or (select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff manage services" on public.services for all to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin')
 with check((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "public read hours" on public.business_hours for select to anon,authenticated using(true);
create policy "staff manage hours" on public.business_hours for all to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin')
 with check((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "public read blocked dates" on public.blocked_dates for select to anon,authenticated using(true);
create policy "staff manage blocks" on public.blocked_dates for all to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin')
 with check((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff read appointments" on public.appointments for select to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff update appointments" on public.appointments for update to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin')
 with check((select auth.jwt()->'app_metadata'->>'role')='barber_admin');
create policy "staff read payments" on public.payments for select to authenticated
 using((select auth.jwt()->'app_metadata'->>'role')='barber_admin');

grant select on public.services,public.business_hours,public.blocked_dates to anon,authenticated;
grant insert,update,delete on public.services,public.business_hours,public.blocked_dates to authenticated;
grant select,update on public.appointments to authenticated;
grant select on public.payments to authenticated;

insert into public.services(name,price,duration_minutes) values
('Corte masculino',35,30),('Corte degradê',40,40),('Corte social',35,30),('Corte infantil',30,30),
('Corte na máquina',25,20),('Barba tradicional',25,25),('Barba desenhada',30,30),
('Sobrancelha masculina',12,10),('Hidratação capilar',35,30),('Corte + barba',55,55)
on conflict do nothing;
insert into public.business_hours(weekday,is_open,opens_at,closes_at) values
(0,false,null,null),(1,true,'09:00','19:00'),(2,true,'09:00','19:00'),(3,true,'09:00','19:00'),
(4,true,'09:00','19:00'),(5,true,'09:00','19:00'),(6,true,'09:00','17:00')
on conflict(weekday) do nothing;

create or replace function public.get_available_slots(p_date date,p_duration int)
returns table(slot text) language sql stable security invoker set search_path=public as $$
 with cfg as (select * from business_hours where weekday=extract(dow from p_date)::int and is_open),
 candidates as (
  select generate_series((p_date+cfg.opens_at)::timestamp,
   (p_date+cfg.closes_at-p_duration*interval '1 minute')::timestamp,interval '15 minutes')::time t,cfg.* from cfg
 )
 select to_char(c.t,'HH24:MI') from candidates c where p_date>=current_date
 and not exists(select 1 from blocked_dates b where b.blocked_date=p_date)
 and (c.break_start is null or c.break_end is null or not(c.t<c.break_end and c.t+p_duration*interval '1 minute'>c.break_start))
 and not exists(select 1 from appointments a where a.booking_date=p_date and a.status<>'cancelled'
 and c.t<a.end_time and c.t+p_duration*interval '1 minute'>a.start_time) order by c.t
$$;
grant execute on function public.get_available_slots(date,int) to anon,authenticated;

create or replace function public.create_booking(p_service_id uuid,p_name text,p_phone text,p_date date,p_start time)
returns appointments language plpgsql security definer set search_path=public as $$
declare s services; cfg business_hours; v appointments; v_end time;
begin
 select * into s from services where id=p_service_id and active;
 if not found then raise exception 'Serviço indisponível'; end if;
 if p_date<current_date then raise exception 'Data inválida'; end if;
 select * into cfg from business_hours where weekday=extract(dow from p_date)::int and is_open;
 if not found or p_start<cfg.opens_at or (p_start+s.duration_minutes*interval '1 minute')::time>cfg.closes_at then raise exception 'Fora do expediente'; end if;
 if exists(select 1 from blocked_dates where blocked_date=p_date) then raise exception 'Data bloqueada'; end if;
 if cfg.break_start is not null and p_start<cfg.break_end and (p_start+s.duration_minutes*interval '1 minute')::time>cfg.break_start then raise exception 'Horário de intervalo'; end if;
 perform pg_advisory_xact_lock(hashtext(p_date::text));
 if exists(select 1 from appointments a where a.booking_date=p_date and a.status<>'cancelled'
 and p_start<a.end_time and (p_start+s.duration_minutes*interval '1 minute')::time>a.start_time) then raise exception 'Horário acabou de ser reservado'; end if;
 insert into appointments(service_id,customer_name,customer_phone,booking_date,start_time,end_time,total_amount,deposit_amount,remaining_amount)
 values(s.id,trim(p_name),trim(p_phone),p_date,p_start,(p_start+s.duration_minutes*interval '1 minute')::time,
 s.price,round(s.price*0.5,2),s.price-round(s.price*0.5,2)) returning * into v;
 return v;
end $$;
revoke all on function public.create_booking(uuid,text,text,date,time) from public,anon,authenticated;
grant execute on function public.create_booking(uuid,text,text,date,time) to service_role;

create or replace function public.lookup_booking(p_phone text,p_code text)
returns table(booking_code text,booking_date date,start_time time,total_amount numeric,deposit_amount numeric,
 remaining_amount numeric,status text,payment_status text)
language sql security definer set search_path=public as $$
 select a.booking_code,a.booking_date,a.start_time,a.total_amount,a.deposit_amount,a.remaining_amount,a.status,a.payment_status
 from appointments a where regexp_replace(a.customer_phone,'\D','','g')=regexp_replace(p_phone,'\D','','g')
 and a.booking_code=upper(p_code) limit 1
$$;
revoke all on function public.lookup_booking(text,text) from public,anon,authenticated;
grant execute on function public.lookup_booking(text,text) to service_role;

do $$ begin
 alter publication supabase_realtime add table public.services;
exception when duplicate_object then null; when others then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.appointments;
exception when duplicate_object then null; when others then null; end $$;
