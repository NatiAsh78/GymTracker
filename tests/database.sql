-- Run in a single connection. Every test record rolls back.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
do $$
declare
 payload jsonb := '{"date":"2099-01-01","programVersion":"2026-12-ab","workoutType":"B","clientRequestId":"22222222-2222-4222-8222-222222222222","bodyWeight":null,"bodyFat":null,"rating":null,"note":"rolled-back integration test","skippedCodes":[],"symptoms":[],"symptomsReviewed":false,"exercises":[{"exerciseId":"ab12_rdl","weight":25,"reps":12,"rir":null}]}';
 first_id text; retry_id text; rejected boolean; old_id text;
begin
 first_id:=gym.save_ab_workout_v2(payload);
 retry_id:=gym.save_ab_workout_v2(payload);
 if first_id<>retry_id then raise exception 'Retry created duplicate'; end if;
 if (select count(*) from gym.exercise_logs where workout_session_id=first_id::bigint)<>1 then raise exception 'Unexpected log count'; end if;
 if (select rir from gym.exercise_logs where workout_session_id=first_id::bigint) is not null then raise exception 'RIR was invented'; end if;
 if (select weight from gym.exercise_logs where workout_session_id=first_id::bigint)<>25 then raise exception 'Per-dumbbell weight changed'; end if;
 rejected:=false;
 begin perform gym.save_ab_workout_v2(payload||'{"note":"changed"}'); exception when others then rejected:=true; end;
 if not rejected then raise exception 'Changed retry accepted'; end if;
 rejected:=false;
 begin perform gym.save_ab_workout_v2(jsonb_set(payload,'{exercises,0,rir}','-1')); exception when others then rejected:=true; end;
 if not rejected then raise exception 'Invalid RIR accepted'; end if;
 rejected:=false;
 begin perform gym.save_ab_workout_v2(jsonb_set(payload,'{exercises,0,exerciseId}','"ab12_bench_press"')); exception when others then rejected:=true; end;
 if not rejected then raise exception 'Wrong workout accepted'; end if;
 rejected:=false;
 begin perform gym.save_ab_workout_v2(payload||'{"symptoms":["unknown"]}'); exception when others then rejected:=true; end;
 if not rejected then raise exception 'Unknown symptom accepted'; end if;
 rejected:=false;
 begin perform gym.save_ab_workout_v2(jsonb_set(payload,'{exercises}',(payload->'exercises')||(payload->'exercises'))); exception when others then rejected:=true; end;
 if not rejected then raise exception 'Duplicate exercise accepted'; end if;
 perform gym.report_gym_symptoms('33333333-3333-4333-8333-333333333333',array['headache']);
 perform gym.report_gym_symptoms('33333333-3333-4333-8333-333333333333',array['headache']);
 if (select count(*) from gym.progression_holds where client_request_id='33333333-3333-4333-8333-333333333333')<>1 then raise exception 'Symptom retry failed'; end if;
 retry_id:=gym.save_ab_workout_v2(payload||'{"clientRequestId":"44444444-4444-4444-8444-444444444444","symptoms":["dizziness"],"symptomsReviewed":true}');
 delete from gym.exercise_logs where workout_session_id=retry_id::bigint;
 delete from gym.workout_sessions where id=retry_id::bigint;
 if not exists(select 1 from gym.progression_holds where client_request_id='44444444-4444-4444-8444-444444444444') then raise exception 'Deleting workout cleared hold'; end if;
 perform gym.save_ab_workout_v2(payload||'{"clientRequestId":"55555555-5555-4555-8555-555555555555","symptomsReviewed":true}');
 if not exists(select 1 from gym.progression_holds where client_request_id='44444444-4444-4444-8444-444444444444') then raise exception 'Good workout cleared hold'; end if;
 old_id:=gym.save_ab_workout('{"date":"2099-01-01","programVersion":"2026-10-ab","workoutType":"B","clientRequestId":"66666666-6666-4666-8666-666666666666","skippedCodes":[],"exercises":[{"exerciseId":"ab_rdl","weight":50,"reps":12,"rir":2}]}');
 if old_id is null then raise exception 'October RPC broken'; end if;
 if has_table_privilege('authenticated','gym.progression_holds','DELETE') or has_table_privilege('authenticated','gym.progression_holds','UPDATE') then raise exception 'Client can clear holds'; end if;
 if has_function_privilege('anon','gym.save_ab_workout_v2(jsonb)','EXECUTE') or has_function_privilege('anon','gym.report_gym_symptoms(uuid,text[])','EXECUTE') then raise exception 'Anonymous RPC access'; end if;
end;
$$;
rollback;
select 'Database checks passed; all test records rolled back.' as result;
