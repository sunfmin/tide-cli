Every public function of every pure package carries a contract that `moon prove` proves, wherever it can read the function's body.

A pure package opts in with `"proof-enabled": true` in its `moon.pkg`, and the gate runs `moon prove` ([gate](help:gate)). A tool that does not prove yet is moved onto it by a change of its own, never as a side effect of another.

## What to prove

- Prove two kinds of rule: **bounds** (never negative, never past a limit) and **order** (this step only after that one; this step last). `moon prove` proves a function's `proof_require` and `proof_ensure` on integers, and its loops' invariants.
- A function without a contract is not checked, and neither is a call from one: a caller with no contract may pass what its callee's contract refuses, and the proof stays green.
- Know its edge. A contract proves what a call requires, not that the call happens: make the last step the only thing that can produce the return value.
- The proof starts at what the effect package reports, not at the world: contract what crosses into the pure package, and let the effect package refuse what does not fit.
- A text's or an `Array`'s length is out of its reach: `s.length()` or `a[0]` in a contracted body is refused (`unsupported primitive operator in logic body`). A `FixedArray`'s `length()` and `xs[i]` are read, under a `∀` too. A bound on a text's or an array's length is a type whose only constructor checks it ([packages](help:packages)).
- So are some field types: a struct's named field or an enum's payload holding an `Array`, `Map`, `Set`, `Json` or the package's own tuple struct fails the whole package, `unbound type symbol 'array'` (`'map'`, …); an `Array` passes only where the package also uses `FixedArray`. Write a `FixedArray` for an `Array`, a `FixedArray` of pairs for a `Map`, and `struct Name { text : String }` for `struct Name(String)`. A struct that must hold a `Map` itself is a tuple struct, `priv struct Index(Map[String, Int])`, in no field, payload or contracted body.
- What a contract cannot say, say with `@quickcheck`, its generator started at the edges random input rarely reaches, or a broken rule stays green.
- Write the contract before the body that meets it, and run `moon prove` to see it refuse the code as it stands, or a broken body (a limit one past, swapped arms): a contract never seen to fail proves nothing new.
- Prove the tool's own decisions: a limit, a count, a transition, a refusal. A proof that nothing overflows proves little.

## When a function does not prove

No exemptions. Never drop a contract to get past the prover, never move a function out of a pure package to escape the check, and never edit the gate to skip it.

- Read the failing goal: which contract, at which call.
- Strengthen the precondition the caller can prove, split the function so each part states what it needs, or change the type so the bad case cannot be built.
- Where the prover cannot read a construct (a chain of closures), write it plainly: a loop with its invariant.
- A goal past its time limit is split or re-stated, never given more time.
