# Lesson 10 - Compiler ILP

## Can compilers help improve IPC

Lessons 6 through 9 built out-of-order processors: hardware that tries to execute more than one instruction per cycle by finding independent work on its own. This lesson asks what the compiler can do to make that job easier. The goal is higher instructions per cycle (IPC), the number of instructions the processor completes per clock cycle. The inverse, cycles per instruction (CPI), the average number of clock cycles each instruction costs, is the other common way to state the same thing.

The processor runs into two limits that a compiler can do something about.

### Limit 1: dependence chains

A program's instruction-level parallelism (ILP), the amount of work that could in principle run at the same time, can be limited by the program itself. If each instruction needs the result of the one before it, the instructions form a dependence chain. A chain allows at most one instruction per cycle no matter how wide or clever the hardware is, because no instruction in it can start until its predecessor finishes.

Some chains are real: the computation needs them. Others are artifacts of how the code was written, for example a long sum accumulated into one register. The compiler can often rewrite the code so that the chain disappears, by regrouping operations and using other registers for partial results. Tree height reduction, the next topic, is the standard example.

### Limit 2: the limited window

The hardware sees only a finite window of upcoming instructions. An ideal processor would look infinitely far ahead and pick out every independent instruction. A real one is bounded by its structures: once the reorder buffer (ROB) is full of instructions waiting on a dependence chain, no further instructions can enter it, so an independent instruction far downstream never enters the window while it could still help. The independence exists; the processor cannot see it.

The compiler is not bound by the hardware's window. It can look at a much larger span of code ahead of time and move independent instructions closer to the dependent ones, so they land inside the hardware's window at the same time.

### The figure

The lesson's opening figure shows both limits in pseudo-assembly. A short sequence of instructions forms a chain through R1 and then R2, each one waiting on the last. Far below it sits `ADD R7, R8, R9`, which does not depend on the chain and could run at any time.

| Part of the figure | What it shows | What the compiler can do |
|---|---|---|
| Instructions linked through R1 and R2 | A dependence chain: one instruction per cycle at best | Break the chain by regrouping and using other registers |
| `ADD R7, R8, R9`, far down the program | Independent work outside the processor's window | Move it up so it can overlap with the chain |

The rest of the lesson goes through specific compiler techniques that address one or both limits: tree height reduction, instruction scheduling, if conversion, loop unrolling, function call inlining, and briefly software pipelining and trace scheduling.

## Tree height reduction and quiz

Tree height reduction is a compiler technique that regroups a chain of operations into independent sub-expressions, so they can execute in parallel. Each operation is a node in an expression tree; a long chain is a tall, thin tree. Regrouping makes the tree shorter and wider; with one-cycle operations and enough functional units, the height of the tree is the minimum number of cycles the computation needs. The technique attacks the first limit on ILP from the previous topic: dependence chains in the program itself.

### Example: summing four registers

The program computes `R8 = R2 + R3 + R4 + R5`. Written left to right, every add reads the result of the one before it through `R8`:

```mips
ADD R8, R2, R3   # I1
ADD R8, R8, R4   # I2  needs I1
ADD R8, R8, R5   # I3  needs I2
```

This is a dependence chain. Even a wide processor runs one instruction per cycle here, so the sum takes 3 cycles (assuming each add takes one cycle).

The compiler instead computes `R8 = (R2 + R3) + (R4 + R5)`, using `R7` to hold the second partial sum:

```mips
ADD R8, R2, R3   # I1'
ADD R7, R4, R5   # I2'  independent of I1'
ADD R8, R8, R7   # I3'  needs I1' and I2'
```

The figure in the lecture draws both versions as trees. The chain has three levels; the regrouped tree has two: `I1'` and `I2'` at the bottom, `I3'` on top. Below, Cn is cycle n, and In is the instruction tagged `# In` in the listing.

| Cycle | Chain | Reduced |
|---|---|---|
| C1 | I1 | I1', I2' |
| C2 | I2 | I3' |
| C3 | I3 | |

Same three instructions, 2 cycles instead of 3. This needs a processor that can execute at least two instructions per cycle. On a one-instruction-per-cycle machine the regrouped code still takes 3 cycles.

### Caveat: associativity

The regrouping is legal because addition is associative: `((a + b) + c) + d` equals `(a + b) + (c + d)`. Not every operation is associative, and the compiler may apply tree height reduction only when the result is unchanged. Subtraction, for instance, cannot be regrouped as written; `(a - b) - c` is not `a - (b - c)`. The quiz shows the workaround.

### Quiz

**Quiz:** The program below computes `R1 + R2 - R3 + R4 - R5 + R6 - R7` as a chain through `R10`. Apply tree height reduction and give the ILP before and after.

```mips
ADD R10, R1, R2    # I1
SUB R10, R10, R3   # I2
ADD R10, R10, R4   # I3
SUB R10, R10, R5   # I4
ADD R10, R10, R6   # I5
SUB R10, R10, R7   # I6
```

**Answer:** Before: each instruction needs the previous one, so 6 instructions take 6 cycles and ILP = 6 / 6 = 1 instruction per cycle. After: sum the positive terms, sum the negative terms, and subtract once at the end, `((R1 + R2) + (R4 + R6)) - ((R3 + R5) + R7)`. This works because subtracting several values equals subtracting their sum, `a - b - c = a - (b + c)`, and the additions can then be reordered and regrouped freely. The lecture figure for the quiz shows the original and reduced programs side by side, with the dependencies marked. The reduced program:

```mips
ADD R10, R1, R2    # I1'  positive pair
ADD R11, R4, R6    # I2'  positive pair
ADD R10, R10, R11  # I3'  needs I1', I2'
ADD R11, R3, R5    # I4'  negative pair
ADD R11, R11, R7   # I5'  needs I4'
SUB R10, R10, R11  # I6'  needs I3', I5'
```

Earliest cycle for each instruction, with one-cycle operations and enough units:

| Instruction | Depends on | Cycle |
|---|---|---|
| I1' | none | C1 |
| I2' | none | C1 |
| I4' | none | C1 |
| I3' | I1', I2' | C2 |
| I5' | I4' | C2 |
| I6' | I3', I5' | C3 |

ILP = 6 instructions / 3 cycles = 2 instructions per cycle, double the original. The instruction count did not change; only the tree height went from 6 to 3.

There is one catch in this schedule. `I4'` writes `R11` in C1, the same cycle `I2'` writes it (a write-after-write, WAW, hazard), and before `I3'` reads the `R11` produced by `I2'` in C2 (a write-after-read, WAR, hazard; `I5'` writing `R11` in C2 is another). Both are false dependences. Running `I4'` in C1 is correct only if the processor renames registers, or if the compiler gives the negative sum its own register (for example `R12`) instead of reusing `R11`.

Note: one source's cycle table lists `I2'` in C2 and `I3'` in C1. That is swapped: `I3'` consumes the result of `I2'`, so `I2'` runs in C1 and `I3'` in C2. The total of 3 cycles is unaffected.

Note: the same source calls the regrouping of the subtractions the "distributive property". The step is the rule `a - b - c = a - (b + c)` together with associativity and commutativity of addition; the answer does not depend on the name.

