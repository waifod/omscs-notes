# Lesson 21 - Memory Consistency

## Coherence versus consistency

This lesson is about memory consistency: the rules for how strictly a processor orders its memory accesses to different locations. These rules decide whether synchronization in a shared-memory program, such as one thread setting a flag that another thread waits on, works as the programmer intended.

The lesson opens with a figure that introduces memory consistency by contrast with cache coherence. The table below summarizes that contrast as the lecture text draws it.

| | Cache coherence | Memory consistency |
|---|---|---|
| What it orders | Accesses to the same address | Accesses to different addresses |
| Why it exists | Threads can share a piece of data; without it, a thread could modify a location with no regard for what the others see | Synchronization that spans several locations behaves as expected |
| What it leaves out | Anything about how accesses to two different addresses relate | Not applicable: ordering across addresses is its whole job |

### Coherence

Coherence (covered in lesson 19) defines the order in which accesses to a single address are observed by the different threads. Every thread sees writes to address X in the same order. This is what makes sharing a variable between threads possible at all.

Coherence makes no promise about two different addresses. If one core writes X and then Y, coherence ensures every core eventually agrees on the value history of X, and separately of Y. It does not say whether another core must see the new X before the new Y.

### Consistency

Memory consistency fills that gap. It defines the order of accesses to different addresses: which orderings between, say, a store to the data and a store to the flag other cores are allowed to observe.

### The open question

The lesson poses a reasonable objection. If coherence broadcasts every write to every other thread, and it does so for every address, why would a second set of ordering rules be needed? Each location is already kept coherent on its own.

The answer comes in the next topics. A core that executes out of order can perform its own accesses to different addresses in a different order from the program, and coherence does nothing to stop it, since each address individually still behaves correctly. The two-core example in the next topic produces an outcome that no program-order interleaving allows, without a single coherence violation. Consistency is the name for the rules that rule such outcomes in or out.

## Why ordering matters: the two-core example and quiz

The example below shows what an out-of-order core can do with accesses to two different addresses.

### The two-core example

Two memory locations, `D` and `F`, both start at 0. Each core runs two instructions, where store word (SW) writes a value to memory and load word (LW) reads memory into a register.

| Step | Core 1 | Core 2 |
|---|---|---|
| S1 | `SW 1 → D` | `LW F → R1` |
| S2 | `SW 1 → F` | `LW D → R2` |

The lecture figure shows both cores running this code in program order. An out-of-order core (lesson 9) can reorder loads and stores, and a multi-core processor mostly permits this too. To keep the example simple, only core 2 is reordered. In execution order, core 2 issues its loads swapped:

| Step | Core 1 | Core 2 |
|---|---|---|
| S1' | `SW 1 → D` | `LW D → R2` |
| S2' | `SW 1 → F` | `LW F → R1` |

The outcomes for the ordinary interleavings are the same either way. Primed columns are execution order.

| Scenario | R1 | R2 | R1' | R2' |
|---|---|---|---|---|
| Core 2's loads all happen before core 1's stores | 0 | 0 | 0 | 0 |
| Core 1's stores all happen before core 2's loads | 1 | 1 | 1 | 1 |
| Core 2's loads fall between core 1's two stores | 0 | 1 | 0 | 1 |

Step by step for the third row: after `SW 1 → D` and before `SW 1 → F`, memory holds D = 1 and F = 0. Core 2 reads F as 0 and D as 1 in either load order, so R1 = 0 and R2 = 1.

### The outcome program order forbids

Consider R1 = 1 and R2 = 0. In program order this cannot happen. R1 = 1 means `LW F` ran after `SW 1 → F`, the last store of core 1. Core 2's `LW D` comes after `LW F` in program order, so it also runs after both stores and reads D = 1. Any run with R1 = 1 therefore has R2 = 1.

In execution order it can happen. A second figure shows core 2's swapped loads flanking core 1's stores:

