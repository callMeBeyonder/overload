# Cloud backup (personal Supabase)

Overload can store encrypted snapshots on a Supabase project you own, so your
training data survives uninstalling the app. There is no sign-in: the app is
single-user, and the snapshot is encrypted with a passphrase before it leaves
the phone. The passphrase is the recovery key.

## 1. Create the project

1. Create a project at [supabase.com](https://supabase.com) (the free tier is
   plenty for one user).
2. Open **SQL Editor** and run:

```sql
create table if not exists public.backups (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  schema_version int not null,
  payload text not null
);

alter table public.backups enable row level security;

-- The payload is AES-GCM ciphertext; the passphrase is what protects it.
-- These policies let the app's anon key upload and fetch snapshots.
create policy "personal backup read"
  on public.backups for select to anon using (true);
create policy "personal backup insert"
  on public.backups for insert to anon with check (true);
create policy "personal backup delete"
  on public.backups for delete to anon using (true);

grant select, insert, delete on public.backups to anon;

-- Progress photos: a private bucket, encrypted before upload.
insert into storage.buckets (id, name, public)
values ('overload-photos', 'overload-photos', false)
on conflict (id) do nothing;

create policy "personal photos read"
  on storage.objects for select to anon
  using (bucket_id = 'overload-photos');
create policy "personal photos insert"
  on storage.objects for insert to anon
  with check (bucket_id = 'overload-photos');
create policy "personal photos delete"
  on storage.objects for delete to anon
  using (bucket_id = 'overload-photos');
```

3. In **Project Settings → API**, copy the **Project URL** and the **anon
   public key**.

## 2. Connect the app

In this personal build the URL, anon key and passphrase are compiled in
(`lib/data/cloud_defaults.dart`, kept out of git), so there is nothing to type.
Open **Settings → Cloud backup** (or the first-run card) and use:

- **Back up now** - upload the snapshot plus any new progress photos.
- **Verify latest** - download and decrypt the newest snapshot and show what
  it contains without touching local data.
- **Restore latest** - preview the snapshot's date, schema, workout/routine/set
  counts, confirm, then replace local data.
- **Automatic backup** - Off / Daily / Weekly. It runs at app start and after
  a finished workout when the interval has elapsed.

A failed automatic backup is remembered and shown in the sheet; the next
launch retries because the last-success timestamp only moves on success.

## 3. Restore after a reinstall

1. Install Overload and open it.
2. Tap **Restore from cloud** on the first-run card, or
   **Settings → Cloud backup**.
3. Tap **Restore latest**, check the preview, and confirm.

Everything is replaced by the snapshot, so the app asks for confirmation
first. Restores from a newer app schema are refused; older ones are allowed
with a warning.

## Security notes

- Snapshots are gzipped, then encrypted on the phone with PBKDF2-SHA256
  (60,000 iterations) + AES-256-GCM. The server only ever sees ciphertext.
- Progress photos are encrypted the same way before going to the storage
  bucket.
- The anon key is public by design (it ships in the app binary). The
  passphrase is the real secret - use a long one and keep it in a password
  manager.
- The passphrase is compiled into this personal build so backups run without
  retyping it. Anyone with the APK can read it; treat the binary like the data.
- Losing the passphrase means the snapshots cannot be decrypted. There is no
  reset.