## Finding independent instructions; instruction scheduling

Tree height reduction attacked the first limit. Instruction scheduling attacks the second: the compiler moves independent instructions next to the ones that stall, so a processor with a small window, or no window at all, can find them.

### Instruction scheduling

Instruction scheduling means the compiler finds instructions that take several cycles to produce a result, such as memory loads, and moves independent instructions into the stall slots that follow them. The goal is the same as Tomasulo's algorithm (Lesson 7), but the mechanism differs: Tomasulo reorders instructions in hardware while the program runs, whereas the compiler changes the program order itself, before the code ever executes.

The example loop adds `R0` to each word of an array:

```mips
Loop:
  LW   R2, 0(R1)      # I1  load word
  ADD  R2, R2, R0     # I2
  SW   R2, 0(R1)      # I3  store word
  ADDI R1, R1, 4      # I4  add immediate: advance the pointer
  BNE  R1, R3, Loop   # I5  branch if not equal
```

The figures show this loop running on a simple in-order processor that only looks at the next instruction; it has no reservation stations and cannot run anything out of order. Latencies are: `LW` 2 cycles, `ADD` 3 cycles, `ADDI` 3 cycles. An instruction that needs a result must wait until that result is ready, so a 2-cycle producer forces 1 stall and a 3-cycle producer forces 2 stalls before a dependent instruction.

| Cycle | Instruction | Why |
|---|---|---|
| C1 | I1 `LW` | |
| C2 | stall | `ADD` needs `R2` from the load |
| C3 | I2 `ADD` | |
| C4, C5 | stall, stall | `SW` needs `R2` from the add |
| C6 | I3 `SW` | |
| C7 | I4 `ADDI` | no dependence on I1 to I3; `SW` only read `R1` |
| C8, C9 | stall, stall | `BNE` needs `R1` from the `ADDI` |
| C10 | I5 `BNE` | |

That is 10 cycles per iteration, 5 of them stalls.

### Moving the ADDI up

`ADD` and `SW` cannot move, because each depends on the instruction before it. `ADDI` depends on neither the load nor the add, so the compiler moves it into the stall slot after `LW`. There is one catch. `SW` now runs after `R1` has already been increased by 4, so its offset must change from 0 to -4 to store to the same address:

```mips
Loop:
  LW   R2, 0(R1)      # I1
  ADDI R1, R1, 4      # I2'
  ADD  R2, R2, R0     # I3'
  SW   R2, -4(R1)     # I4'
  BNE  R1, R3, Loop   # I5
```

| Cycle | Instruction | Why |
|---|---|---|
| C1 | I1 `LW` | |
| C2 | I2' `ADDI` | fills the load stall; `R2` is ready at C3 |
| C3 | I3' `ADD` | |
| C4, C5 | stall, stall | `SW` needs `R2` from the add |
| C6 | I4' `SW` | |
| C7 | I5 `BNE` | `ADDI` started in C2, so `R1` has been ready since C5 |

The loop drops from 10 to 7 cycles per iteration. The `ADDI` instruction itself saved one cycle (C7 in the old schedule), and its 2-cycle wait (C3 and C4) now overlaps the `ADD` and the stalls it causes anyway, which removes the old stalls at C8 and C9. The general caveat: when the compiler moves an instruction past a memory operation that uses the register it changes, it must adjust that operation's offset.

Note: one source says `ADD` cannot follow `LW` because of "the two-cycle requirement for the ADD"; the 2-cycle latency belongs to `LW` (`ADD` takes 3), and the same passage calls the store "I4" when in the original loop it is I3.

Note: the same source describes the moved `ADDI` both as causing "a two-cycle stall" and as having a "three-cycle execution"; these are the same fact (3-cycle latency, which would cost 2 stall slots), and in the scheduled loop those slots are hidden behind the `ADD`, so `BNE` does not stall. The tables and the other source agree on two stalls after `ADDI` in the original loop (C8 and C9).

## Instruction scheduling quiz

This quiz applies the scheduling idea from the previous topic to a short program: fill each stall slot with a later instruction that does not depend on the instruction causing the stall, renaming a register if that is what makes the later instruction independent.

### Setup

The quiz slide lists six instructions, two load-add-store groups that the lecture treats as independent of each other apart from the register name R1:

```mips
LW  R1, 0(R2)    # I1
ADD R1, R1, R3   # I2
SW  R1, 0(R2)    # I3
LW  R1, 0(R4)    # I4
ADD R1, R1, R5   # I5
SW  R1, 0(R4)    # I6
```

Assumptions:

| Instruction | Latency |
|---|---|
| LW | 2 cycles |
| ADD | 1 cycle |
| SW | 1 cycle |

The processor issues strictly one instruction per cycle, in program order, as in the previous topic. An instruction that needs a result not yet produced waits, and everything behind it waits too.

**Quiz:** How many cycles does the program take as written, and how many after the compiler schedules it?

**Answer:** 8 cycles as written, 6 after scheduling. The derivation follows.

### As written: 8 cycles

Each ADD reads R1 straight after the LW that writes it, a read-after-write (RAW) dependence on a 2-cycle instruction. The ADD cannot start until the cycle after the load finishes, so each group loses one cycle.

| Cycle | Instruction | Why |
|---|---|---|
| C1 | I1 `LW R1, 0(R2)` | load starts, result ready at end of C2 |
| C2 | stall | I2 needs R1 from I1 |
| C3 | I2 `ADD R1, R1, R3` | R1 now available |
| C4 | I3 `SW R1, 0(R2)` | R1 from I2 ready after 1 cycle |
| C5 | I4 `LW R1, 0(R4)` | second load starts |
| C6 | stall | I5 needs R1 from I4 |
| C7 | I5 `ADD R1, R1, R5` | R1 now available |
| C8 | I6 `SW R1, 0(R4)` | done |

Six instructions plus two stalls: 6 + 2 = 8 cycles.

### Finding an instruction for the stall

The stall in C2 needs an instruction that does not depend on I1. The second group (I4 to I6) has no true dependence on the first, provided 0(R2) and 0(R4) are different memory locations, which the lecture treats as given: it calls the second load independent of the first three instructions apart from the register R1. The code alone does not show it. If R2 and R4 held the same address, I4's load would depend on I3's store and could not move above it. The obstacle is that the second group reuses R1. Moving I4 above I2 as written would overwrite R1 before I2 and I3 read it (WAR hazards) and would reverse the order of two writes to R1, I2's and I4's (a WAW hazard). These are false dependences: they come from the register name, not from data flow.

The compiler removes them by renaming. The second group gets a register nobody else uses, R10, in its destination and in the later instructions that read it. The source slide describes this as changing I4's target from R1 to R10; I5 and I6 must change with it, or they would read the wrong value. With the groups independent, the compiler interleaves them: I4 moves up to second position, and I3 moves down to fifth.

```mips
LW  R1, 0(R2)      # I1
LW  R10, 0(R4)     # I2'
ADD R1, R1, R3     # I3'
ADD R10, R10, R5   # I4'
SW  R1, 0(R2)      # I5'
SW  R10, 0(R4)     # I6'
```