1. Core 2 runs `LW D → R2` while D is still 0, so R2 = 0.
2. Core 1 runs `SW 1 → D`, then `SW 1 → F`.
3. Core 2 runs `LW F → R1` and reads F = 1, so R1 = 1.

The result, R1 = 1 and R2 = 0, is impossible under the program's own logic. Coherence is not violated anywhere: every load of `D` and every load of `F` returns a value that is valid in the order of writes to that one address. The anomaly lives entirely in the order between `D` and `F`, which coherence does not cover.

Coherence does not force stores to different addresses to stay in order; an out-of-order core may reorder stores as well as loads. The example reorders only loads to keep it simple.

This edge case looks obscure. The quiz shows it breaks ordinary code.

### Quiz

**Quiz:** A two-core processor has coherent memory and out-of-order execution (the quiz figure draws these two cores sharing that memory). Branches are predicted (and verified later against the real outcome), stores happen strictly in program order, and loads may be reordered. Initially `flag = 0` and `data = 0`. The cores run:

```c
// Core 1
while (!flag)
  wait();
print(data);
```

```c
// Core 2
data = 10;
data = data + 5;
flag = 1;
```

Which values can core 1 print? Options: 0, 5, 10, 15, other.

**Answer:** 0, 10 and 15. Not 5 and not anything else.

The programmer expects 15: core 1 spins until core 2 finishes, then prints the final value. That path is possible, for example when core 2 runs all three statements before core 1 finishes checking `flag`.

The trouble is the spin loop. Core 1 tests `flag` for 0 and branches on the result. The branch is predicted, so when the predictor guesses the loop exit, core 1 can move past the loop before the load of `flag` has actually returned 1. Core 1 then executes `print(data)` speculatively, and because loads may be reordered, the load of `data` can complete before the load of `flag`. When the `flag` load later returns 1, the prediction is confirmed and nothing is squashed. The value printed depends on when the early `data` load ran:

| Early load of `data` runs | Value read |
|---|---|
| Before core 2 starts | 0 |
| After `data = 10` | 10 |
| After `data = data + 5` | 15 |

5 cannot appear. It would need `data = data + 5` to read `data = 0`, but that statement reads core 2's own earlier store `data = 10`, so it computes 15. The only values ever stored to `data` are 10 and 15, and stores leave core 2 strictly in program order, so core 1 can see 0, 10 or 15 and nothing else. "Other" is out too.

The flag was meant to make core 1 wait for the data, and out-of-order execution got around it. Coherence did nothing to prevent this, since each address on its own behaved correctly. Some ordering rule across addresses, a consistency model, is needed.

## Synchronization needs ordering beyond coherence

The flag quiz in the previous topic showed that coherent memory plus out-of-order cores can print a value the programmer never intended. That quiz is one instance of a general problem. The lecture lists two common synchronization patterns that break for the same reason:

| Pattern | What the program relies on | What goes wrong |
|---|---|---|
| Data-ready flag | Data is read only after the flag says it is ready | A predicted branch lets the data loads run before the flag check resolves |
| Thread termination | Thread A uses data only after thread B has exited | A predicted exit check lets A continue before the operating system (OS) records B as done |

### The data-ready flag

This is the pattern from the quiz in the previous topic: one thread writes the data and then sets a flag, the other spins on the flag and then reads the data. Coherence orders the flag accesses among themselves and the data accesses among themselves, but says nothing about the flag relative to the data, so the pattern works only if something beyond coherence orders accesses to these two addresses.

### Thread termination

The same failure shows up in code that looks nothing like a spin loop. The sequence is:

1. Thread A creates thread B.
2. Thread B does its work and updates `data`.
3. Thread A waits for B to exit, through a system call.
4. Thread B finishes, and the OS marks B as completed.

