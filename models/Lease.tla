---------------------------- MODULE Lease ----------------------------
\* A job's lease (docs/adr/0013): two runners and one job of N steps, in
\* the steps jobs/jobs.mbt takes as one transaction each; time, `job
\* resume`, and a runner stalled, resumed or killed as actions of their own.
\* jobs/sim_wbtest.mbt runs the same actions on the runtime's code and
\* prints its states in these variables.
EXTENDS Naturals

CONSTANTS N, L  \* the job's steps; a lease beaten, in moves of time left

Runners == {"r1", "r2"}
Steps == 1..N

VARIABLES
  status,  \* the job's row: "queued", "running" or "done"
  runner,  \* the runner its row names, or "none"
  lease,   \* moves of time left on its lease; 0 is past
  done,    \* each step, checkpointed
  pc,      \* each runner: "idle", "begin", "body", "finish"
  at,      \* each runner: the step it is at
  proc,    \* each runner process: "live", "stalled", "dead"
  beaten,  \* the runner holding the job beat since time last moved
  rerun,   \* each step: its body began once it was done
  quiet    \* time moved while the runner holding the job was not live

vars == <<status, runner, lease, done, pc, at, proc, beaten, rerun, quiet>>

\* What a reader sees: a running job past its lease is lost.
Seen == IF status = "running" /\ lease = 0 THEN "lost" ELSE status

Init ==
  /\ status = "queued" /\ runner = "none" /\ lease = 0
  /\ done = [s \in Steps |-> FALSE]
  /\ pc = [r \in Runners |-> "idle"]
  /\ at = [r \in Runners |-> 1]
  /\ proc = [r \in Runners |-> "live"]
  /\ beaten = FALSE
  /\ rerun = [s \in Steps |-> FALSE]
  /\ quiet = FALSE

Live(r) == proc[r] = "live"

\* claim: a queued or lost job taken, its lease set.
Claim(r) ==
  /\ Live(r) /\ pc[r] = "idle" /\ Seen \in {"queued", "lost"}
  /\ status' = "running" /\ runner' = r /\ lease' = L /\ beaten' = TRUE /\ quiet' = FALSE
  /\ pc' = [pc EXCEPT ![r] = "begin"] /\ at' = [at EXCEPT ![r] = 1]
  /\ UNCHANGED <<done, proc, rerun>>

\* Job::begin: a step done is skipped; else its body begins. Past the last
\* step, the run finishes.
Begin(r) ==
  /\ Live(r) /\ pc[r] = "begin"
  /\ IF at[r] > N
       THEN /\ pc' = [pc EXCEPT ![r] = "finish"] /\ UNCHANGED <<at, rerun>>
       ELSE IF done[at[r]]
         THEN /\ at' = [at EXCEPT ![r] = @ + 1] /\ UNCHANGED <<pc, rerun>>
         ELSE /\ pc' = [pc EXCEPT ![r] = "body"]
              /\ rerun' = [rerun EXCEPT ![at[r]] = @ \/ done[at[r]]]
              /\ UNCHANGED at
  /\ UNCHANGED <<status, runner, lease, done, proc, beaten, quiet>>

\* Job::checkpoint: the step done.
Checkpoint(r) ==
  /\ Live(r) /\ pc[r] = "body"
  /\ done' = [done EXCEPT ![at[r]] = TRUE]
  /\ at' = [at EXCEPT ![r] = @ + 1] /\ pc' = [pc EXCEPT ![r] = "begin"]
  /\ UNCHANGED <<status, runner, lease, proc, beaten, rerun, quiet>>

\* finish: the job done, unless another runner took it on since.
Finish(r) ==
  /\ Live(r) /\ pc[r] = "finish"
  /\ IF runner = r
       THEN status' = "done" /\ lease' = 0
       ELSE UNCHANGED <<status, lease>>
  /\ pc' = [pc EXCEPT ![r] = "idle"] /\ at' = [at EXCEPT ![r] = 1]
  /\ UNCHANGED <<runner, done, proc, beaten, rerun, quiet>>

\* beat: the lease renewed, while its runner holds the job running.
Beat(r) ==
  /\ Live(r) /\ pc[r] # "idle"
  /\ IF runner = r /\ status = "running"
       THEN lease' = L /\ beaten' = TRUE /\ quiet' = FALSE
       ELSE UNCHANGED <<lease, beaten, quiet>>
  /\ UNCHANGED <<status, runner, done, pc, at, proc, rerun>>

\* Time moves, never past a beat a live runner owes.
Tick ==
  /\ status = "running" /\ lease > 0
  /\ ~Live(runner) \/ beaten
  /\ lease' = lease - 1 /\ beaten' = FALSE /\ quiet' = (quiet \/ ~Live(runner))
  /\ UNCHANGED <<status, runner, done, pc, at, proc, rerun>>

\* requeue (`job resume`, or serve starting): a lost job queued again.
Requeue ==
  /\ Seen = "lost"
  /\ status' = "queued" /\ runner' = "none"
  /\ UNCHANGED <<lease, done, pc, at, proc, beaten, rerun, quiet>>

Stall(r) == /\ Live(r) /\ proc' = [proc EXCEPT ![r] = "stalled"]
            /\ UNCHANGED <<status, runner, lease, done, pc, at, beaten, rerun, quiet>>
Resume(r) == /\ proc[r] = "stalled" /\ proc' = [proc EXCEPT ![r] = "live"]
             /\ UNCHANGED <<status, runner, lease, done, pc, at, beaten, rerun, quiet>>
\* At most one runner is killed, so one is left to take the job on.
Kill(r) == /\ proc[r] # "dead" /\ \A o \in Runners : proc[o] # "dead"
           /\ proc' = [proc EXCEPT ![r] = "dead"]
           /\ UNCHANGED <<status, runner, lease, done, pc, at, beaten, rerun, quiet>>

Next ==
  \/ \E r \in Runners :
       Claim(r) \/ Begin(r) \/ Checkpoint(r) \/ Finish(r) \/ Beat(r)
         \/ Stall(r) \/ Resume(r) \/ Kill(r)
  \/ Tick \/ Requeue

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ status \in {"queued", "running", "done"}
  /\ runner \in Runners \cup {"none"}
  /\ lease \in 0..L
  /\ pc \in [Runners -> {"idle", "begin", "body", "finish"}]
  /\ at \in [Runners -> 1..(N + 1)]
  /\ proc \in [Runners -> {"live", "stalled", "dead"}]

\* The promise: a job reads lost only past its lease, once time moved while
\* the runner holding it was stalled or dead; a step done never runs again,
\* so the runner that takes a lost job on skips it; a job done has every
\* step done.
AJobPastItsLeaseReadsLost ==
  /\ Seen = "lost" => quiet
  /\ \A s \in Steps : ~rerun[s]
  /\ status = "done" => \A s \in Steps : done[s]
=============================================================================
