const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path');
const c=vm.createContext({console,Date});
vm.runInContext(fs.readFileSync(path.join(__dirname,'../js/program.js'),'utf8'),c);
vm.runInContext(`
const ex=planExercise('ab12_leg_press'),upper=planExercise('ab12_bench_press');
const row=(rir=3,weight=120,reps=12,date='2026-12-08',extra={})=>({id:date,programVersion:PROGRAM_VERSION,date,symptoms:[],symptomsReviewed:true,exercises:[{exerciseId:ex.id,weight,reps,rir,sets:2}],...extra});
const three=[row(3,120,12,'2026-12-08'),row(4,120,12,'2026-12-06'),row(3,120,12,'2026-12-04')];
const oldUpper=(rir,date)=>({programVersion:PREVIOUS_PROGRAM_VERSION,date,exercises:[{exerciseId:'ab_bench_press',weight:55,reps:12,rir}]});
globalThis.result={
 version:PROGRAM_VERSION,counts:['A','B'].map(t=>planExercises(t).length),totals:['A','B'].map(t=>planExercises(t).reduce((n,e)=>n+e.sets,0)),
 first:planExercises('A')[0],bulgarian:PROGRAM.some(e=>e.id.includes('bulgarian')),
 legs:PROGRAM.filter(e=>e.leg).map(e=>[e.id,e.startWeight,e.sets,e.min,e.max,e.weightLabel]),
 firstGoal:nextGoal(ex,[]),two:nextGoal(ex,three.slice(0,2)),three:nextGoal(ex,three),
 low:nextGoal(ex,[row(2)]),minimum:nextGoal(ex,[row(1,120,8)]),unknown:nextGoal(ex,[row(null),...three.slice(1)]),
 tinyWeight:nextGoal(ex,[row(0,1,8)]),
 interrupted:nextGoal(ex,[three[0],row(2,120,12,'2026-12-06'),three[2]]),
 changed:nextGoal(ex,[three[0],row(3,115,12,'2026-12-06'),three[2]]),
 unreviewed:nextGoal(ex,[three[0],row(3,120,12,'2026-12-06',{symptomsReviewed:false}),three[2]]),
 wrongSets:nextGoal(ex,[three[0],{...three[1],exercises:[{...three[1].exercises[0],sets:1}]},three[2]]),
 symptom:nextGoal(ex,[...three,row(3,120,12,'2026-12-01',{symptoms:['headache']})]),
 recentSymptom:nextGoal(ex,[row(3,120,12,'2026-12-08',{symptoms:['headache']}),...three.slice(1)]),
 held:nextGoal(ex,three,undefined,{loaded:true,blocked:true}),failedSafety:nextGoal(ex,three,undefined,{loaded:false,blocked:false}),
 currentSymptom:nextGoal(upper,[],undefined,{loaded:true,blocked:false,symptoms:['nausea']}),
 future:nextGoal(ex,three,'2026-12-03'),oldLower:nextGoal(ex,[{...row(),programVersion:PREVIOUS_PROGRAM_VERSION,exercises:[{exerciseId:'ab_leg_press',weight:130,reps:12,rir:2}]}]),
 upper:nextGoal(upper,[oldUpper(2,'2026-12-03'),oldUpper(2,'2026-11-16')]),
 oldUpperSingle:nextGoal(upper,[oldUpper(2,'2026-12-03')]),
 unknownAfterSuccess:nextGoal(ex,[row(null,120,12,'2026-12-09'),...three],'2026-12-09'),
 invalid:entryError(ex,{weight:120,reps:12,rir:''}),nullRir:entryError(ex,{weight:120,reps:12,rir:null}),zeroRir:entryError(ex,{weight:120,reps:12,rir:0})
};`,c);
const r=c.result;
assert.equal(r.version,'2026-12-ab');assert.deepEqual(Array.from(r.counts),[8,7]);assert.deepEqual(Array.from(r.totals),[20,14]);
assert.equal(r.first.id,'ab12_calf_raise');assert.equal(r.bulgarian,false);
assert.deepEqual(JSON.parse(JSON.stringify(r.legs.map(e=>e.slice(0,5)))),[
 ['ab12_calf_raise',50,2,8,12],['ab12_leg_curl',50,2,10,15],['ab12_leg_extension',42.5,2,10,15],['ab12_leg_press',120,2,8,12],['ab12_rdl',25,2,8,12],['ab12_back_extension',20,2,12,15]
]);
assert.match(r.legs.find(e=>e[0]==='ab12_rdl')[5],/לכל דאמבל/);
assert.equal(r.firstGoal.weight,120);assert.equal(r.two.weight,120);assert.equal(r.three.weight,125);assert.equal(r.three.reps,8);
assert.equal(r.low.weight,120);assert.equal(r.low.reps,11);assert.equal(r.minimum.weight,115);
assert.equal(r.tinyWeight.weight,1);
for(const key of ['unknown','interrupted','changed','wrongSets','unknownAfterSuccess','recentSymptom'])assert.equal(r[key].weight,120,key);
for(const key of ['symptom','held','failedSafety','unreviewed'])assert.equal(r[key].weight,125,key);
for(const key of ['symptom','held','failedSafety','currentSymptom'])assert.notEqual(r[key].blocked,true,key);
assert.equal(r.future.weight,120);assert.equal(r.oldLower.weight,120);
assert.equal(r.upper.weight,57.5);assert.equal(r.oldUpperSingle.weight,55);
assert.ok(r.invalid);assert.equal(r.nullRir,'');assert.equal(r.zeroRir,'');
console.info('Program checks passed: exact A/B, version continuity, three successes, unknown RIR, no persistent medical gate and load resets.');