Thread A expects that once its wait returns, B's update to `data` is visible. The check inside the wait is a branch on B's status, and it can be predicted. If the predicted path runs ahead of step 4, A may proceed and read `data` while its view of B's state and of `data` is out of sync with what actually happened. Making the wait a system call does not by itself fix this: without ordering rules across addresses, the checks inside it are still loads and branches that the core can predict and reorder.

### The conclusion

Both patterns use one memory location to signal something about another. Coherence covers each location separately and therefore cannot make that signal reliable. Correct synchronization needs an additional set of ordering rules, across addresses, on top of coherence. Those rules are the memory consistency model, and the following topics describe the strict version (sequential consistency) and the relaxed versions that real processors use.

## Sequential consistency and its simple implementation

### Definition

Sequential consistency (SC) is the ordering model most programmers assume without thinking about it. An execution is sequentially consistent if its result equals the result of some execution in which:

- each processor performs its own memory accesses in program order, and
- the accesses of different processors are interleaved in some arbitrary way.

The lecture figure illustrates this definition: each processor's accesses stay in program order, and the streams of different processors are merged in an arbitrary interleaving. One way to picture it is that processors take turns at memory. A turn can be long: one processor may make several accesses in a row before another gets in. What no processor may do is reorder its own accesses.

For example, if processor P1 runs `a1; a2` and processor P2 runs `b1; b2`, the first three orders below are SC and the last is not:

| Interleaving | SC? |
|---|---|
| a1, a2, b1, b2 | yes |
| a1, b1, a2, b2 | yes |
| b1, b2, a1, a2 | yes |
| a2, a1, b1, b2 | no: P1's accesses are out of program order |

The definition says "as if". The hardware may execute accesses in any order it likes, provided no program can tell the difference from one of the legal interleavings.

### The simple implementation

The simplest way to provide SC is to delete the "as if" and do what the definition describes. A core issues its next memory access only after all of its previous accesses have completed. Each core's accesses then reach memory in program order, and the interleaving across cores is whatever the timing produces.

Applied to the flag/data example from earlier in the lesson:

```c
while (!flag);
print(data);
```

the read of `data` cannot start until the loads in the `while` loop have completed and the loop has actually exited. The earlier problem was that branch prediction could guess the loop exit and let the load of `data` run early, reading a stale value before the flag was set. Under the simple implementation that early load cannot issue, so the stale read cannot happen. The core may still predict the loop exit. What it may not do is perform the load of `data` until the load of `flag` has completed. If `flag` returns 1, the prediction was right and `data` is read after the writes. If `flag` returns 0, the misprediction is repaired and the core goes back to waiting.

This implementation is correct. It is also slow.

### Why it is slow: memory-level parallelism

The lecture poses this as a quiz, with a figure of the question.

**Quiz:** A system has several out-of-order cores and uses the simple SC implementation. What memory-level parallelism (MLP) does each core achieve?

**Answer:** 1. MLP is the number of cache misses a core can have outstanding at once. An out-of-order core normally gets MLP above 1 by sending a load miss to memory and continuing, so that a second, independent load miss can go out while the first is still in flight. The simple implementation forbids starting any access before the previous one completes, so a core can never have more than one miss outstanding.

With MLP of 1, every miss pays its full latency in series, and the total is added to the time the program would take with no misses at all. With higher MLP, misses overlap and their latencies are partly or wholly hidden behind each other and behind other work.

An illustration with made-up numbers: suppose two independent loads each miss with a 100-cycle latency.

| MLP | Stall from the two misses |
|---|---|
| 1 (simple SC) | 100 + 100 = 200 cycles |
| 2 (misses overlap fully) | about 100 cycles |

Overlapping misses is one of the main payoffs of out-of-order execution, and the simple SC implementation gives it up for memory operations. The next topic covers a better implementation that keeps most of the overlap and still provides SC.

## Better SC implementation: reorder, detect, replay

