-- December prescriptions are new rows. The October program, RPC and logs remain intact.
alter table gym.workout_sessions add column if not exists symptoms text[] not null default '{}';
alter table gym.workout_sessions add column if not exists symptoms_reviewed boolean not null default false;
create table if not exists gym.progression_holds (
 client_request_id uuid primary key,
 symptoms text[] not null check(cardinality(symptoms)>0 and symptoms <@ array['headache','nausea','dizziness','unusual_fatigue']::text[] and array_position(symptoms,null) is null),
 source text not null default 'workout',
 reported_by uuid default auth.uid(),
 created_at timestamptz not null default now()
);
alter table gym.progression_holds enable row level security;
revoke all on gym.progression_holds from public,anon,authenticated;
grant select,insert on gym.progression_holds to authenticated;
create policy "Read persistent safety holds" on gym.progression_holds for select to authenticated using(true);
create policy "Report symptoms only" on gym.progression_holds for insert to authenticated with check(reported_by=(select auth.uid()) and source in ('workout','symptom-report'));
comment on table gym.progression_holds is 'Persistent safety holds for this single-profile app. No client UPDATE or DELETE: symptom-free workouts never clear a hold. Medical review and an explicit separately authorized admin action are required to release it.';
insert into gym.exercises(code,name,name_he,muscle_group,weight_label,reps_label,no_weight,increment_kg,display_order,is_active,program_version,workout_type,prescribed_sets,rep_min,rep_max,unilateral,allow_zero) values
('ab12_calf_raise','Leg Press Calf Raise','עליות תאומים במכונת לחיצת רגליים','calves','ק״ג','חזרות',false,5,1,true,'2026-12-ab','A',2,8,12,false,false),
('ab12_bench_press','Bench Press','לחיצת חזה במוט בשכיבה','chest','ק״ג','חזרות',false,2.5,2,true,'2026-12-ab','A',3,8,12,false,false),
('ab12_pec_deck','Pec Deck','פרפר במכונה','chest','ק״ג','חזרות',false,2.5,3,true,'2026-12-ab','A',2,10,15,false,false),
('ab12_lat_pulldown','Wide Grip Lat Pulldown','משיכת פולי עליון באחיזה רחבה','back','ק״ג','חזרות',false,2.5,4,true,'2026-12-ab','A',3,8,12,false,false),
('ab12_cable_row','Unilateral Cable Row','חתירה ביד אחת בכבל','back','ק״ג','חזרות',false,2.5,5,true,'2026-12-ab','A',2,10,15,true,false),
('ab12_shoulder_press','Midposition Seated Dumbbell Shoulder Press','לחיצת כתפיים בדאמבלים בישיבה במנח ביניים','shoulders','ק״ג לכל דאמבל','חזרות',false,2.5,6,true,'2026-12-ab','A',3,6,10,false,false),
('ab12_lateral_raise','Seated Machine Lateral Raise','הרחקת כתפיים במכונה בישיבה','shoulders','ק״ג','חזרות',false,2.5,7,true,'2026-12-ab','A',2,10,15,false,false),
('ab12_ab_crunch','Abdominal Crunch Machine','כפיפות בטן במכונה','core','ק״ג','חזרות',false,2.5,8,true,'2026-12-ab','A',3,10,15,false,true),
('ab12_biceps_curl','Seated Dumbbell Biceps Curl','כפיפות מרפקים עם דאמבלים בישיבה','biceps','ק״ג לכל דאמבל','חזרות',false,2.5,9,true,'2026-12-ab','B',2,8,12,false,false),
('ab12_triceps_extension','Cable Triceps Extension','פשיטת מרפקים בכבל עם מוט','triceps','ק״ג','חזרות',false,2.5,10,true,'2026-12-ab','B',2,8,12,false,false),
('ab12_leg_curl','Seated Leg Curl','כפיפת ברכיים במכונה בישיבה','posterior','ק״ג','חזרות',false,5,11,true,'2026-12-ab','B',2,10,15,false,false),
('ab12_leg_extension','Leg Extension','פשיטות ברכיים במכונה','quads','ק״ג','חזרות',false,5,12,true,'2026-12-ab','B',2,10,15,false,false),
('ab12_leg_press','Lying Leg Press','לחיצת רגליים במכונה בשכיבה','quads','ק״ג','חזרות',false,5,13,true,'2026-12-ab','B',2,8,12,false,false),
('ab12_rdl','Dumbbell Romanian Deadlift','דדליפט רומני בדאמבלים','posterior','ק״ג לכל דאמבל','חזרות',false,2.5,14,true,'2026-12-ab','B',2,8,12,false,false),
('ab12_back_extension','Roman Chair Back Extension','פשיטות גב בכיסא רומי','lower_back','ק״ג נוספים','חזרות',false,2.5,15,true,'2026-12-ab','B',2,12,15,false,true)
on conflict(code) do nothing;
CREATE OR REPLACE FUNCTION gym.save_ab_workout_v2(payload jsonb)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'gym', 'pg_temp'
AS $function$
declare
 saved gym.workout_sessions%rowtype;
 exercise gym.exercises%rowtype;
 item jsonb;
 request_id uuid;
 seen text[] := '{}';
 skipped text[] := '{}';
 weight_value numeric;
 reps_value numeric;
 rir_value numeric;
 symptoms_value text[];
 symptoms_reviewed_value boolean;
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if payload->>'programVersion' is distinct from '2026-12-ab' or coalesce(payload->>'workoutType','') not in ('A','B') then raise exception 'Invalid program'; end if;
 if jsonb_typeof(payload->'symptoms') is distinct from 'array' then raise exception 'Symptoms array required'; end if;
 select coalesce(array_agg(value),'{}'::text[]) into symptoms_value from jsonb_array_elements_text(payload->'symptoms');
 if not symptoms_value <@ array['headache','nausea','dizziness','unusual_fatigue']::text[] or array_position(symptoms_value,null) is not null then raise exception 'Invalid symptom'; end if;
 if jsonb_typeof(payload->'symptomsReviewed') is distinct from 'boolean' then raise exception 'Symptoms review boolean required'; end if;
 symptoms_reviewed_value := (payload->>'symptomsReviewed')::boolean;
 if cardinality(symptoms_value)>0 and not symptoms_reviewed_value then raise exception 'Symptoms must be marked reviewed'; end if;
 request_id := (payload->>'clientRequestId')::uuid;
 if request_id is null then raise exception 'Request identifier required'; end if;
 if coalesce(payload->>'date','') !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'Invalid date'; end if;
 perform (payload->>'date')::date;
 if jsonb_typeof(payload->'exercises') is distinct from 'array' then raise exception 'Exercise array required'; end if;
 if jsonb_array_length(payload->'exercises') < 1 then raise exception 'At least one completed exercise required'; end if;
 if jsonb_typeof(payload->'skippedCodes') is distinct from 'array' then raise exception 'Skipped array required'; end if;
 if payload->>'bodyWeight' is not null and (payload->>'bodyWeight')::numeric <= 0 then raise exception 'Invalid body weight'; end if;
 if payload->>'bodyFat' is not null and (payload->>'bodyFat')::numeric not between 0 and 70 then raise exception 'Invalid body fat'; end if;
 if payload->>'rating' is not null and ((payload->>'rating')::numeric not between 1 and 5 or (payload->>'rating')::numeric <> trunc((payload->>'rating')::numeric)) then raise exception 'Invalid rating'; end if;

 for item in select value from jsonb_array_elements(payload->'exercises') loop
   select * into exercise from gym.exercises where code=item->>'exerciseId' and program_version='2026-12-ab' and workout_type=payload->>'workoutType';
   if not found then raise exception 'Exercise does not belong to selected workout'; end if;
   if exercise.code=any(seen) then raise exception 'Duplicate exercise'; end if;
   seen := array_append(seen,exercise.code);
   weight_value := (item->>'weight')::numeric;
   reps_value := (item->>'reps')::numeric;
   rir_value := (item->>'rir')::numeric;
   if weight_value is null or weight_value < 0 or weight_value::text in ('NaN','Infinity','-Infinity') or (weight_value=0 and not exercise.allow_zero) then raise exception 'Invalid weight'; end if;
   if reps_value is null or reps_value < 1 or reps_value <> trunc(reps_value) or reps_value::text in ('NaN','Infinity','-Infinity') then raise exception 'Invalid repetitions'; end if;
   if rir_value is not null and (rir_value < 0 or rir_value <> trunc(rir_value) or rir_value::text in ('NaN','Infinity','-Infinity')) then raise exception 'Invalid RIR'; end if;
 end loop;
 for item in select value from jsonb_array_elements(payload->'skippedCodes') loop
   if jsonb_typeof(item) is distinct from 'string' then raise exception 'Invalid skipped code'; end if;
   select * into exercise from gym.exercises where code=item#>>'{}' and program_version='2026-12-ab' and workout_type=payload->>'workoutType';
   if not found or exercise.code=any(seen) or exercise.code=any(skipped) then raise exception 'Invalid skipped exercise'; end if;
   skipped := array_append(skipped,exercise.code);
 end loop;

 if cardinality(symptoms_value)>0 then
   insert into gym.progression_holds(client_request_id,symptoms,source) values(request_id,symptoms_value,'workout') on conflict do nothing;
 end if;
 -- One database transaction: any log failure rolls back the session too.
 -- A stable request ID makes retries safe, even when a response is lost.
 insert into gym.workout_sessions(workout_date,body_weight,body_fat,notes,rating,program_version,workout_type,client_request_id,skipped_codes,request_payload,symptoms,symptoms_reviewed)
 values((payload->>'date')::date,(payload->>'bodyWeight')::numeric,(payload->>'bodyFat')::numeric,nullif(payload->>'note',''),(payload->>'rating')::integer,'2026-12-ab',payload->>'workoutType',request_id,payload->'skippedCodes',payload,symptoms_value,symptoms_reviewed_value)
 on conflict(client_request_id) do nothing returning * into saved;
 if not found then
   select * into saved from gym.workout_sessions where client_request_id=request_id;
   if saved.request_payload is distinct from payload then raise exception 'Request already saved with different values. Reload history before continuing.'; end if;
   return saved.id::text;
 end if;
 for item in select value from jsonb_array_elements(payload->'exercises') loop
   select * into exercise from gym.exercises where code=item->>'exerciseId' and program_version='2026-12-ab';
   insert into gym.exercise_logs(workout_session_id,exercise_id,weight,reps,rpe,rir,prescribed_sets,rep_min,rep_max,unilateral,recommendation)
   values(saved.id,exercise.id,(item->>'weight')::numeric,(item->>'reps')::integer,null,(item->>'rir')::integer,exercise.prescribed_sets,exercise.rep_min,exercise.rep_max,exercise.unilateral,null);
 end loop;
 return saved.id::text;
end;
$function$
;
revoke all on function gym.save_ab_workout_v2(jsonb) from public,anon;
grant execute on function gym.save_ab_workout_v2(jsonb) to authenticated;
create or replace function gym.report_gym_symptoms(request_id uuid,reported_symptoms text[]) returns void
language plpgsql security invoker set search_path=gym,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Authentication required'; end if;
 if request_id is null or reported_symptoms is null or cardinality(reported_symptoms)<1 or not reported_symptoms <@ array['headache','nausea','dizziness','unusual_fatigue']::text[] or array_position(reported_symptoms,null) is not null then raise exception 'Invalid symptom report'; end if;
 insert into gym.progression_holds(client_request_id,symptoms,source) values(request_id,reported_symptoms,'symptom-report') on conflict do nothing;
end;
$$;
revoke all on function gym.report_gym_symptoms(uuid,text[]) from public,anon;
grant execute on function gym.report_gym_symptoms(uuid,text[]) to authenticated;
notify pgrst,'reload schema';