### Scheduled: 6 cycles

| Cycle | Instruction | Why no stall |
|---|---|---|
| C1 | I1 `LW R1, 0(R2)` | R1 ready at end of C2 |
| C2 | I2' `LW R10, 0(R4)` | independent of I1; R10 ready at end of C3 |
| C3 | I3' `ADD R1, R1, R3` | I1 finished by start of C3 |
| C4 | I4' `ADD R10, R10, R5` | I2' finished by start of C4 |
| C5 | I5' `SW R1, 0(R2)` | I3' finished in C3 |
| C6 | I6' `SW R10, 0(R4)` | I4' finished in C4 |

Both stalls are gone: 8 cycles become 6, a 25% cut in run time. Six cycles for six instructions is also the floor on a one-instruction-per-cycle machine, so no further scheduling helps here.

### What the quiz shows

- Scheduling fills a stall slot by moving up a later instruction that does not depend on the stalling one.
- Often the later instruction only looks dependent because of register reuse. Renaming to a free register turns it into a usable filler. The compiler can do this only while it has free registers, so code with many values live at once limits how much it can rename.
- An in-order processor cannot do this reordering itself; the compiler has to hand it an already-reordered program.

## Scheduling and if conversion

Instruction scheduling, as described in the previous topics, works on straight-line code: the compiler fills a stall slot with a later instruction that does not depend on the stalled one. Real programs have branches, and branches cut the code into separate blocks. This topic looks at how if conversion (the predication technique from Lesson 5) widens the range over which the compiler can schedule.

### The picture

The lecture figure (slide 10-014) shows an `if`/`else` in two forms. On the left is ordinary branching code made of four parts. On the right is the same code after if conversion, laid out as one predicated sequence with no branch.

| Part | Before if conversion | After if conversion |
|---|---|---|
| Upstream code (white) | runs always | runs always |
| `if` block (orange) | runs only when the condition is true | always runs, guarded by predicate `p` |
| `else` block (green) | runs only when the condition is false | always runs, guarded by `!p` |
| Downstream code (white) | runs always | runs always |

In the converted version both the orange and the green instructions execute in order. Each one carries a predicate, so the instructions on the wrong path still run, but their results are thrown away.

### Scheduling before if conversion

With the branch still in place, the compiler can reorder freely inside any single block. It can schedule within the upstream code, within the orange block, within the green block, and within the downstream code.

Moving an instruction across a branch boundary is the hard part. Suppose the compiler takes an instruction from the downstream code and moves it up into the green block to fill a stall there. If the branch then goes to the orange block, the green block never runs, and neither does the moved instruction. The program now behaves differently from the source, which is the one thing a scheduler must not do. An instruction moved into one path of a branch runs only when that path is taken.

Note: one source writes "rescheduling in if schedule" for this case; it means scheduling across the branches before if conversion.

### Scheduling after if conversion

After if conversion the code is a single branch-free sequence and every instruction executes, each under its predicate. Instructions can now move across what used to be the block boundaries without changing the result. Two limits remain: the usual data dependences still fix the order, and a predicated instruction must stay below the instruction that sets its predicate. The lecture lists these moves:

- green block to orange block;
- downstream code into the green block;
- orange block up into the upstream code;
- downstream code all the way up into the upstream code.

Put another way, the compiler can schedule within each block, between consecutive blocks (for example, upstream and orange), and across the two former branch paths, and the program stays correct.

### Why this matters

If conversion has two payoffs. The first, from Lesson 5, is that it removes a branch that would otherwise need prediction and could be mispredicted. The second is the one covered here: by merging several small blocks into one large block, it gives the scheduler many more candidate instructions for filling stall cycles. Each small block on its own may contain nothing independent to move into a stall; the merged block is more likely to.

The obvious next question is whether the same trick works for the branch at the bottom of a loop. It does not, for reasons covered in the next topic.

## If conversion for a loop

The previous topic ended on the branch at the bottom of a loop. This topic shows why if conversion does not help there.

### The loop and its stalls

The example is the same array-update loop as in instruction scheduling, written with the register names the rest of the lesson uses:

```mips
Loop:
  LW   R2, 0(R1)
  ADD  R2, R2, R3
  SW   R2, 0(R1)
  ADDI R1, R1, 4
  BNE  R1, R5, Loop
```

For this slide the lecture assumes each instruction takes 2 cycles to produce its result, on the same simple in-order processor that issues one instruction per cycle. A consumer placed right after its producer therefore waits one cycle. Three pairs are back to back: LW then ADD (R2), ADD then SW (R2), ADDI then BNE (R1). SW produces no register and BNE is last, so they cause no stalls.

The slide draws the loop before scheduling on the left and after scheduling on the right, with a magenta arrow at each stall. In table form:

| Cycle | Before scheduling | After scheduling |
|---|---|---|
| C1 | LW R2, 0(R1) | LW R2, 0(R1) |
| C2 | stall (needs R2) | ADDI R1, R1, 4 |
| C3 | ADD R2, R2, R3 | ADD R2, R2, R3 |
| C4 | stall (needs R2) | stall (needs R2) |
| C5 | SW R2, 0(R1) | SW R2, -4(R1) |
| C6 | ADDI R1, R1, 4 | BNE R1, R5, Loop |
| C7 | stall (needs R1) | |
| C8 | BNE R1, R5, Loop | |

Before scheduling: 5 instructions plus 3 stalls, 8 cycles per iteration. Scheduling moves ADDI into the slot after LW, since it does not depend on the load. SW now runs after R1 has been incremented by 4, so its offset changes from 0 to -4 to keep addressing the same element. ADDI issues in C2 and its result is ready from C4, so both SW in C5 and BNE in C6 read the new R1 in time. That leaves 6 cycles per iteration with one stall.

The remaining stall in C4 cannot be filled from inside the iteration. SW needs R2 from ADD, and BNE has to stay at the end. The only independent work left is in the next iteration, on the far side of BNE.

### Why if conversion does not fit

In principle, if conversion could remove BNE: predicate the next iteration's instructions and pull them up into the stall slot. The catch is that each iteration needs its own new predicate, and a million-iteration loop would need a million of them. There is a second cost. If future iterations run under predicates, the processor executes them whether or not they are needed. A loop that sometimes runs a million times and sometimes once would have close to a million predicated-off iterations executing for nothing, which is very slow. Loops are therefore not if-converted.

Note: the "each instruction takes 2 cycles" assumption looks like a slip at first, because the scheduling quiz gives ADD 1 cycle. Recomputing shows it is consistent: it yields exactly the 3 stalls before and 1 stall after that the sources report, and a 1-cycle ADD would give only 1 stall before scheduling. It differs from the earlier scheduling example, where ADD and ADDI took 3 cycles and caused two stalls each.

### What to do instead

The goal stays the same: bring work from future iterations up into the current one so the scheduler has more independent instructions. The technique that does this without predicates is loop unrolling, covered next.

## Loop unrolling

If conversion cannot remove a loop branch, because every iteration would need its own predicate. The loop-friendly way to pull work up from future iterations is **loop unrolling**: the compiler copies the loop body so that one pass through the loop does the work of several original iterations, then fixes the indexing so the copies touch different elements.