The simple implementation of SC waits for every access to finish before starting the next, which is correct and slow. The better implementation lets the core reorder loads anyway, then catches the cases where the reordering could be observed and repairs them. Speculate, check, and undo when caught: the same approach an out-of-order core already takes with branches.

### The reorder buffer knows program order

Take a program with `LW A` followed by `LW B`. The reorder buffer (ROB) holds instructions in program order no matter when they execute, so the hardware always knows that `LW B` comes after `LW A`. That gives three cases:

| Case | Execution order | SC risk |
|---|---|---|
| In order | `LW A`, then `LW B` | None |
| Reordered, no intervening store | `LW B`, then `LW A`, no core writes A or B in between | None: both values equal what in-order execution would return |
| Reordered, intervening store | `LW B`, then another core's `SW B`, then `LW A` | Possible violation: `LW B` returned the old B, while in program order it would run after `LW A` and could see the new B |

Executing `LW B` early is therefore not a violation by itself. It becomes one only if some other core writes one of the reordered addresses while the loads are out of order. Shared data is rarely written in that short window, so in the common case the core gets the speed of reordering and pays only for the monitoring.

### Detecting the problem

Once a load executes ahead of program order, the core starts watching the coherence traffic from other cores. An invalidation or update for the address of the early load (B here) means the value it returned may be stale. The core keeps watching until the load becomes in order, that is, until the accesses before it in program order have completed. Until then it has not committed, so it can still be replayed.

The detection is conservative. A store to B in that window does not always produce an outcome that no SC interleaving could explain, but the core treats it as a possible violation and does not try to prove otherwise.

### Fixing it by replay

On a conflicting store, the early load (`LW B`) is replayed: it is canceled, re-executed to get the current value of B, and every instruction that consumed its old value is re-executed too. This is possible because the load has not committed. Commit is in program order, so `LW B` cannot commit before `LW A`, and anything not yet committed can be squashed and redone. The commit point is the line beyond which this rollback is no longer possible.

`LW A` has not executed when the store arrives, so it holds no stale value; the stale value belongs to `LW B`.

### The lecture figure

The figure shows `LW A` and `LW B` in the ROB. The in-order case is drawn in green and blue. The reordered case with another core's `SW B` falling between the two loads is drawn in magenta. Red marks the detected store in the coherence traffic, a red arrow marks the commit point, a red X marks the canceled `LW B`, and a second red arrow marks the dependent instructions that are re-executed with it.

## Relaxed consistency and the four orderings

SC gives programmers the model they expect, and the previous topic showed how much hardware effort it takes to deliver it without giving up out-of-order loads. Relaxed consistency takes the other route. It stops promising SC and promises the programmer something weaker instead. The hardware then has fewer orderings to protect, and the programmer has more to think about.

Relaxed models are not one model. They differ in which orderings between memory accesses they still enforce.

### The four orderings

Take two accesses from the same core, in program order, to two different addresses A and B. Each access is either a write (WR) or a read (RD), which gives four possible orderings. The lecture figure lists them:

| # | Ordering | Earlier access | Later access |
|---|---|---|---|
| 1 | `WR A` → `WR B` | write | write |
| 2 | `WR A` → `RD B` | write | read |
| 3 | `RD A` → `WR B` | read | write |
| 4 | `RD A` → `RD B` | read | read |

Each row asks one question: if the program does the first access before the second, must every other core observe them in that order?

- Under SC, the answer is yes for all four rows, at all times. Any reordering the hardware does internally must be invisible, which is why the better SC implementation has to monitor coherence traffic and replay loads.
- Under a relaxed model, the answer is no for at least one row. The hardware may let the later access become visible before the earlier one, and it owes no detection or replay for that case.

The addresses must differ. Accesses to the same address stay in order anyway, through coherence and ordinary uniprocessor semantics, so the four orderings only describe how a core's accesses to different locations may appear to other cores.

### Read-to-read is the usual one to drop

