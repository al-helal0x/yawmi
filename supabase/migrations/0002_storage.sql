-- 0002_storage: حاوية خاصة لتسجيلات اليوميات الصوتية، والوصول للمالك فقط.
-- المسار: {user_id}/{entry_id}.m4a  (أول مجلد = معرّف المستخدم)
-- قابلة لإعادة التشغيل.

insert into storage.buckets (id, name, public)
values ('journal-audio', 'journal-audio', false)
on conflict (id) do update set public = false;

drop policy if exists "journal_audio_select_own" on storage.objects;
drop policy if exists "journal_audio_insert_own" on storage.objects;
drop policy if exists "journal_audio_update_own" on storage.objects;
drop policy if exists "journal_audio_delete_own" on storage.objects;

create policy "journal_audio_select_own" on storage.objects
  for select to authenticated
  using (bucket_id = 'journal-audio' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "journal_audio_insert_own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'journal-audio' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "journal_audio_update_own" on storage.objects
  for update to authenticated
  using (bucket_id = 'journal-audio' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'journal-audio' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "journal_audio_delete_own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'journal-audio' and (storage.foldername(name))[1] = auth.uid()::text);