### The starting loop

The running example adds a constant `s` to every element of an array:

```c
for (i = 1000; i != 0; i--)
    a[i] = a[i] + s;
```

It compiles to five instructions per iteration:

```mips
Loop:
    LW   R2, 0(R1)      # load a[i]; R1 points to a[i]
    ADD  R2, R2, R3     # add s, held in R3
    SW   R2, 0(R1)      # store a[i]
    ADDI R1, R1, -4     # i--: move the pointer back one 4-byte word
    BNE  R1, R5, Loop   # repeat until R1 reaches the address of a[0], held in R5
```

The slide shows exactly this pair: the C loop above and its five-instruction assembly.

This version counts down, so the pointer moves back by 4 each pass; the loops in the scheduling topics moved forward by 4. The direction does not matter to any of the techniques, but it flips the sign of the store offset fix-ups: from here on, moving the ADDI above a store turns `0(R1)` into `4(R1)`, not `-4(R1)`.

### Unrolling once in C

Unrolling once means each pass also does the work of the next iteration. Copying the body verbatim is wrong:

```c
for (i = 1000; i != 0; i--) {
    a[i] = a[i] + s;
    a[i] = a[i] + s;    /* same element twice */
}
```

This adds `s` to `a[i]` twice and still runs 1000 passes. The correct version indexes the second copy at the next element and steps the counter by 2:

```c
for (i = 1000; i != 0; i = i - 2) {
    a[i]   = a[i]   + s;
    a[i-1] = a[i-1] + s;
}
```

The loop now runs 500 passes, each doing twice the original work. The second slide shows this index adjustment from the duplicated body to the `a[i]`, `a[i-1]` version.

### Unrolling once in assembly

The assembly follows the same three steps.

| Step | Change | Body after the step |
|---|---|---|
| 1 | Duplicate LW/ADD/SW | Both copies use `0(R1)`; ADDI is still -4 |
| 2 | Point the second copy at `a[i-1]` | Second LW and SW use `-4(R1)`; ADDI is still -4 |
| 3 | Step the pointer by two elements | ADDI becomes `R1, R1, -8` |

The finished loop has 8 instructions: 6 that do work, plus one ADDI and one BNE.

```mips
Loop:
    LW   R2, 0(R1)      # a[i]
    ADD  R2, R2, R3
    SW   R2, 0(R1)
    LW   R2, -4(R1)     # a[i-1]
    ADD  R2, R2, R3
    SW   R2, -4(R1)
    ADDI R1, R1, -8     # i = i - 2
    BNE  R1, R5, Loop
```

Two further slides show steps 2 and 3 in turn. The listing after step 2 is a deliberate halfway point, not a working loop. With offsets 0 and -4 but the pointer still moving by only 4 bytes, the pass that handles `a[i]` and `a[i-1]` is followed by a pass that handles `a[i-1]` and `a[i-2]`, so `a[999]` down to `a[1]` each get `s` added twice, and the last pass also writes `a[0]`, which the original loop never touches. Step 3 fixes that.

The recipe, then: copy the work, adjust the offsets of the copies, and adjust the loop counter update and branch to match. The C loop's `i != 0` test becomes the comparison of R1 against the address of `a[0]` in R5, so only the ADDI needs a new constant.

### Counting copies

"Unrolled n times" means the body holds n + 1 copies of the original work.

| Unroll level | Copies of the work per pass | Passes for 1000 elements |
|---|---|---|
| 0 (original loop) | 1 | 1000 |
| 1 | 2 | 500 |
| 2 | 3 | 333 full passes; the 334th overruns past `a[1]` unless the leftover element is handled separately |
| 3 | 4 | 250 |

The original loop is unrolled zero times, not once. Mixing up the number of copies with the unroll level is the easy mistake here. The unroll-twice row also hints at a problem: 1000 is not a multiple of 3, which is one of the downsides covered later.

What unrolling buys, fewer instructions executed and more instructions for the scheduler to reorder, is the subject of the next topics.

## Unrolling benefit: fewer instructions

The first payoff of loop unrolling is that the program executes fewer instructions in total. The work per element does not shrink; what shrinks is the bookkeeping around it.

### Loop overhead

Every pass through a loop ends with instructions that exist only to keep the loop going: one that updates the index or pointer, and one that branches back to the top. These are the **loop overhead**. In the running example from the loop unrolling topic (`a[i] = a[i] + s` for 1000 elements), the loop body loads an array element with `LW`, adds `R3` to it with `ADD`, and stores it back with `SW`. The overhead instructions are `ADDI R1,R1,-4` (which steps the array pointer back one 4-byte word) and `BNE R1,R5,Loop` (which jumps back until the pointer reaches its end value).

Unrolling once puts two copies of the useful work in each pass. The loop then makes half as many passes, so the overhead pair runs half as often.

Note: one source calls the overhead instructions "ADD and BNE". The pointer update in the assembly is `ADDI`, an add with an immediate operand. The sources mean the same instruction.

### Counting instructions

The figure for this part puts the two versions of the loop side by side. In text form:

| Original loop (1000 passes) | Unrolled once (500 passes) |
|---|---|
| `LW R2,0(R1)` | `LW R2,0(R1)` |
| `ADD R2,R2,R3` | `ADD R2,R2,R3` |
| `SW R2,0(R1)` | `SW R2,0(R1)` |
| `ADDI R1,R1,-4` | `LW R2,-4(R1)` |
| `BNE R1,R5,Loop` | `ADD R2,R2,R3` |
| | `SW R2,-4(R1)` |
| | `ADDI R1,R1,-8` |
| | `BNE R1,R5,Loop` |

The useful work per element is the load, the add of `R3` (the value `s`), and the store: three instructions. The original loop adds the two overhead instructions to each element, for 5 per pass. The unrolled loop has two elements' worth of work (6 instructions) plus one overhead pair (2 instructions), for 8 per pass.

Step by step:

1. Original: 5 instructions per pass x 1000 passes = 5000 instructions.
2. Unrolled once: 8 instructions per pass x 500 passes = 4000 instructions.
3. Saved: 5000 - 4000 = 1000 instructions, which is exactly 500 skipped `ADDI`s plus 500 skipped `BNE`s.
4. Relative reduction: 1000 / 5000 = 20%.

The useful work is unchanged at 3 x 1000 = 3000 instructions in both versions. Overhead falls from 2 x 1000 = 2000 to 2 x 500 = 1000. Unrolling further would keep shaving the overhead, with diminishing returns: the 3000 instructions of real work stay put.

### Why fewer instructions means less time

The iron law of performance splits CPU (central processing unit) execution time into three factors:

```
CPU execution time = (number of instructions) x (CPI) x (clock cycle time)
```

Apply the law to unrolling:

- Clock cycle time is a property of the processor and does not change because the compiler rearranged a loop.
- CPI may or may not change. That depends on how the processor overlaps the instructions, and is the subject of the next topics.
- The instruction count drops by 20%, and this is the direct, guaranteed effect of unrolling.