Ordering 4, `RD A` → `RD B`, is the one relaxed models drop most often. It fits the out-of-order core well: loads are where the core wants freedom, because a load that misses in the cache stalls everything that depends on it, and letting a later load to B go ahead of a stalled load to A is what gives memory-level parallelism. Under SC that freedom costs detection hardware. Under a model that relaxes ordering 4, the hardware needs no detection or replay for it. A model that relaxes only read-to-read keeps the other three orderings and counts as the less relaxed kind; allowing the other types to reorder as well makes a model more relaxed.

The price lands on software. The flag-and-data pattern from earlier in the lesson, `while (!flag); use(data);`, relies on ordering 4: the read of `flag` must appear to happen before the read of `data`. On a machine that relaxes read-to-read ordering, the read of `data` can run first and return a stale value, and the program is wrong even though each core and the coherence protocol behave as specified. A relaxed model therefore needs some way for the programmer to put ordering back where it matters, which is the subject of the next topic.

**Quiz:** A processor's consistency model relaxes only `RD A` → `RD B`. Core 1 runs `data = 42; flag = 1;` and core 2 runs `while (!flag); print(data);`. Can core 2 print a stale value of `data`?

**Answer:** Yes. Core 1's two writes keep their order (ordering 1 is still enforced), but core 2's read of `data` may be performed before its final read of `flag`, so it can return the value from before core 1's write. Fixing core 1 alone is not enough; core 2's reads need ordering too.

## MSYNC and where to place it

A relaxed model lets the hardware reorder accesses to different addresses. That leaves a question: how does anyone write a correct program on it? The answer is to split memory operations into two kinds. Normal loads and stores (`LW` and `SW`) may be reordered freely. Special non-reorderable accesses, separate instructions of their own, do not move, and the programmer inserts them wherever program order matters.

### The MSYNC fence

`MSYNC` is the lecture's example of such an instruction. It is a fence: no access may be reordered across it in either direction. Every memory access before the `MSYNC` must complete before the `MSYNC` completes, and no access after it may start until it has completed. On either side, accesses still reorder among themselves as usual.

The lecture figure shows this as a stream of accesses:

| before the fence | fence | after the fence |
|---|---|---|
| `LW`, `SW`, `LW`, `SW` (any order among themselves) | `MSYNC` | `LW`, `SW`, ... (any order among themselves) |

Nothing from the left column can drift into the right column, or the reverse.

Note: the lecture calls `MSYNC` an x86 instruction. x86 has no `MSYNC`; its full fence is `MFENCE` (memory fence), with `LFENCE` (load fence) and `SFENCE` (store fence) for loads and stores only. Read `MSYNC` as the lecture's generic name for a full memory fence.

### Fixing the flag/data example

The data-ready flag pattern from earlier in the lesson becomes correct with one fence:

```c
while (!flag);
MSYNC;
// use data here
```

The loads of `data` cannot run ahead of the load that finally sees `flag` set, so branch prediction can no longer let the consumer read stale data. The accesses to `data` after the fence keep their freedom to be reordered with each other, so the cost is paid only at the point where ordering is needed.

### Quiz: placing MSYNC in a lock

**Quiz:** A processor allows all four reorderings (write to write, write to read, read to write, read to read). It runs this critical section, which takes a lock with load-linked (`LL`) and store-conditional (the `SC` instruction, not sequential consistency), increments `var`, and frees the lock:

```mips
Wait:
  LL   R1, lock   # I1
  BNEZ R1, Wait   # I2
  SC   R2, lock   # I3  try to acquire lock
  BEQZ R2, Wait   # I4  retry if SC failed
  LW   var        # I5
  INC             # I6  increment var
  SW   var        # I7
  SW   0, lock    # I8  free lock
```

`BNEZ` is branch if not equal to zero (the lock is taken, spin); `BEQZ` is branch if equal to zero (the `SC` instruction failed, retry).

Between which instructions is `MSYNC` needed?

