---------------------------- MODULE Migrate ----------------------------
(* Processes that open one fresh Postgres store at once, each running
   postgres/'s `migrate` (ADR 0014): it reads the store's version without a
   lock, then, until the store is at its last step, takes each step in a
   transaction of its own that takes the advisory lock, makes the runtime's
   tables, reads the version again and runs the step it names. A process
   may crash at any step, its transaction rolled back and its lock
   released, and open the store again. Each action is one step the code
   takes, named as `Migrating` names it; the simulation (sim/) prints the
   same variables. *)
EXTENDS Integers, Sequences

CONSTANTS
    Processes,  \* how many open the store at once
    Steps,      \* the steps of the tool's migrations
    Crashes     \* the crashes a run may hold

VARIABLES
    made,     \* store_version exists, committed
    version,  \* the store's version, committed
    applied,  \* applied[s]: how many times step s committed
    holder,   \* the process holding the advisory lock, 0 for none
    pc,       \* pc[p]: the step process p waits to take
    txmade,   \* txmade[p]: p's transaction made the runtime's tables
    txat,     \* txat[p]: the version p read under the lock, -1 for none
    txran,    \* txran[p]: the step p ran (counted from 0), -1 for none
    txset,    \* txset[p]: the version p set, -1 for none
    crashes   \* the crashes so far

vars == <<made, version, applied, holder, pc, txmade, txat, txran, txset, crashes>>
tx == <<txmade, txat, txran, txset>>
P == 1..Processes

Init ==
    /\ made = FALSE
    /\ version = 0
    /\ applied = [s \in 1..Steps |-> 0]
    /\ holder = 0
    /\ pc = [p \in P |-> "current"]
    /\ txmade = [p \in P |-> FALSE]
    /\ txat = [p \in P |-> -1]
    /\ txran = [p \in P |-> -1]
    /\ txset = [p \in P |-> -1]
    /\ crashes = 0

Move(p, from, to) == pc[p] = from /\ pc' = [pc EXCEPT ![p] = to]

\* `current`: the version without a lock; an opening that finds the store
\* at its last step returns, unless it was given other runtimes' tables to
\* make: it then reads no version and begins, whatever the store's.
Current(p) ==
    /\ \/ made /\ version >= Steps /\ Move(p, "current", "done")
       \/ Move(p, "current", "begin")
    /\ UNCHANGED <<made, version, applied, holder, tx, crashes>>

\* `transaction`: begins one.
Begin(p) ==
    /\ Move(p, "begin", "lock")
    /\ UNCHANGED <<made, version, applied, holder, tx, crashes>>

\* `lock`: waits for the advisory lock.
Lock(p) ==
    /\ holder = 0
    /\ Move(p, "lock", "prepare")
    /\ holder' = p
    /\ UNCHANGED <<made, version, applied, tx, crashes>>

\* `prepare`: makes the runtime's tables, and those the opening was given,
\* where they are not.
Prepare(p) ==
    /\ Move(p, "prepare", "version")
    /\ txmade' = [txmade EXCEPT ![p] = TRUE]
    /\ UNCHANGED <<made, version, applied, holder, txat, txran, txset, crashes>>

\* `version`: the version again, in the transaction; at the last step, the
\* transaction commits having changed nothing.
Version(p) ==
    /\ Move(p, "version", IF version >= Steps THEN "commit" ELSE "run")
    /\ txat' = [txat EXCEPT ![p] = version]
    /\ UNCHANGED <<made, version, applied, holder, txmade, txran, txset, crashes>>

\* `run`: the step the version names.
Run(p) ==
    /\ Move(p, "run", "set")
    /\ txran' = [txran EXCEPT ![p] = txat[p]]
    /\ UNCHANGED <<made, version, applied, holder, txmade, txat, txset, crashes>>

\* `set_version`: the version after it.
SetVersion(p) ==
    /\ Move(p, "set", "commit")
    /\ txset' = [txset EXCEPT ![p] = txat[p] + 1]
    /\ UNCHANGED <<made, version, applied, holder, txmade, txat, txran, crashes>>

Ended(p) ==
    /\ holder' = IF holder = p THEN 0 ELSE holder
    /\ txmade' = [txmade EXCEPT ![p] = FALSE]
    /\ txat' = [txat EXCEPT ![p] = -1]
    /\ txran' = [txran EXCEPT ![p] = -1]
    /\ txset' = [txset EXCEPT ![p] = -1]

\* The transaction commits, its lock released; the opening returns once the
\* store is at its last step, or begins the next.
Commit(p) ==
    LET at == IF txset[p] >= 0 THEN txset[p] ELSE txat[p] IN
    /\ Move(p, "commit", IF at >= Steps THEN "done" ELSE "begin")
    /\ made' = (made \/ txmade[p])
    /\ applied' = IF txran[p] >= 0
                    THEN [applied EXCEPT ![txran[p] + 1] = @ + 1]
                    ELSE applied
    /\ version' = IF txset[p] >= 0 THEN txset[p] ELSE version
    /\ Ended(p)
    /\ UNCHANGED crashes

\* A fault: the process crashes at the step it waits at, its transaction
\* rolled back and its lock released.
Crash(p) ==
    /\ crashes < Crashes
    /\ pc[p] \notin {"done", "crashed"}
    /\ pc' = [pc EXCEPT ![p] = "crashed"]
    /\ crashes' = crashes + 1
    /\ Ended(p)
    /\ UNCHANGED <<made, version, applied>>

\* The crashed process opens the store again.
Restart(p) ==
    /\ Move(p, "crashed", "current")
    /\ UNCHANGED <<made, version, applied, holder, tx, crashes>>

\* Every opening returned: the run ends here, which is no deadlock.
Returned == (\A p \in P : pc[p] = "done") /\ UNCHANGED vars

Next ==
    \/ \E p \in P :
        \/ Current(p) \/ Begin(p) \/ Lock(p) \/ Prepare(p) \/ Version(p)
        \/ Run(p) \/ SetVersion(p) \/ Commit(p) \/ Crash(p) \/ Restart(p)
    \/ Returned

Spec == Init /\ [][Next]_vars

TypeOK ==
    /\ made \in BOOLEAN
    /\ version \in 0..Steps
    /\ holder \in 0..Processes
    /\ \A p \in P : pc[p] \in {"current", "begin", "lock", "prepare", "version",
                               "run", "set", "commit", "done", "crashed"}

\* The promise: no step of the migrations commits twice, and a process
\* whose opening returned left every step committed once.
AFreshStoreIsMigratedOnce ==
    /\ \A s \in 1..Steps : applied[s] <= 1
    /\ \A p \in P : pc[p] = "done" =>
           version = Steps /\ \A s \in 1..Steps : applied[s] = 1

=============================================================================