If CPI and cycle time held still, a 20% cut in instructions would be a 20% cut in execution time. Whether CPI actually holds still is a separate question, and it turns out to depend on scheduling.

## Unrolling benefit: CPI of the original and scheduled loop

Fewer instructions is the first benefit of loop unrolling. The second is a lower CPI. Before unrolling enters the picture, it helps to measure the CPI of the original loop on a concrete machine, and then the CPI of the same loop after compiler instruction scheduling. Those two numbers are the baseline that the unrolled versions in the next topic are compared against.

### The machine

- 4-issue, in-order: each cycle it looks at the next four instructions in program order and issues as many of them as it can. An instruction cannot issue ahead of an older one that is still waiting.
- Perfect branch prediction: the first instruction of the next iteration can issue in the same cycle as the current iteration's branch.
- In this analysis every result is ready one cycle later, so a dependent instruction issues in the cycle after its producer. This is simpler than the latencies used in the instruction scheduling topic, where LW was followed by one stall cycle and ADD and ADDI by two each.

### Original loop: CPI 3/5

```mips
Loop:
  LW   R2, 0(R1)     # I1
  ADD  R2, R2, R3    # I2
  SW   R2, 0(R1)     # I3
  ADDI R1, R1, -4    # I4
  BNE  R1, R5, Loop  # I5
```

- C1: I1 issues. I2 needs R2 from I1, so it waits.
- C2: I2.
- C3: I3 (needs R2 from I2). I4 does not depend on I3, so it issues alongside.
- C4: I5 (needs R1 from I4). With perfect prediction, the next iteration's I1 issues in C4 too.
- C5: next I2. C6: next I3 and I4. C7: next I5 and the third I1.

The figure is a grid with one column per cycle and one row per instruction. In table form:

| Instruction | C1 | C2 | C3 | C4 | C5 | C6 | C7 |
|---|---|---|---|---|---|---|---|
| LW R2,0(R1) | x | | | x | | | x |
| ADD R2,R2,R3 | | x | | | x | | |
| SW R2,0(R1) | | | x | | | x | |
| ADDI R1,R1,-4 | | | x | | | x | |
| BNE R1,R5,Loop | | | | x | | | x |

A new iteration starts every 3 cycles (C1, C4, C7). The very first LW sits in a cycle of its own, but in steady state each 5-instruction iteration costs 3 cycles: CPI = 3/5 = 0.6.

### Scheduled loop: CPI 2/5

The compiler looks for an instruction it can move. I1 to I2 to I3 is a strict chain through R2, and BNE must stay last for correctness. ADDI is the only instruction that can move, so it goes up right after the load. The store now runs after R1 has been decremented by 4, so its offset changes from 0 to 4 to address the same element:

```mips
Loop:
  LW   R2, 0(R1)     # I1
  ADDI R1, R1, -4    # I2'
  ADD  R2, R2, R3    # I3'
  SW   R2, 4(R1)     # I4'
  BNE  R1, R5, Loop  # I5
```

- C1: I1 and I2' issue together. I2' does not need I1's result. It overwrites R1, which I1 reads, but I1 reads R1 as it issues in the same cycle, so this WAR dependence does no harm.
- C2: I3' (needs R2 from I1).
- C3: I4' (needs R2 from I3'). I5's R1 has been ready since C2 (I2' issued in C1), but in-order issue keeps it behind I4', so it also issues in C3. The next iteration's I1 and I2' join them, which fills all four slots.
- C4: next I3'. C5: next I4' and I5, plus the third I1 and I2'.

| Instruction | C1 | C2 | C3 | C4 | C5 |
|---|---|---|---|---|---|
| LW R2,0(R1) | x | | x | | x |
| ADDI R1,R1,-4 | x | | x | | x |
| ADD R2,R2,R3 | | x | | x | |
| SW R2,4(R1) | | | x | | x |
| BNE R1,R5,Loop | | | x | | x |

Iterations now start every 2 cycles (C1, C3, C5): CPI = 2/5 = 0.4, down from 0.6. The gain comes from moving ADDI off the critical path. In the original loop the branch waited on ADDI, and in-order issue kept ADDI behind the instructions ahead of it: behind ADD in C1 and behind SW in C2, since SW waited on ADD's result. ADDI could not issue until C3. In the scheduled loop ADDI issues in C1 and R1 is ready by C2, so the branch and the next load can overlap with the store.

The loop is still 5 instructions per element, so this improvement is pure CPI. Scheduling one element per iteration has also run out of moves: only ADDI was free to move.

Note: one set of notes calls the not-unrolled baseline the "original/unrolled loop"; it is the original loop, not unrolled. Another gives the before-and-after CPI only in a figure; the numbers above come from the other two sources, which agree.

## CPI of the unrolled loop, with and without scheduling

The machine is the same as in the previous topic: a 4-issue in-order processor that looks at the next four instructions each cycle and issues them in program order, stopping at the first one whose operands are not ready, with perfect branch prediction. In this model a dependent instruction can issue one cycle after its producer. The baseline CPI values are 3/5 = 0.6 for the original loop and 2/5 = 0.4 for the original loop after scheduling.

### Unrolled once, not scheduled

The once-unrolled loop has two LW/ADD/SW groups, one ADDI and one BNE:

```mips
Loop:
  LW   R2, 0(R1)    # I1
  ADD  R2, R2, R3   # I2
  SW   R2, 0(R1)    # I3
  LW   R2, -4(R1)   # I4
  ADD  R2, R2, R3   # I5
  SW   R2, -4(R1)   # I6
  ADDI R1, R1, -8   # I7
  BNE  R1, R5, Loop # I8
```

Cycle by cycle:

| Cycle | Issues | Why the next instruction waits |
|---|---|---|
| C1 | I1 | I2 needs R2 from I1 |
| C2 | I2 | I3 needs R2 from I2 |
| C3 | I3, I4 | I4 is independent of I3; I5 needs R2 from I4 |
| C4 | I5 | I6 needs R2 from I5 |
| C5 | I6, I7 | I7 is independent; I8 needs R1 from I7 |
| C6 | I8, next I1 | perfect prediction lets the next LW issue with the branch |

The next iteration's I1 issues in C6, five cycles after the first I1 in C1. That is 5 cycles per 8 instructions, CPI = 5/8 = 0.625, slightly worse than the 0.6 baseline. Each half of the body is still a serial LW, ADD, SW chain through R2, so unrolling alone exposes no new parallelism.

The sources describe this result differently. One says unrolling without scheduling brings little gain; another says there is no CPI gain but a net gain from fewer instructions. Both hold, and the iron law (execution time = instructions x CPI x cycle time) settles it. For 1000 array elements:

| Loop | Iterations | Cycles per iteration | Total cycles |
|---|---|---|---|
| Original | 1000 | 3 | 3000 |
| Unrolled, not scheduled | 500 | 5 | 2500 |

The unrolled loop runs 2500 cycles instead of 3000. CPI rose slightly, but the instruction count fell from 5000 to 4000, and the count wins.

The lecture says "slightly lower" for 0.625 against 0.6. The number is slightly higher, and the lecture's own conclusion, that the CPI has not improved, matches that.

### Unrolled once and scheduled

