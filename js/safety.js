// A hold lives independently of workout history, so deleting a workout cannot clear it.
let progressionSafety={loaded:false,blocked:true};
async function loadProgressionSafety() {
  progressionSafety={loaded:false,blocked:true};
  const {data,error}=await supabaseClient.from('progression_holds').select('client_request_id').limit(1);
  if(error)throw error;
  progressionSafety={loaded:true,blocked:data.length>0};
}
function workoutSafety() {
  return {...progressionSafety,symptoms:draft?.symptoms||[]};
}
function renderSafetyCheck() {
  return `<div class="top-card safety-check"><h2>תחושה כללית ותסמינים</h2><p>סמן תסמינים שהופיעו במהלך האימון או אחריו. הדיווח נשמר גם אם לא הושלם האימון.</p><div class="symptom-options">${Object.entries(SYMPTOMS).map(([code,label])=>`<label><input type="checkbox" data-symptom="${code}" ${draft.symptoms?.includes(code)?'checked':''}> ${label}</label>`).join('')}<label><input type="checkbox" id="noSymptoms" ${draft.symptomsReviewed&&!draft.symptoms?.length?'checked':''}> לא היו תסמינים אלה</label></div><button class="btn btn-secondary" id="reportSymptoms">שמור דיווח תסמינים כעת</button><p class="info-note">דיווח ללא תסמינים אינו מסיר חסימה רפואית קיימת.</p><p id="safetyStatus" role="status" aria-live="polite"></p></div>`;
}
function bindSafetyCheck() {
  document.querySelectorAll('[data-symptom]').forEach(input=>input.addEventListener('change',()=>{
    const selected=new Set(draft.symptoms||[]);
    input.checked?selected.add(input.dataset.symptom):selected.delete(input.dataset.symptom);
    draft.symptoms=[...selected];draft.symptomsReviewed=selected.size>0;
    persistDraft();
    if(selected.size){
      draft.symptomRequestId=crypto.randomUUID();persistDraft();
      progressionSafety.blocked=true;
      try{localStorage.setItem(`${draftKey}:symptom-hold`,'true');}catch(error){console.warn('Local symptom hold could not be saved',error);}
    }
    renderWorkout();
    if(selected.size)reportDraftSymptoms();
  }));
  document.getElementById('noSymptoms').addEventListener('change',event=>{
    draft.symptoms=[];draft.symptomsReviewed=event.target.checked;persistDraft();renderWorkout();
  });
  document.getElementById('reportSymptoms').addEventListener('click',reportDraftSymptoms);
}
async function reportDraftSymptoms() {
  const status=document.getElementById('safetyStatus');
  if(!draft.symptoms?.length){status.textContent='סמן את התסמינים שברצונך לדווח.';return;}
  const button=document.getElementById('reportSymptoms');button.disabled=true;
  try {
    // A stable separate ID permits a symptom report before any workout is saved.
    draft.symptomRequestId ||= crypto.randomUUID();persistDraft();
    const {error}=await supabaseClient.rpc('report_gym_symptoms',{request_id:draft.symptomRequestId,reported_symptoms:draft.symptoms});
    if(error)throw error;
    progressionSafety={loaded:true,blocked:true};renderWorkout();
    const currentStatus=document.getElementById('safetyStatus');
    if(currentStatus)currentStatus.textContent='התסמינים נשמרו בענן. '+MEDICAL_REVIEW_MESSAGE;
  }catch(error){console.error('Symptom report failed',error);status.textContent='הדיווח טרם אושר בענן. הוא נשמר בטיוטה וההתקדמות חסומה במכשיר זה. נסה שוב.';}
  finally{if(button.isConnected)button.disabled=false;}
}
