-- ONLY the hosted fictional demo. This script does not apply to hospital databases.
-- Expected seed and assigned doctor must both match. Never put this in migrations.
do $$
begin
  if not exists (select 1 from public.patients where uhid='DEMO-0001')
    or exists (select 1 from public.patients where uhid not like 'DEMO-%' or uhid is null)
    or not exists (select 1 from public.compounders c join public.users u on c.id=u.id
      join public.users d on d.id=c.assigned_doctor_id
      where lower(u.email)='compounder_doc-321985@staff.clinic.local' and d.email='doc-321985@staff.clinic.local')
    or not exists (select 1 from public.users where role='admin' and email in ('admin@gmail.com','admin@demo.clinic.local'))
    then raise exception 'Unexpected database. Demo setup cancelled.'; end if;
end $$;

with roster as (
  select l.id, u.email, row_number() over(order by l.id)-1 as n
  from public.legacy_doctors l join public.users u on u.id=l.user_id where u.role='doctor'
)
update public.legacy_doctors l set
  name=case when r.email='doc-321985@staff.clinic.local' then 'Dr. Farhana Rahman'
    else 'Dr. '||(array['Nadia','Adnan','Zarin','Sami','Nabila','Rafi','Anika','Arman','Maliha','Tanvir','Nusrat','Asif','Sumaiya','Shuvo','Tania','Raihan'])[1+r.n%16]
       ||' '||(array['Azad','Kabir','Karim','Hasan','Islam','Amin','Haque','Mahmud','Anwar','Sarker','Khan','Hossain','Alam','Chowdhury','Ahmed','Hossain'])[1+(r.n/16)%16] end,
  image_url='/assets/img/doctors/'||case when r.email='doc-321985@staff.clinic.local' or r.n%2=0 then 'female' else 'male' end||'-'||(1+r.n%5)||'.svg',
  profile_url='/doctors/'||l.id,hospital='Oushodh Demo Hospital',social_links='{}',designation='Consultant'
from roster r where r.id=l.id;
update public.users u set full_name=l.name,avatar_url=l.image_url,phone=null,address=null
  from public.legacy_doctors l where u.id=l.user_id;
update public.doctors d set avatar_url=l.image_url from public.legacy_doctors l where d.id=l.user_id;
update public.users set full_name='Demo assistant '||split_part(split_part(email,'-',2),'@',1),
  avatar_url=null,phone=null,address=null where role='compounder' and lower(email) like 'compounder_doc-%@staff.clinic.local';
update public.users set full_name='Demo administrator',email='admin@demo.clinic.local'
  where role='admin' and email='admin@gmail.com';

-- Historical auth records use an unrelated provider domain. Align IDs and emails.
update auth.users a set aud='authenticated',role='authenticated',email=lower(u.email),raw_user_meta_data=jsonb_build_object('full_name',u.full_name),
  confirmation_token='',recovery_token='',email_change='',email_change_token_new='',email_change_token_current='',
  reauthentication_token='',updated_at=now()
  from public.users u where u.id=a.id and (u.email like '%@staff.clinic.local' or u.email='admin@demo.clinic.local');
update auth.identities i set identity_data=jsonb_build_object('sub',a.id::text,'email',a.email,'email_verified',true)
  from auth.users a where a.id=i.user_id and i.provider='email' and (a.email like '%@staff.clinic.local' or a.email='admin@demo.clinic.local');
-- Public throwaway credentials only for the three intentionally shared demo roles.
update auth.users set encrypted_password=extensions.crypt('Oushodh-Demo-Only!',extensions.gen_salt('bf',10))
  where email in ('admin@demo.clinic.local','doc-321985@staff.clinic.local','compounder_doc-321985@staff.clinic.local');