With twice as many instructions in the body, the compiler has more to reorder. It renames the second copy's register from R2 to R10, so the two loads no longer share a destination. It hoists the second LW and both ADDs, moves the ADDI up, and fixes the store offsets for the earlier decrement of R1:

```mips
Loop:
  LW   R2, 0(R1)    # I1
  LW   R10, -4(R1)  # I2'  second element, renamed to R10
  ADD  R2, R2, R3   # I3'
  ADD  R10, R10, R3 # I4'
  ADDI R1, R1, -8   # I5'  loop overhead, now early
  SW   R2, 8(R1)    # I6'  0 + 8: undoes the -8
  SW   R10, 4(R1)   # I7'  -4 + 8 = 4
  BNE  R1, R5, Loop # I8
```

The store offsets follow from the decrement: the first element sat at 0(R1) and the second at -4(R1) before the ADDI. After R1 drops by 8, the same addresses are 8(R1) and 4(R1).

| Cycle | Issues | Why the next instruction waits |
|---|---|---|
| C1 | I1, I2' | the loads are independent; I3' needs R2 from I1 |
| C2 | I3', I4', I5' | each needs only a load from C1, or nothing |
| C3 | I6', I7', I8, next I1 | stores need the ADD results and R1 from I5'; four slots now full |
| C4 | next I2', next I3' | I2' waited because C3 already issued four; next I4' needs R10 from I2' |

The first iteration is short: the next I1 already issues in C3, two cycles after C1. In C4 the next I3' can issue with I2', but I4' needs R10 from I2' and waits for C5 together with I5'. I6', I7', I8 and the following I1 then issue in C6, three cycles after C3, so each iteration after the first takes 3 cycles. The steady state is 3 cycles for 8 instructions: CPI = 3/8 = 0.375.

Note: one source copies a paragraph from the unscheduled analysis into this one, claiming I1 to I3 issue in C1 to C3 in sequence. That is wrong here: I1 and I2' share C1 and I3' issues in C2.

Note: the same source says I6' waits until C3 because of R1 from I5'. I6' also needs R2 from I3', which issued in C2. Both inputs are ready in C3, so the cycle is right; the explanation leaves one dependence out.

### Summary

| | Not scheduled | Scheduled |
|---|---|---|
| Not unrolled | 0.600 | 0.400 |
| Unrolled once | 0.625 | 0.375 |

Total cycles for 1000 elements are 3000, 2000, 2500 and 1500 in the order original, scheduled, unrolled, unrolled and scheduled. These totals use the steady-state cycles per iteration and ignore start-up and drain, which change them by a cycle or two. The combination halves the original time.

On CPI alone, unrolled and scheduled beats scheduled only slightly (0.375 against 0.4); the larger benefit is getting that CPI on 4000 instructions instead of 5000. Unrolling cuts the instruction count and hands the scheduler more independent instructions; scheduling turns them into a lower CPI. Unrolling more times gives the scheduler still more material. For example, unrolled three times there are four independent loads, four independent adds and four independent stores, each group able to proceed in the same cycle. Under the iron law, execution time drops through both factors, with cycle time unchanged.

## Loop unrolling quiz

**Quiz:** The loop below sums the elements of an array into R3. R2 walks the array, R4 holds the end address.

```mips
Loop:
  LW   R1, 0(R2)     # I1
  ADD  R3, R3, R1    # I2
  ADDI R2, R2, 4     # I3
  BNE  R2, R4, Loop  # I4
```

The processor runs in order and starts at most one instruction per cycle. LW takes 3 cycles, and both add instructions (ADD and ADDI) take 2 cycles. BNE closes the loop. A dependent instruction can start 3 or 2 cycles after its producer starts. How many cycles do 1000 iterations take (a) after compiler instruction scheduling alone, and (b) after scheduling the loop unrolled once?

**Answer:** (a) 5000 cycles, (b) 3500 cycles. The unscheduled loop, for reference, takes 7000. The source shows an answer slide (image 10-036A); the solution itself comes from the course's video notes, since the solution video was not published. The working below follows those notes.

### Baseline: no scheduling

I2 needs R1 from the load, so it waits until cycle 4 (C4). I3 starts the next cycle. I4 needs R2 from I3, which started at C5, so it waits until C7. The next iteration's load starts at C8.

| Instruction | starts in | waits on |
|---|---|---|
| I1 LW | C1 | |
| I2 ADD | C4 | R1 from I1 (C1 + 3) |
| I3 ADDI | C5 | in-order slot after I2 |
| I4 BNE | C7 | R2 from I3 (C5 + 2) |
| next I1 | C8 | |

That is 7 cycles per iteration for 4 instructions: cycles C2, C3 and C6 start nothing. For 1000 iterations, 7 x 1000 = 7000 cycles.

### (a) Scheduling without unrolling

The compiler moves the ADDI up into the slot right after the load. This is legal: the load has already read R2, and BNE still sees the incremented R2.

```mips
Loop:
  LW   R1, 0(R2)     # I1
  ADDI R2, R2, 4     # I2'
  ADD  R3, R3, R1    # I3'
  BNE  R2, R4, Loop  # I4
```

| Instruction | starts in | waits on |
|---|---|---|
| I1 LW | C1 | |
| I2' ADDI | C2 | nothing |
| I3' ADD | C4 | R1 from I1 (C1 + 3) |
| I4 BNE | C5 | R2 ready at C4, but in order after I3' |
| next I1 | C6 | |

The ADDI fills one empty cycle and its result is ready before BNE needs it, removing the second wait. One empty cycle, C3, remains because nothing independent is left to put between the load and its use. That is 5 cycles per iteration, 5 x 1000 = 5000 cycles.

### (b) Scheduling with the loop unrolled once

Each pass now handles two elements, so only 500 passes are needed. The second load writes a different register, R8, so it does not depend on the first, and the pointer advances by 8.

```mips
Loop:
  LW   R1, 0(R2)     # I1
  LW   R8, 4(R2)     # I2''
  ADD  R3, R3, R1    # I3''
  ADDI R2, R2, 8     # I4''
  ADD  R3, R3, R8    # I5''
  BNE  R2, R4, Loop  # I6''
```

| Instruction | starts in | waits on |
|---|---|---|
| I1 LW | C1 | |
| I2'' LW | C2 | nothing |
| I3'' ADD | C4 | R1 from I1 (C1 + 3) |
| I4'' ADDI | C5 | in-order slot after I3'' |
| I5'' ADD | C6 | R3 from I3'' (C4 + 2); R8 was ready at C5 |
| I6'' BNE | C7 | R2 from I4'' (C5 + 2) |
| next I1 | C8 | |

C3 is again the only empty cycle. That is 7 cycles per pass for 6 instructions, and 7 x 500 = 3500 cycles. Measured per original iteration, the cost falls from 7 to 5 to 3.5 cycles, a 2x speedup over the unscheduled loop.

Note: the source writes I5'' as `ADD R8, R3, R1`, which adds the first element a second time and throws the result into R8. The second element is only accumulated by `ADD R3, R3, R8`. The timing is the same either way, since both versions wait on R3 from I3''.

