const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path');
const c=vm.createContext({console:{info:console.info,warn:()=>{},error:console.error},Date});
for(const file of ['data.js','program.js','history.js','plan-storage.js'])vm.runInContext(fs.readFileSync(path.join(__dirname,'../js',file),'utf8'),c);
vm.runInContext(`
let historyWarning='',progressionSafety={loaded:true,blocked:false};
const modern={clientRequestId:'stable',programVersion:PROGRAM_VERSION,workoutType:'B',date:'2026-12-07',symptoms:[],symptomsReviewed:false,exercises:[{exerciseId:'ab12_rdl',weight:25,reps:12,rir:null}]};
const calls=[];
const supabaseClient={rpc:async(name,args)=>{calls.push({name,args});return {data:'123',error:null};}};
loadHistoryFromSupabase=async()=>{throw Error('simulated refresh failure');};
globalThis.check=async()=>{
 await saveSession(modern);await saveSession(modern);
 const count=historyCache.length;
 await saveSession({...modern,clientRequestId:'old',programVersion:PREVIOUS_PROGRAM_VERSION,exercises:[{exerciseId:'ab_rdl',weight:50,reps:12,rir:2}]});
 await saveSession({...modern,clientRequestId:'symptom',symptoms:['dizziness'],symptomsReviewed:true});
 const held=progressionSafety.blocked;
 await saveSession({...modern,clientRequestId:'well',symptoms:[],symptomsReviewed:true});
 const stillHeld=progressionSafety.blocked;
 supabaseClient.rpc=async()=>({error:{code:'offline'}});
 let rejected=false;try{await saveSession({...modern,clientRequestId:'failed'});}catch(e){rejected=e.code==='offline';}
 const transformed=transformSession({program_version:PROGRAM_VERSION,symptoms:['headache'],symptoms_reviewed:true,exercise_logs:[{weight:25,reps:12,rir:null,rpe:null,prescribed_sets:2,exercises:{code:'ab12_rdl'}}]});
 return {count,calls,held,stillHeld,rejected,transformed,distinct:sessionFingerprint(modern)!==sessionFingerprint({...modern,symptoms:['nausea']})};
};`,c);
(async()=>{const r=await c.check();assert.equal(r.count,1);assert.equal(r.calls[0].name,'save_ab_workout_v2');assert.equal(r.calls[1].args.payload.clientRequestId,'stable');assert.equal(r.calls[2].name,'save_ab_workout');assert.equal(r.calls[0].args.payload.exercises[0].rir,null);assert.equal(r.transformed.exercises[0].rir,null);assert.equal(r.transformed.exercises[0].sets,2);assert.equal(r.transformed.symptomsReviewed,true);assert.ok(!r.held&&!r.stillHeld&&r.rejected&&r.distinct);console.info('Storage checks passed: version routing, stable retries, nullable RIR, symptom retention, rejected saves and refresh fallback.');})().catch(e=>{console.error(e);process.exitCode=1;});
