-- =============================================
--  Investment Tracker — Supabase setup
--  Supabase Dashboard > SQL Editor এ পুরোটা
--  একবার paste করে Run চাপো।
-- =============================================

create table if not exists public.investments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  amount numeric not null check (amount >= 0),
  percent numeric not null default 0,
  invest_date date,
  next_repayment_date date,
  status text not null default 'ongoing' check (status in ('ongoing', 'completed')),
  created_at timestamptz not null default now()
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  investment_id uuid not null references public.investments (id) on delete cascade,
  amount numeric not null check (amount >= 0),
  pay_date date not null default current_date,
  note text,
  created_at timestamptz not null default now()
);

alter table public.investments enable row level security;
alter table public.payments enable row level security;

-- প্রত্যেক user শুধু নিজের ডাটাই দেখতে/বদলাতে পারবে
create policy "own investments" on public.investments
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "own payments" on public.payments
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- =============================================
--  আপগ্রেড (v2): reinvest %, রসিদ, Storage bucket
--  আগের সেটআপ করা থাকলেও এই অংশটুকু আবার Run
--  করা যাবে। (policy লাইনগুলোতে "already exists"
--  এরর এলে ওগুলো বাদ দিয়ে বাকিটা Run করো।)
-- =============================================

alter table public.investments add column if not exists reinvest_percent numeric;
alter table public.payments add column if not exists receipt_path text;

insert into storage.buckets (id, name, public)
values ('receipts', 'receipts', false)
on conflict (id) do nothing;

create policy "own receipts read" on storage.objects
  for select using (bucket_id = 'receipts' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "own receipts write" on storage.objects
  for insert with check (bucket_id = 'receipts' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "own receipts update" on storage.objects
  for update using (bucket_id = 'receipts' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "own receipts delete" on storage.objects
  for delete using (bucket_id = 'receipts' and auth.uid()::text = (storage.foldername(name))[1]);