Note: the source labels 7000, 5000 and 3500 as "total instructions". They are cycle counts; the instruction counts are 4000, 4000 and 3000.

Note: the source also describes an "initial three-cycle cost" after the first load in the unscheduled case and a one-cycle cost in the scheduled cases, as if it were extra startup time. It is not. Those are the empty cycles inside each iteration, and the per-iteration counts of 7, 5 and 7 already include them. The totals multiply the per-iteration count by the number of iterations and ignore the last few cycles while the final branch completes.

## Unrolling downsides

Loop unrolling cuts the instruction count and gives the instruction scheduler more instructions to reorder, which lowers CPI. That makes it tempting to unroll every loop as far as possible. The lecture lists three reasons not to. The lecture slide for this part shows a loop before and after unrolling, as an illustration of code bloat, alongside the three downsides.

### 1. Code bloat

Unrolling makes the compiled code larger. Each extra copy of the loop body adds the body's instructions again; only the loop overhead (the counter update and the branch) stays at one copy. The growth scales with the unroll count: unrolling twice adds more than unrolling once, three times more again, and so on.

A worked example uses the array-update loop from the loop unrolling topic. Its body has 3 instructions (LW, ADD, SW) and its overhead has 2 (ADDI, BNE):

| Unrolled | Copies of the body | Instructions in the loop |
|---|---|---|
| not unrolled | 1 | 3 + 2 = 5 |
| once | 2 | 2 x 3 + 2 = 8 |
| twice | 3 | 3 x 3 + 2 = 11 |
| three times | 4 | 4 x 3 + 2 = 14 |

The dynamic instruction count goes down (8 x 500 = 4000 instead of 5 x 1000 = 5000), but the static code size, the number of instructions the program occupies in memory, goes up. "Code bloat" refers to the static size.

Note: the lecture's own figure uses a generic loop of 4 instructions: a 3-instruction body and a branch. Unrolling once copies the body and keeps one branch, so the loop grows from 4 to 3 + 3 + 1 = 7 instructions. That is 3.5 executed instructions per original iteration instead of 4, but the code in memory is 7 instructions instead of 4. The loops used elsewhere in this lesson give different counts (5 to 8 for the array-update loop, 4 to 6 for the quiz loop) because their bodies and overhead differ.

### 2. Unknown iteration count

Unrolling assumes the compiler knows how many iterations the loop runs. A `for (i = 1000; i != 0; i--)` loop runs exactly 1000 times, so unrolling once gives exactly 500 passes. A `while` loop whose exit condition depends on data computed at run time has no such count. The loop might need to stop after the first copy of the body inside an unrolled pass, and the unrolled code checks the exit condition only once per pass, at the branch at the end. Running the remaining copies would do work the original program never did.

### 3. Iteration count not a multiple of N

Let N be the number of iterations each unrolled pass performs (unrolling once gives N = 2, unrolling twice gives N = 3). One source defines N as the number of unrolls; read literally, unrolling once would give N = 1 and every count would divide evenly, so N here counts the copies of the body per pass. Even with a known count, the count may not divide evenly by N. With 1000 iterations and N = 3, the loop needs 333 full passes (999 iterations) plus 1 leftover iteration. Running the 334th pass in full would update 1002 elements, two of which (`a[0]` and `a[-1]`) the original loop never touches, and the counter would then skip from 1 to -2, past the `i != 0` exit test, so the loop would not stop at all. The code needs extra logic to leave the loop partway through the last pass. The same problem appears in an odd iteration count with N = 2.

Downsides 2 and 3 have the same shape: the loop has to exit early, before the rest of the unrolled body runs, and the plain unrolled code has no place to do that.

### Fixes are out of scope

Compilers do handle early exit from unrolled loops. The course does not cover how; it leaves the techniques to an advanced compiler course. For this lesson the takeaway is that unrolling trades code size and some complexity for fewer executed instructions and better scheduling, and the trade is not always worth it.

## Function call inlining and its downside

Function call inlining is a compiler optimization whose benefits resemble those of loop unrolling. The compiler takes the body of a function and copies it directly into the caller at the call site, so the call never happens.

### What a call costs

A call to a function normally runs this sequence:

1. The caller does its upstream work.
2. The caller places the parameters in the registers the calling convention prescribes, for example argument registers A0 and A1, sometimes with stack pushes and pops.
3. A CALL instruction transfers control to the function (the green arrows in the lecture figure).
4. The function body runs. In the lecture figure the body is a single instruction, `ADD RV, A0, A1`, which leaves its result in the return value register (RV). A function may also first load its own parameters, for example from the stack.
5. A RET instruction returns to the caller.
6. After the return, the caller often copies the return value out of RV into the register it wants, for example RV to R7.
7. The caller does its downstream work.

Steps 2, 3, 5 and 6, and any parameter loads inside step 4, do no useful work for the program. They exist only because the code lives in a separate function.

### The inlined version

In the second lecture figure the same function is inlined. The parameter setup, CALL and RET disappear, and the body becomes one instruction in the caller that works on the caller's own registers: `ADD R7, R7, R8`.

| | Before inlining | After inlining |
|---|---|---|
| Parameter setup | move values into A0, A1 | none |
| Transfer | CALL, then RET | none |
| Body | `ADD RV, A0, A1` | `ADD R7, R7, R8` |
| Result handling | copy RV to R7 | none, the ADD writes R7 directly |

### Benefits

Inlining improves two of the three terms of the iron law, execution time = (number of instructions) x (CPI) x (cycle time):

- Fewer instructions. The CALL, the RET, the parameter setup, any parameter loads inside the function and the copy of the return value are gone.
- Lower CPI. Without inlining, the compiler schedules three separate regions: the code before the call, the function body, and the code after the call. It cannot move instructions across the call boundary. After inlining these merge into one region, so the scheduler has more candidate instructions to reorder into stall slots.

The net effect is a shorter execution time. The gain is largest for small functions, for two reasons. Their call and return overhead is large relative to the useful work in the body, so it is not amortized. And a small body offers almost nothing to reorder on its own, so merging it with the surrounding code is where its scheduling opportunities come from.

### Downside: code bloat

As with loop unrolling, the main cost is code bloat. A function exists once in the program; an inlined body is replicated at every call site.

The lecture example is a function `FUNC` of 10 instructions followed by a RET, called twice by the program:

| | Static count (instructions in the program) |
|---|---|
| Before inlining: body | 10 |
| Before inlining: RET | 1 |
| Before inlining: two CALL instructions | 2 |
| Before inlining: total | 13 |
| After inlining: body copied at each of 2 call sites, 2 x 10 | 20 |

In the program text, inlining removed 3 overhead instructions (one RET and two CALLs) and added a second copy of the 10-instruction body, so the static program grew from 13 to 20 instructions. At run time the saving is larger: each call executed both a CALL and a RET, so a run through both calls drops from 24 executed instructions (2 CALLs, 2 x 10 body, 2 RETs) to 20. In general, inlining a body of B instructions at k call sites gives roughly k x B instructions instead of B + 1 + k. With a function called from hundreds of places, the growth is not small.

### Choosing what to inline