**Answer:** Between I4 and I5, and between I7 and I8. No other position needs a fence: not before the first `LL`, not between the lock accesses, and not after the final store.

The reasoning starts with what the processor will not reorder. It reorders only accesses to different addresses; as in the four orderings, same-address accesses stay in program order. That settles two groups at once:

- The lock accesses (I1, I3, I8) all touch `lock`, so they keep their order among themselves.
- `LW var` (I5) and `SW var` (I7) both touch `var`, so they need no fence between them.

The trouble is between the two groups, since `var` and `lock` are different addresses:

1. `LW var` could be moved above `LL R1, lock` (I1), which puts the read of `var` outside the critical section, before the lock is held. Another core could still be updating `var`. An `MSYNC` after I4 keeps the read of `var` behind the successful acquire.
2. `SW var` (I7) and `SW 0, lock` (I8) could swap. The lock would then be released before `var` is updated, and the next holder could read the old value. An `MSYNC` between I7 and I8 prevents this. The same fence also stops `LW var` (I5) from sinking below the release.

A fence just before I4 would also work, because I4 is a branch and not a memory access. Placing the fence after I4 means it runs only once the store-conditional has succeeded, not on every failed retry.

### General rule: acquire and release

The quiz generalizes. Taking a lock is an acquire, and the `MSYNC` goes right after it, so that critical-section accesses cannot float up above the acquire. Freeing a lock is a release, and the `MSYNC` goes right before it, so that critical-section accesses cannot sink below the release.

The same pattern covers the other synchronization types from the previous lesson:

| synchronization | acquire part | release part | fence placement |
|---|---|---|---|
| lock | lock | unlock | after lock, before unlock |
| flag | wait for flag | set flag | after the wait, before the set |
| barrier | both at once | both at once | on both sides of the barrier |

A barrier is the odd case because one operation acts as acquire and release together, so ordering is needed on both sides of it.

## Data races and data-race-free programs

Relaxed consistency lets the hardware reorder accesses to different addresses. A programmer can still reason about such a machine as if it were sequentially consistent, provided the program has no data races. This section defines the term and explains why it matters.

### What a data race is

A data race is a dependency between two memory accesses to the same variable, made on different cores, that no synchronization orders. The dependency can take three forms:

| Pattern | Meaning |
|---|---|
| RD → WR | one core reads the variable while another writes it |
| WR → RD | one core writes the variable while another reads it |
| WR → WR | both cores write the variable |

Two reads of the same variable are not a race, because neither changes what the other sees.

### The figure: one race, one fix

The lecture figure shows two cores and one variable, A.

| Case | Core 0 | Core 1 | Possible orders | Race? |
|---|---|---|---|---|
| No synchronization | `LW A` | `SW A` | load before store, or store before load | yes |
| Barrier between them | `LW A` on one side of a barrier | `SW A` on the other side | one fixed order | no |

In the first case nothing decides which access happens first, so the value the load returns depends on timing. That is a race. In the second case both cores must reach the barrier before either goes on, so whichever access sits before the barrier happens first in every run. The dependency on A still exists, but synchronization now orders it, and the race is gone. Either placement works, load before the barrier or store before it; what matters is that one order is enforced.

### Data-race-free programs

A data-race-free program is one in which every pair of conflicting data accesses on different cores is ordered by synchronization: barriers, locks, flags, and similar mechanisms from the previous lesson.

The key property is this: a data-race-free program behaves exactly as it would under SC, on any relaxed consistency model. The reason is that a reordering can only be observed through a pair of conflicting accesses on different cores that synchronization leaves unordered. In a race-free program no such conflicting pair exists, so no reordering can change any value a core reads. The synchronization operations themselves must be implemented with the ordering instructions from the previous topic, for example `MSYNC` after an acquire and before a release, so that they hold their place.

This is the bargain relaxed consistency offers. The hardware gets freedom to reorder; the programmer gets SC behavior in return for synchronizing correctly.

