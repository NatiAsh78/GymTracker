# GymTracker — December 2026 A/B

The `2026-12-ab` program adds calf raises first in A and revises the five leg/back exercises in B. The October rows, function and workout history remain intact. New codes distinguish prescription versions and dumbbell RDL from barbell RDL. Upper-body exercises and arms continue using their matching October records.

Leg exercises target RIR 3–4. Three consecutive performances at the top of the range, at the same load, with RIR ≥3, all prescribed sets are required before increasing load. Unknown RIR interrupts this sequence. Upper-body progression remains unchanged.

Symptom reporting is optional and informational. Headache, nausea, dizziness or unusual fatigue display a recommendation to seek medical evaluation, without locking the app or requiring medical clearance. A symptomatic performance does not count toward the three successful leg performances, but older reports never impose an indefinite progression lock. Historical report rows and obsolete local flags are not consulted for recommendations.

## Deployment

Apply `supabase/upgrade_ab_2026_12.sql` to the existing `gym` schema before publishing the site. It adds versioned exercise rows, two session columns, an authenticated symptom-report function and a new atomic workout-save function. The October save function is retained for importing older records. RIR may be null in historical imports; ordinary workout entry still requires RIR.

The existing single-profile access model is retained. The new safety table has RLS and grants authenticated clients SELECT/INSERT only. It has no client update/delete policy. Private workout imports, database backups and personal symptom reports must stay outside this public repository.

The website is published from the existing GitHub Pages `main` branch. Roll back the website with a revert commit if needed; keep the additive database migration and symptom reports so all historical versions remain readable. Do not re-run the October seed to replace December rows.

## Validation

Run `node tests/program.test.cjs` and `node tests/storage.test.cjs`. Database integration checks use an explicit transaction followed by ROLLBACK; no test workout should remain in production. Keep source and database snapshots before applying updates.