The compiler should inline judiciously, not every function at every call. Small functions are the good candidates. A rough way to apply this (not stated in the lecture): inline a function when its body is shorter than the instructions it replaces, meaning the parameter setup plus the CALL and RET. If every call site is inlined and the original function is dropped, inlining then shrinks the code as well as speeding it up. For a large body, the replicated code outweighs the overhead saved.

One set of notes also says inlined functions probably should not be called often. A reasonable reading (not stated in the lecture): that holds for the number of call sites, which drives code size. It does not hold for how often a call executes at run time: a call inside a hot loop is where removing the overhead pays the most.

## Function call inlining quiz

The quiz compares the cycle count of a short program with and without function call inlining, with compiler instruction scheduling applied in both cases. The quiz slide shows the program; two answer slides show the per-cycle schedules for each case, reproduced as tables below.

### Setup

The caller loads an argument, calls a function and stores the result:

```mips
LW   A0, 0(R1)    # I1: load the argument into A0
CALL AddSq        # I2
SW   RV, 0(R2)    # I3: store the return value

AddSq:
  MUL A0, A0, A0  # IA: square the argument
  ADD RV, A0, A1  # IB: add the second argument, result in RV
  RET             # IC
```

A0, A1, RV, CALL and RET are as in the previous topic; MUL is multiply. The source lists only latencies; the schedules below assume one instruction issued per cycle, in order, as in the loop unrolling quiz. Latencies:

| instruction | cycles |
|---|---|
| LW, CALL, RET | 2 |
| SW, ADD | 1 |
| MUL | 3 |

**Quiz:** How many cycles does the program take with instruction scheduling only? How many with function call inlining plus scheduling?

**Answer:** 10 cycles without inlining and 7 with inlining. Scheduling helps in neither case: each case is a dependency chain, and in the non-inlined case nothing can move across the CALL or the RET, so the 3-cycle saving comes entirely from removing CALL and RET.

### Without inlining: 10 cycles

The caller has nothing to reorder. The SW needs RV, which exists only after the call returns, and nothing can move across the CALL. The function body is a chain too: ADD needs the squared A0 from MUL, and RET ends the function. The schedule, by start cycle:

| instruction | starts | busy through | reason for the start cycle |
|---|---|---|---|
| I1 LW | C1 | C2 | first instruction |
| I2 CALL | C2 | C3 | next issue slot; does not need A0 |
| IA MUL | C4 | C6 | the CALL has finished; A0 has been ready since C3 |
| IB ADD | C7 | C7 | needs the MUL result |
| IC RET | C8 | C9 | follows ADD |
| I3 SW | C10 | C10 | runs after the RET returns |

The program ends in cycle 10.

Note: one source says each main-program instruction takes 2 cycles; SW is specified as 1 cycle. The count is still 10 because SW is the last instruction and finishes in the cycle it starts.

### With inlining: 7 cycles

Inlining copies the function body into the caller and drops CALL and RET. The argument and return registers become ordinary registers:

| before inlining | after inlining |
|---|---|
| A0 | R3 |
| A1 | R4 |
| RV | R5 |

```mips
LW  R3, 0(R1)     # I1'
MUL R3, R3, R3    # I2'
ADD R5, R3, R4    # I3'
SW  R5, 0(R2)     # I4'
```

The four instructions form one dependency chain through R3 and then R5, so scheduling still has nothing to move:

| instruction | starts | busy through |
|---|---|---|
| I1' LW | C1 | C2 |
| I2' MUL | C3 | C5 |
| I3' ADD | C6 | C6 |
| I4' SW | C7 | C7 |

The program ends in cycle 7.

Note: one source introduces the 7-cycle result as the case "without" inlining. It is the case with inlining.

### Where the 3 cycles go

Compare the start cycles of the matching instructions. Removing the CALL lets the MUL start in C3 instead of C4, so the ADD moves from C7 to C6: 1 cycle saved. Removing the RET lets the SW start right after the ADD, in C7 instead of C10: 2 more cycles saved. That is 3 cycles in total. The two removed instructions take 4 cycles between them, but the CALL overlaps the second cycle of the LW, so 1 of those cycles was already hidden.

The example is small enough that reordering never enters into it. In larger functions, inlining also merges the code before, inside and after the call into one region, which gives the scheduler more independent instructions to work with. Here the gain is the call overhead alone.

## Software pipelining, trace scheduling, outro

The lesson closes with two more compiler techniques for raising IPC. They get a short subsection each here; an advanced compilers course covers them properly. The summary figure for this part names the two techniques. The table below summarizes them from the lesson text.

| Technique | What the compiler does | What it buys |
|---|---|---|
| Software pipelining | Schedules a loop as a pipeline of stages, overlapping work from different iterations | A benefit close to loop unrolling, without much code growth |
| Trace scheduling | Merges the common path through branchy code into one branch-free block and schedules across it | More independent instructions in one block, as with if conversion but over a longer stretch |

### Software pipelining

Treat the loop body as a pipeline: each iteration passes through stages (load, compute, store), and in any given cycle different stages belong to different iterations. The compiler reorders independent instructions across iteration boundaries so the processor has more work to issue each cycle and the pipeline stays fuller, while the loop still computes the same result.

As an illustration with the lesson's loop (LW, ADD, SW, then the pointer update and branch), a steady-state pass could store the result of iteration i, add for iteration i+1 and load for iteration i+2. The load, add and store of one iteration now sit in different passes, far enough apart that the load and add latencies are hidden. The pointer update still has to be placed early in the pass, as in the instruction scheduling section, or the stall before the branch remains. Unrolling gets a similar effect by copying the body; software pipelining gets it by rearranging one copy, which is why the code stays close to its original size.

Within one rescheduled pass the instructions belong to different iterations, so none depends on another in that pass; each depends on an instruction from an earlier pass. The dependencies are not removed, only spaced far enough apart that they stop causing stalls.

### Trace scheduling

Trace scheduling is if conversion extended (one source calls it "if conversion on steroids"). Where if conversion predicates a single branch, trace scheduling looks at code with many branches, picks the common path (the trace), and combines that path into one block with the branches between its pieces removed. The compiler can then schedule instructions freely across the whole block, much as the scheduling and if conversion section described for if-converted code.

Removing the branches is only safe on the common path, so the compiler inserts checks into the trace. When a check finds that execution has actually left the common path, control goes to fix-up code that undoes or completes whatever the trace did out of order and then runs the off-path code correctly. The bet is that the common path is common enough for the occasional fix-up to be cheaper than scheduling around every branch. Leaving the trace costs twice: the off-trace code is not scheduled as well as the trace was, and the compensation code has to run first. After the off-trace block runs, the next block of the common path has to run again outside the trace, because the trace's copy of it was interleaved with the blocks before it. Only then does control jump to the code that follows the trace.

### Lesson outro

The techniques in this lesson (tree height reduction, instruction scheduling, if conversion, loop unrolling, function call inlining, and the two above) all help the compiler produce code that suits processors with branch prediction, out-of-order execution and several instructions per cycle. The next lesson turns this around: a processor that keeps its hardware simple and leans on the compiler to find the parallelism.