### When the bargain fails

A program meant to be race-free may still contain a race the programmer missed. Then the guarantee lapses, and on a relaxed machine the program can do anything. The results can be odd, can vary from run to run, and are hard to debug, because the code read in program order does not explain them.

Some processors can switch between an SC mode and a relaxed mode. This suggests a workflow:

1. Develop and debug in SC mode, where behavior follows program order.
2. Add synchronization until the program is data-race-free.
3. Switch to the relaxed mode for speed, relying on the synchronization to keep behavior identical to SC.

If step 2 is incomplete, step 3 is where the surprises appear.

## Consistency models and lesson summary

Memory consistency defines what is allowed to happen when the cores of a multi-core system reorder their memory accesses. The models below are the different answers to that question. They range from "nothing visible may change" to "almost anything may change, unless the programmer says otherwise."

### The models

The lecture's overview figure splits the models into two groups: SC and the relaxed family. The table below lists the same models and adds what each one orders, where this lesson defines it:

| Family | Model | What it orders |
|---|---|---|
| Strict | Sequential consistency | All four orderings (write to write, write to read, read to write, read to read) |
| Relaxed | Weak consistency | Synchronization accesses, and normal accesses against them |
| Relaxed | Processor consistency | Listed by name only in this lesson |
| Relaxed | Release consistency | Normal accesses against acquire and release boundaries |
| Relaxed | Lazy release consistency | Listed by name only in this lesson |
| Relaxed | Scope consistency | Listed by name only in this lesson |
| Relaxed | Others | Further used or proposed models |

Sequential consistency is the strictest model. As the sequential consistency topic covered, it guarantees the behavior the programmer expects, and usually pays for that in performance.

The relaxed family is a set of models that each allow one or more of the four ordering rules to be broken. The lecture only names these models; the two definitions below are the standard ones, added for context:

- **Weak consistency** separates synchronization accesses from all other accesses. Synchronization accesses are kept in order, and normal accesses may be reordered freely among themselves but not across a synchronization access.
- **Release consistency** goes one step further and separates synchronization into an acquire (taking a lock) and a release (giving it up). Normal accesses may not move out of a critical section: nothing after an acquire may run before it, and nothing before a release may run after it. Between those boundaries they may be reordered freely.

The difference is in what the hardware has to protect. Weak consistency treats every synchronization access as a full fence. Release consistency knows which side of a critical section a synchronization access sits on, which gives the hardware a little more room. That is the same placement rule as the `MSYNC` fence from earlier in the lesson: after the acquire, before the release.

### What all relaxed models share

The relaxed models differ in which reorderings they permit, arbitrary or limited to particular pairs of operations. They agree on one thing: each provides synchronization operations, and a program that uses them runs in the order it intends, whatever the hardware does with the accesses in between. The mechanism differs by model. Some use a fence instruction such as `MSYNC`, some use more refined synchronization operations (for example separate acquire and release operations), and some rely on library functions that insert the needed ordering. Relaxation is a deal with the programmer. The hardware gets freedom; the programmer gets a tool to take that freedom away where it matters.

### Lesson summary

| | Sequential consistency | Relaxed consistency |
|---|---|---|
| Program behavior | What the programmer expects | Harder to reason about |
| Performance | Can be limited | Can be improved |
| Programmer's job | Synchronize shared data | Synchronize shared data, using the model's synchronization operations or fences such as `MSYNC` so ordering holds |

The trade is the usual one. SC is easy to reason about and can cost performance; relaxed models can be faster and require care.

### Abbreviations used in this lesson

| Abbreviation | Meaning |
|---|---|
| MLP | Memory-level parallelism |
| SC | Sequential consistency (in the lock quiz, also the store-conditional instruction) |
| ROB | Reorder buffer |
| LW | Load word |
| SW | Store word |
| LL | Load-linked |
| OS | Operating system |
| WR | Write |
| RD | Read |
