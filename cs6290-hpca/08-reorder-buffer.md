# Lesson 08 - Reorder Buffer

## Exceptions and branch mispredictions in out-of-order execution

Lesson 7 showed that reordering instructions buys a lot of performance. The catch is that real programs raise exceptions (divide by zero, page faults) and mispredict branches, and both assume the machine state looks as if instructions ran one at a time in program order. Tomasulo's algorithm, as originally built, does not guarantee that. Its inability to handle exceptions precisely is the main limitation this lesson fixes, and the source notes call it a fundamental flaw of the original design.

The shared problem: results are written to registers out of order, so when something goes wrong the registers hold a mix of older and newer values that matches no point in program order.

### Exceptions: the divide-by-zero example

Four instructions run under Tomasulo with these execution latencies: DIV 40 cycles, L.D 10, MUL 5, SUB 1. They issue in consecutive cycles, starting in cycle 1 (written C1 below).

| # | Instruction | Issue | Dispatch | Write result |
|---|---|---|---|---|
| I1 | DIV F10, F0, F6 | C1 | C2 | C42 |
| I2 | L.D F2, 45(R3) | C2 | C3 | C13 |
| I3 | MUL F0, F2, F4 | C3 | C14 | C19 |
| I4 | SUB F8, F2, F6 | C4 | C14 | C15 |

Note: the lecture says the load finishes in C15, but it also dispatches I3 and I4 in C14, which requires the F2 broadcast by C13. The table uses C13; the argument does not depend on the exact cycle.

How the cycles come out:

- I1 dispatches in C2 and executes for 40 cycles, C2 through C41, so it writes in C42.
- I2 dispatches in C3 and executes C3 through C12, writing F2 in C13.
- I3 and I4 both need F2, so they capture it from the C13 broadcast and dispatch in C14. I3 executes C14 through C18 and writes F0 in C19. I4 executes in C14 and writes F8 in C15.

Now let F6 = 0. The divider detects divide by zero in C40. The normal procedure is to save the program counter (PC) of the faulting instruction, jump to the exception handler, and, if the handler returns, restart at I1. By C40, however, I2, I3 and I4 have all written their results. In particular I3 has overwritten F0, which is a source operand of I1. When I1 re-executes after the handler, it divides the MUL result instead of the original F0, and F10 is wrong even though the handler fixed the divide.

A page fault on a load such as I2 has the same shape, and so does any other exception raised by an instruction that later instructions have already overtaken. The page is brought in from disk and the load re-executes, but later instructions may already have completed and written registers, so execution cannot resume cleanly from the load.

Note: the awpala course notes (one of the student-written note sets this lesson draws on) say I1 "executes in C42", I2 "in C13" and so on; those are the write-result cycles from the table, not execution cycles.

### Branch misprediction

```mips
      DIV R1, R3, R4     # I1, 40 cycles
      BEQ R1, R2, Label  # I2
      ADD R3, R4, R5     # I3
      ...
      DIV ...
Label:
      ...
```

The branch depends on the slow DIV, so the processor will not know the outcome for roughly 40 to 50 cycles. Meanwhile it follows the prediction. Fetching I3 means the predictor chose not taken, the fall-through path. I3 executes and writes R3 long before the branch resolves. If the branch turns out taken, execution should continue at Label as if I3 never ran. That is now impossible: R3 already holds the ADD result, and any instruction after Label that reads R3 gets the wrong value. I1 is not affected; it read R3 before I3 wrote it.

Note: awpala says fetching I3 means the branch is "taken", that the code at Label is the DIV, and that I1 uses the wrong R3. In the code above I3 is the fall-through (not-taken) path, the DIV sits on that same path before Label, and the overwritten R3 harms instructions after Label, not I1.

The exception case and the misprediction case have one root cause. An instruction writes its register before all earlier instructions are known to have completed correctly, and, with branches, before it is even known whether the instruction should have run.

### Phantom exceptions

A phantom exception is an exception raised by an instruction on a mispredicted path, one that should never have executed. In the code above, suppose the not-taken prediction is wrong and the DIV after the ADD, also on the wrong path, divides by zero. The processor may already be inside the exception handler before it learns that the branch was mispredicted. It pays the full cost of handling an exception for an instruction that was never part of the program's real execution.

Note: awpala describes the misprediction as "resulting in I3 not being executed (i.e., branch not taken)" while the DIV on I3's path still runs; that is inconsistent. The consistent reading is the one above: the prediction was not taken, the actual outcome is taken, and both I3 and the later DIV are wrong-path instructions.

The lesson to take from this: before an exception is handled, the processor must be sure the faulting instruction is on the correct path and that everything before it has completed. Plain Tomasulo has no way to establish either. The next section describes the structure that does.

## Correct out-of-order execution and the ROB structure

### What correct out-of-order execution requires

The exception and misprediction problems of the first section share one cause: an instruction writes its destination register before every earlier instruction is known to have finished correctly. Correct out-of-order (OoO) execution keeps the parts of Tomasulo's algorithm that give speed and changes the one that causes damage:

| Step | Order |
|---|---|
| Execute | out of order |
| Broadcast results | out of order |
| Deposit values into registers | in program order |

In-order deposit is what makes the scheme safe. When an instruction finally writes its register, every instruction before it in program order has already written its own result without a fault or a misprediction. If an earlier instruction turns out to have raised an exception, or to sit behind a mispredicted branch, no later instruction has touched the registers yet, so there is nothing to undo. Plain Tomasulo writes registers as soon as a result is broadcast, which is out of order, and that is why it cannot recover precisely.

Note: one source phrases the first rule as "executed out-of-order (i.e., in intended program-order)", which contradicts itself; the intended meaning is that instructions are issued in program order and executed out of order.

### The reorder buffer

The hardware that enforces in-order deposit is the reorder buffer (ROB). It does two things:

- It remembers program order after issue, when instructions have scattered across reservation stations and execution units.
- It holds each result until it is safe to write to the register file.

Results no longer go straight to registers. A broadcast result lands in the ROB; the ROB is then drained from the oldest end, in order, and each value is copied into its destination register. That copy is called commit. An instruction counts as committed, which is what the outside world sees as executed, only when its result has left the ROB.

Note: one source says the ROB holds instructions "until they are ready to execute in program-order". The ROB does not control when instructions execute; it holds their results until they can commit in program order. The same source calls the Commit pointer the "next-executable" instruction; it points to the next instruction to commit, which may have executed long before.

### Entry fields

The ROB is a table. Each entry has at least three fields:

| Field | Meaning |
|---|---|
| REG | Destination architectural register, written at commit |
| VAL | The result produced by the instruction; this is where the result broadcast is written, not the register |
| DONE | One bit: 1 when VAL holds a valid result, 0 while the instruction has not yet produced its result |

Done is needed because an instruction gets its ROB entry at issue, long before its result exists. Until the broadcast arrives, the entry knows the destination but not the value.

### Issue and commit pointers

Entries sit in the ROB in program order, and the ROB works as a first-in first-out (FIFO) queue with two pointers. The lecture calls the Issue pointer the head and the Commit pointer the tail. Many textbooks use the opposite names for a FIFO queue, so state the role (issue end or commit end) whenever you write either name:

- Issue points to the free entry that the next issued instruction will take. Issue fills it and advances.
- Commit points to the oldest instruction still in the ROB, the next one to write its register. Commit advances when that entry is done and its value has been written.

The lecture figure shows an eight-entry ROB. Five entries hold instructions I1 (oldest) to I5 (newest); Commit points at I1 and Issue points at the first free entry after I5, where I6 and then I7 will go.

Laid out from the Commit pointer (the physical positions in the figure may differ):

| Entry contents | Pointer |
|---|---|
| I1 (oldest) | Commit |
| I2 | |
| I3 | |
| I4 | |
| I5 (newest) | |
| free (I6 goes here) | Issue |
| free (I7 goes here) | |
| free | |

When either pointer reaches the last entry it wraps to the first, so the table is used as a circular buffer. The entries from Commit up to, but not including, Issue are the instructions currently in flight. The rest are free.

Note: one source describes the entries between Commit and Issue as "valid for writing". They are valid in the sense of being occupied by real, issued instructions, but their results may not exist yet; only entries with Done = 1 hold a value that can be written, and only the entry at Commit may actually write it.

## Issue, dispatch, broadcast and commit with a ROB

Adding a ROB to Tomasulo's algorithm keeps the instruction queue (IQ), the reservation stations (RSes), the register alias table (RAT, also called register allocation table) and the register file (RF, labelled REGS in the lecture figures). It changes what the RAT points to, when an RS is freed, and where a broadcast result goes, and it adds a fourth step, commit. The lecture follows one instruction, `R1 = R2 + R3`, through all four steps.

### Issue

The instruction leaves the IQ only if there is a free ROB entry and a free RS of the right kind (an ADD RS here).

- The instruction goes into the RS.
- It also goes into the ROB at the Issue pointer, entry 6 in the figure, and the Issue pointer moves to entry 7.
- The ROB entry records the opcode, REG = R1 and Done = 0.
- The RAT entry for R1 now points to ROB6, not to the RS.
- Each source operand is filled in as before, with the ROB in place of the RS: if the RAT names a ROB entry for that register and the entry is done, the RS copies VAL from the ROB; if the entry is not done, the RS stores the ROB number and waits for its broadcast; otherwise it copies the value from REGS. The lecture states this rule when its example reaches C48: until the RAT is pointed back at REGS, an instruction that reads the register "would have found the value in the ROB, or would have had to wait for the value". The pseudocode by the course teaching assistant (TA), Nolan, in the drharris course notes always stores the ROB number when the RAT holds one; that omits the case of a finished entry, which has already broadcast and will not broadcast again. The RS also stores the opcode and its own destination tag, ROB6.

### Dispatch

When both operands have values and an ADD unit is free, the RS sends the opcode, the operands and the tag ROB6 to the unit and is freed at once.

In plain Tomasulo the RS stayed occupied until the broadcast, because its name was the tag for the result. With a ROB, the ROB entry is the tag, and the RS only holds operands and decides when to dispatch.

### Broadcast

The ADD unit finishes and broadcasts `(ROB6) 15` on the bus. Waiting RSes compare tags and capture the value exactly as in Tomasulo. The difference is the destination:

- Without a ROB, if the RAT entry for R1 still names this RS, the broadcast also writes 15 into R1 in REGS and points the RAT for R1 back at REGS.
- With a ROB, 15 goes into the VAL field of entry 6 and Done becomes 1. REGS is untouched and the RAT still says ROB6, so later instructions that read R1 get the value from the ROB.

The unit is then free for another instruction.

### Commit

Every cycle the processor looks at the entry under the Commit pointer. If it is done, the value is written to its register and the pointer advances. In the figure, entries 1 to 5 commit first, the pointer reaches entry 6, finds Done = 1, writes 15 into R1, and moves to entry 7. A one-wide processor commits at most one entry per cycle; a superscalar one (see Superscalar requirements) can commit several consecutive done entries in the same cycle, still in order.

The RAT update has moved here from broadcast: the RAT entry for R1 still says ROB6, so it is pointed back at REGS. The ROB entry is freed.

Note: awpala says commit always points the RAT at REGS. drharris (TA Nolan's pseudocode) is right: the entry is cleared only if it still holds the committing ROB number, because a younger write to R1 may have renamed it to a newer entry. The section RAT updates on commit works through this.

### Summary of changes

| Step | Tomasulo without ROB | Tomasulo with ROB |
|---|---|---|
| Issue | RAT points to the RS | RAT points to the ROB entry; instruction also enters the ROB |
| Dispatch | RS stays busy | RS freed |
| Broadcast | If RAT still names the RS, writes REGS and points RAT to REGS; RS freed | Writes ROB VAL, sets Done; RAT and REGS unchanged |
| Commit | Does not exist | Oldest done entry writes REGS, RAT cleared if it matches, Commit advances |

### Hardware organization

The block diagram is the Tomasulo one plus a box. The IQ feeds the RSes, the RSes feed the execution units, and each RAT entry points either at the RF or at the ROB entry of the instruction producing that register (in plain Tomasulo, at an RS). Each cycle the ROB may commit a done result to the RF. Two pointers bound the in-flight instructions.

Note: awpala's HEAD (issue) and TAIL (commit) match the lecture; only the textbook convention differs.

### Quizzes

**Quiz:** A processor has two ADD RSes and two MUL RSes. Configuration 1 is Tomasulo without a ROB; configuration 2 has a ROB. In which is an instruction more likely to stall at issue because no RS is free?

**Answer:** Configuration 1. Without a ROB, an RS is held from issue until its result is broadcast, which can be tens of cycles for a DIV. With a ROB it is freed at dispatch, so the same four RSes turn over faster.

**Quiz:** The ROB is needed to (select all that apply): (a) remember program order; (b) temporarily store the result; (c) serve as the name (tag) of the result; (d) store source operands until dispatch; (e) decide which execution unit an instruction goes to.

**Answer:** (a), (b) and (c).
- (a) Issue and commit are in order and everything between them is not; the ROB is the only structure that carries the order from one to the other.
- (b) It holds the result from broadcast until commit.
- (c) The ROB entry takes over the tag role the RS had in Tomasulo.
- (d) does not apply: the RS still holds operands.
- (e) does not apply: every instruction gets a ROB entry, so the ROB says nothing about units. The RS group an instruction issues to fixes its unit.

## Branch misprediction recovery with a ROB

The ROB exists for two reasons: precise exceptions and recovery from branch mispredictions. This section covers the second. The trick is that the ROB never lets a wrong-path instruction touch REGS, so recovery is mostly a matter of throwing entries away.

### The scenario

```mips
LD  R1, 0(R1)
BNE R1, R2, Label   # actually taken (R1 != R2), predicted not taken
ADD R2, R1, R1      # wrong path
MUL R3, R3, R4      # wrong path
DIV R2, R3, R7      # wrong path
```

The branch should go to `Label`, but the predictor says not taken, so the processor fetches and issues `ADD`, `MUL` and `DIV`, which should never have run. The lecture slide marks them in red. At the start, the ROB's Issue and Commit pointers sit at the same entry (the ROB is empty), and the RAT has no renamed entries, so every register reads from REGS (the figure shows REGS with no values filled in).

The result values below (15, 2, 700, 3) are the lecture's illustrative numbers, not computed from register contents.

Note: one source's code comment says the misprediction "occurs via R1 == R2 (branch not taken)". That is backwards: BNE (branch if not equal) is taken when R1 != R2, and the text around the comment says the jump to `Label` was the intended outcome.

### Issue

Each issue takes the entry at the Issue pointer and advances it.

| ROB entry | Instruction | Destination | RAT change |
|---|---|---|---|
| ROB1 | LD | R1 | R1 -> ROB1 |
| ROB2 | BNE | none (`/`) | none |
| ROB3 | ADD | R2 | R2 -> ROB3 |
| ROB4 | MUL | R3 | R3 -> ROB4 |
| ROB5 | DIV | R2 | R2 -> ROB5, overwriting ROB3 |

The branch writes no register, so its entry records `/` as the destination and the RAT is untouched.

### Execution and broadcast

1. `LD` misses in the cache and takes a long time. `BNE` needs R1 and `ADD` needs R1, so both wait.
2. `MUL` reads R3 and R4, which no earlier instruction produces, so it runs and broadcasts 15. The value goes into ROB4 and its Done bit is set. REGS is not written. Without a ROB, R3 would now hold 15 and would have to be undone somehow.
3. `DIV` then produces 2, which goes into ROB5 with Done set. Again no premature write to REGS.
4. `LD` finishes with 700. ROB1 gets 700 and Done; it is the oldest entry, so it commits: R1 = 700 in REGS, the RAT entry for R1 points back to REGS, and Commit advances to ROB2.
5. `ADD` finishes before `BNE` and writes its result into ROB3 (the lecture shows 3; with R1 = 700 it would be 1400). Even plain Tomasulo would not have written this to R2, because R2 was already renamed to the `DIV`. `MUL`'s 15 and `DIV`'s 2 are the values plain Tomasulo would have let through.
6. `BNE` resolves and turns out mispredicted. Its entry is marked Done and flagged with `!`. Nothing else happens yet: the wrong-path entries stay where they are.

State just before the branch commits:

| Entry | Instr | Reg | Value | Done |
|---|---|---|---|---|
| ROB1 | LD | R1 | 700 | 1 (already committed; Commit now at ROB2) |
| ROB2 | BNE | / | ! (mispredicted) | 1 |
| ROB3 | ADD | R2 | 3 | 1 |
| ROB4 | MUL | R3 | 15 | 1 |
| ROB5 | DIV | R2 | 2 | 1 |

### Recovery at commit

In the lecture's basic scheme the processor acts on the misprediction when the Commit pointer reaches the flagged branch entry. The lecture also says recovery can start at that point or earlier, depending on the misprediction strategy; the steps below describe the basic scheme. Committing the branch writes nothing to REGS. At that moment REGS holds exactly the state right before the branch: every older instruction has committed and no younger one has. That is the whole point of in-order commit.

Recovery then takes these steps:

1. Empty the ROB by moving the Issue pointer to the Commit pointer. The wrong-path entries, and their Done bits, are invalidated.
2. Point every RAT entry back at REGS. This drops the renaming done by wrong-path instructions; the latest correct values are already in REGS.
3. Drain the RSes and execution units (the arithmetic logic unit, the multiplier and so on) of wrong-path instructions so nothing broadcasts their results later.
4. Resume fetch at the correct PC, here `Label`.

The lecture's recovery figure shows Issue moved back onto Commit, ROB3 to ROB5 cleared, and the RAT pointing at REGS. Afterwards the machine is in the state it would have had if the wrong path never ran. Execution was out of order; the visible results were in order.

Note: one source says fetch redirects to `Label` as soon as `BNE` resolves, then later says recovery happens before fetch restarts from the correct place. The second matches the lecture's simple scheme and the other two sources: the wrong path keeps being fetched until Commit reaches the branch. Real processors usually redirect fetch at resolution, but that needs extra bookkeeping the lecture does not introduce. The same source's phrase "we proceed by simply fetching these 'wrong' instructions" is ambiguous; read it as: the wrong-path entries already in the ROB are left alone until Commit reaches the branch.

Note: the same source says during recovery "REGS is updated with the preexisting values in the RAT". REGS is not changed during recovery; it is already correct, and it is the RAT that gets reset to point at REGS.

## Exceptions, phantom exceptions and the outside view of "executed"

### Exceptions as results

Take `DIV R0,R1,R2` with `R2` = 0, followed by a quick `ADD`. Under plain Tomasulo (Lesson 7), the `ADD` writes its register long before the slow `DIV` finds the zero, although the handler should have run before the `ADD` did anything.

The ROB treats the exception as one more kind of result. Instead of a value for `R0`, the `DIV`'s ROB entry is marked "exception". Nothing else happens yet.

The exception is acted on only when the Commit pointer reaches that entry. At that moment every instruction older than `DIV` has committed and nothing younger has. The processor flushes `DIV` and everything after it from the ROB and jumps to the exception handler. From the handler's point of view, the machine stopped just before `DIV`: a precise return point, with no younger out-of-order result in the registers. The lecture figure shows the ROB with the `DIV` entry flagged and an arrow from that entry to the handler.

A load that page-faults works the same way. The fault is recorded in the load's entry, handled when the load reaches commit, the page is brought in from disk, and execution resumes at the load.

Note: one source says that on the page fault everything committed so far is "restored". Committed state is simply kept as it is; what gets discarded is the uncommitted work after the load.

### Phantom exceptions

Recall that a phantom exception is raised by a wrong-path instruction. Take

```mips
  BEQ R1,R2,Label
  DIV R0,R0,R5     # R5 = 0
  ...
Label:
```

Suppose `BEQ` is predicted not taken but is in fact taken. The `DIV` executes speculatively and divides by zero, possibly before the branch has resolved. Without a ROB the processor could already be inside the handler for an instruction the program never runs.

With a ROB, the `DIV` entry is only tagged as an exception. Commit reaches the mispredicted `BEQ` first, recovery flushes `DIV` and every later wrong-path entry, and the tagged exception is never handled. The lecture allows recovery at the branch's commit or earlier, depending on the misprediction strategy.

The two cases share one rule: an exception is an invalid result, and handling waits until the faulting instruction commits. That delay gives the exact resume point and removes phantom exceptions for free.

### Commit is the outside view of "executed"

Consider

```mips
  ADD R1,R2,R3
  BNE R1,R3,Label
  DIV R7,R8,R0     # fetched because BNE was predicted not taken
  ...
Label:
  MUL R5,R6,R7
```

`BNE` is mispredicted, so the processor fetches and runs `DIV` instead of `MUL`. The lecture figures follow two views over time:

| Moment | Processor view | Programmer view |
|---|---|---|
| Early | `ADD`, `BNE`, `DIV` issued and executing | nothing yet |
| Later | `DIV` fully executed, not committed | only `ADD` committed |
| Commit reaches the mispredicted `BNE` | `DIV` flushed from the ROB | `ADD`; then `BNE` commits |
| After recovery | fetch restarts at `Label` | next visible instruction is `MUL` |

The programmer never sees the wrong-path `DIV`, and after an exception sees only the instructions that should have executed. Internally the processor runs ahead, out of order and down wrong paths; commit, in program order, is what counts as "executed" from outside.

Note: one source says the programmer cannot see "the downstream instructions `BNE` or `DIV`" until `BNE` finishes. `BNE` is the instruction being waited on; only `DIV` is downstream of it.

### Quiz: exceptions with a ROB

Status terms used in the quiz:

- Committed: the result has gone from the ROB to the register file and the instruction has left the pipeline.
- Executing: the instruction has left its RS and is in a functional unit; its result has not been broadcast.
- Done: the result is computed and written to the ROB, but not committed.

Note: the source glosses Executing as "not yet broadcast, i.e., not yet committed". Broadcast and commit are separate steps; an instruction can be broadcast and still uncommitted, which is exactly what Done means.

**Quiz:** The ROB holds these instructions in program order. `DIV` raises an exception (for example divide-by-zero on `R3`). The lecture figure marks the exception as `E` on the `DIV` entry, with an arrow from the ROB to the exception handler. Their current statuses are below. What is each instruction's status at the point control passes to the handler?

| Instruction | Current status |
|---|---|
| `ADD R2,R2,R1` | Committed |
| `LW R1,0(R2)` | Executing |
| `ADD R3,R4,R5` | Done |
| `DIV R3,R2,R3` | Executing (raises exception) |
| `ADD R1,R4,R4` | Done |
| `ADD R3,R2,R2` | Done |

**Answer:**

| Instruction | Status | New status |
|---|---|---|
| `ADD R2,R2,R1` | Committed | Committed |
| `LW R1,0(R2)` | Executing | Committed |
| `ADD R3,R4,R5` | Done | Committed |
| `DIV R3,R2,R3` | Executing | Unexecuted (flushed, as if never fetched) |
| `ADD R1,R4,R4` | Done | Unexecuted |
| `ADD R3,R2,R2` | Done | Unexecuted |

Why: the exception is handled when `DIV` reaches commit, so everything older commits first. `LW` must finish and commit, and may hold things up; `ADD R3,R4,R5` is already Done and commits right after it. `DIV` then reaches commit carrying the exception and cannot commit. Commit stops, `DIV` and the two younger `ADD`s are flushed as if never fetched, and control goes to the handler. Their Done results lived only in the ROB, so nothing visible is lost. This is the same flush as branch misprediction recovery, triggered by an exception at commit.

## RAT updates on commit

Commit is the step where a finished result leaves the ROB and becomes architectural state. It touches two structures: REGS, which always gets the value, and the RAT, which changes only sometimes. The rule fits in two lines:

1. Commit always copies the ROB entry's value into its destination register in REGS.
2. Commit resets the RAT entry for that register to point at REGS only if the RAT entry still names the committing ROB entry. If it names a newer ROB entry, it stays as it is, because that newer entry is the value later instructions should use and it has not committed yet.

The second condition is what lets newly issued instructions keep using the latest name for a register while older writers of the same register drain out.

### Contrast with Tomasulo without a ROB

In plain Tomasulo (Lesson 7) there is no commit step. When an instruction broadcasts, the hardware checks the RAT: if the RAT says this instruction is the register's current producer, the value goes into REGS and the RAT entry is cleared; if a later instruction has since renamed the register, REGS is left alone. With a ROB, the broadcast goes to the ROB instead, and REGS is written at commit, in program order, regardless of what the RAT says.

### Worked example

The ROB holds five instructions, all finished, with results waiting in their entries. Operands written as `ROBk` are rename tags captured at issue.

| Entry | Destination | Computes |
|---|---|---|
| ROB1 | R1 | R2 + R3 |
| ROB2 | R3 | R5 + R6 |
| ROB3 | R1 | ROB1 * R7 |
| ROB4 | R1 | R4 + R8 |
| ROB5 | R2 | R9 + ROB2 |

Before any commit, each RAT entry points at the latest issued writer of that register: R1 -> ROB4 (ROB4 is the last of three writers of R1), R2 -> ROB5 (the only writer of R2), R3 -> ROB2 (the only writer of R3). REGS holds old values that are about to be overwritten.

Commit then proceeds forward, one entry at a time (this is the sequence shown on the lecture slide for RAT updates on commit):

| Commit | REGS write | RAT entry before | Matches committing entry? | RAT entry after |
|---|---|---|---|---|
| ROB1 | R1 = R2 + R3 | R1 -> ROB4 | no | R1 -> ROB4 |
| ROB2 | R3 = R5 + R6 | R3 -> ROB2 | yes | R3 -> REGS R3 |
| ROB3 | R1 = ROB1 * R7 | R1 -> ROB4 | no | R1 -> ROB4 |
| ROB4 | R1 = R4 + R8 | R1 -> ROB4 | yes | R1 -> REGS R1 |
| ROB5 | R2 = R9 + ROB2 | R2 -> ROB5 | yes | R2 -> REGS R2 |

Each committed entry is freed before the next one is processed. R1 is written three times, and the first two values are overwritten almost immediately. When ROB5 commits, the ROB is empty and every RAT entry points at REGS, which is the expected resting state.

The drharris notes give the short version of the same case: RAT R3 points to ROB2, so when ROB2 commits it writes R3 and switches RAT R3 to point at register R3.

### Why write values that are about to be overwritten

Writing R1 at ROB1's commit looks like wasted work, since ROB3 and ROB4 will overwrite it. The reason is that REGS then always matches program state as of the commit point. Pause after ROB3 commits (the lecture figure marks this commit point with a purple arrow): REGS holds exactly what an in-order machine would hold after the first three instructions. If an exception or misprediction must be handled at that moment, recovery is two steps:

- flush the ROB, discarding every uncommitted entry;
- reset every RAT entry to point at REGS.

All valid results are already in REGS, so nothing else needs repair. Skip the "redundant" writes and this breaks: REGS would be behind the commit point, and resetting the RAT to REGS would hand later instructions stale values. The cost of one register write per commit buys a machine that can be stopped cleanly after any instruction.

Note: drharris says "when ROB2 executes it will commit"; execution and commit are separate steps, and both the REGS write and the RAT change happen at commit.

Note: awpala calls RAT R3 -> ROB2 "a stale entry" at ROB2's commit and describes moving on to ROB4 as "proceeding back through the program". The RAT entry names the entry now committing (it becomes stale only once that entry is freed), and commit moves forward in program order.

## ROB example: setup and cycles 1 to 6

This example traces six instructions through a processor with a ROB, a RAT, an architectural register file (ARF, the structure earlier sections call REGS) and RSes. This section covers the setup and cycles 1 to 6, in which every instruction issues; cycles 13 to 48 are the next section.

### Setup

The program, reconstructed from the walkthrough:

| Instruction | Operation | Meaning |
|---|---|---|
| I1 | DIV | R2 = R3 / R4 |
| I2 | MUL | R1 = R5 * R6 |
| I3 | ADD | R3 = R7 + R8 |
| I4 | MUL | R1 = R1 * R3 |
| I5 | SUB | R4 = R1 - R5 |
| I6 | ADD | R1 = R4 + R2 |

Execution latencies: ADD 1 cycle, MUL 10 cycles, DIV 40 cycles. SUB is treated as 1 cycle, like ADD.

Before I1 issues, the RAT and the ROB are empty. An empty RAT entry means "read the ARF", so every current value lives in the ARF: R3 = 45, R4 = 5, R5 = 3, R6 = 4, R7 = 1, R8 = 2.

The starting figure shows this state with a legend: RS fields in purple, ROB fields in orange. The legend says "register station"; the term is reservation station.

An instruction whose operands are ready executes in the cycle after issue, and its RS is freed on dispatch, as in the Dispatch step described earlier.

### Cycles 1 to 3: three independent instructions

Issue needs a free RS and a free ROB entry; both are available throughout.

- C1: I1 issues into ROB1 and, because its operands are ready, dispatches in the same cycle. Its RS gets destination tag (Dst-Tag) ROB1 and reads R3 = 45 and R4 = 5 straight from the ARF. RAT R2 -> ROB1.
- C2: I1 begins executing and its RS is free from this cycle. Execution takes 40 cycles (C2 to C41), so the result is written at C2 + 40 = C42. I2 issues into ROB2, reads R5 = 3 and R6 = 4 from the ARF, and dispatches in C2. RAT R1 -> ROB2.
- C3: I2 executes from C3 for 10 cycles and writes at C13; its RS is free from C3. I3 issues into ROB3, reads R7 = 1 and R8 = 2, and dispatches in C3. RAT R3 -> ROB3. I3 executes for 1 cycle in C4, its RS is free from C4, and it writes at C5.

The expected results: I1 gives 45 / 5 = 9, I2 gives 3 * 4 = 12, I3 gives 1 + 2 = 3.

Note: the source records I1's result 9 in ROB1 at C2 and admits execution has not finished. The value cannot be in the ROB before the write result at C42; at C2 ROB1 holds only the destination R2 with Done clear.

### Cycle 4: the first dependent instruction

I4 (R1 = R1 * R3) issues into ROB4. The RAT says R1 -> ROB2 and R3 -> ROB3, so the RS gets the tags ROB2 and ROB3 instead of values. The figure abbreviates these RS entries as ROB2 and ROB3; they are ROB tags, not registers R2 and R3. Only after reading the sources does the RAT change: R1 -> ROB4. I4 cannot execute, since both operands are pending.

The order matters: read the sources from the RAT, then overwrite the destination entry. I4 reads and writes R1; renaming first would give it ROB4 as an input, and it would wait for its own result forever.

Note: the source says here that R1 is not a pending operand in any outstanding RS, yet I4 itself takes R1 (as ROB2). The conclusion holds: ROB4 is now the newest producer of R1.

### Cycle 5: issue and the first write result

I5 (R4 = R1 - R5) issues into ROB5. R1 comes from the RAT as tag ROB4; R5 is not renamed, so its value 3 comes from the ARF. RAT R4 -> ROB5. I5 waits on ROB4.

In the same cycle I3 writes its result through ROB3: Done is set (a purple checkmark in the figure), ROB3 gets the value 3, and I4's RS captures the broadcast, so it now waits only on ROB2. The RAT is not touched; R3 still points to ROB3 until commit.

### Cycle 6: last issue

I6 (R1 = R4 + R2) issues into ROB6. The RAT gives R4 -> ROB5 and R2 -> ROB1, so both operands are tags. RAT R1 -> ROB6. I4, I5 and I6 all wait on operands.

I3 is done, written and broadcast, but it cannot commit. Commit is in program order, and the older I1 and I2 have not written their results, let alone committed.

State at the end of C6:

| ROB entry | Instruction | Dest | Value | Done |
|---|---|---|---|---|
| ROB1 | I1 | R2 | | no |
| ROB2 | I2 | R1 | | no |
| ROB3 | I3 | R3 | 3 | yes |
| ROB4 | I4 | R1 | | no |
| ROB5 | I5 | R4 | | no |
| ROB6 | I6 | R1 | | no |

| RS (waiting) | Op | Operand 1 | Operand 2 | Dst-Tag |
|---|---|---|---|---|
| I4 | MUL | ROB2 | 3 | ROB4 |
| I5 | SUB | ROB4 | 3 | ROB5 |
| I6 | ADD | ROB5 | ROB1 | ROB6 |

RAT: R1 -> ROB6, R2 -> ROB1, R3 -> ROB3, R4 -> ROB5; all other registers read the ARF.

| Instruction | Issue | Execute | Write Result | Commit |
|---|---|---|---|---|
| I1 | C1 | C2 | C42 | |
| I2 | C2 | C3 | C13 | |
| I3 | C3 | C4 | C5 | |
| I4 | C4 | | | |
| I5 | C5 | | | |
| I6 | C6 | | | |

The C13 and C42 write cycles for I2 and I1 are scheduled from the latencies; at the end of C6 neither has written.

### After cycle 6

From C7 nothing is left to issue, and every waiting instruction needs a result not yet broadcast. The next event is I2's write result at C13.

## ROB example: cycles 13 to 48 and commit

This continues the example from the previous section; the program, latencies and end-of-C6 state are as given there, with I1 in ROB1 through I6 in ROB6. From cycle 7 to cycle 12 nothing issues, dispatches or writes a result; I1 and I2 are still executing.

### Write results, cycles 13 to 42

Each instruction executes in the cycle after its last operand arrives, and writes its result after its latency. Writing a result means setting the Done bit in its ROB entry, storing the value there, and broadcasting it with the ROB tag so waiting RSes can capture it.

- **C13:** I2 writes 12 (3 * 4) to ROB2 and broadcasts. I4 captures it and now has both operands (12 and the 3 it captured at C5). I4 dispatches, its RS is freed, and it executes from C14.
- **C14 to C23:** I4 runs its 10-cycle MUL. I5 and I6 keep waiting.
- **C24:** I4 writes 36 (12 * 3) to ROB4. I5 captures 36, dispatches, its RS is freed, and it executes at C25.
- **C25:** I5 executes the 1-cycle SUB.
- **C26:** I5 writes 33 (36 - 3) to ROB5. I6 captures 33 but still needs ROB1, so it waits through C27 to C41.
- **C42:** I1 finally writes 9 (45 / 5) to ROB1, 40 cycles after it started executing at C2. I6 captures 9, dispatches, its RS is freed, and it executes at C43.

Note: the source says at C26 that I5's RS "is freed on dispatch", as if freeing it again. I5 dispatched at C24 and its RS was freed then; nothing is freed at C26.

By C24, I2, I3 and I4 all have Done set. None can commit, because commit is in program order and the oldest instruction, I1, has not finished. The divide holds up everything behind it until C43.

### Commit, cycles 43 to 48

One instruction commits per cycle, starting the cycle after the oldest one writes its result. At commit the processor:

1. writes the value from the ROB entry into the ARF;
2. checks the RAT entry for the destination register: if it still points to the committing ROB entry, clear it so later readers go to the ARF; if it points to a newer entry, leave it, since a younger producer of that register is still in flight;
3. frees the ROB entry.

This is the commit rule from the section RAT updates on commit.

| Cycle | Commits | ARF write | RAT entry at commit | RAT action | ROB freed |
|---|---|---|---|---|---|
| C43 | I1 | R2 = 9 | R2 -> ROB1 | clear | ROB1 |
| C44 | I2 | R1 = 12 | R1 -> ROB6 | keep | ROB2 |
| C45 | I3 | R3 = 3 | R3 -> ROB3 | clear | ROB3 |
| C46 | I4 | R1 = 36 | R1 -> ROB6 | keep | ROB4 |
| C47 | I5 | R4 = 33 | R4 -> ROB5 | clear | ROB5 |
| C48 | I6 | R1 = 42 | R1 -> ROB6 | clear | ROB6 |

Other events in the same cycles: at C43 I6 executes its ADD, and at C44 it writes 42 (33 + 9) to ROB6, the same cycle I2 commits.

R1 is written three times by I2, I4 and I6. The RAT keeps pointing at ROB6 through the first two commits, so a newly issued instruction reading R1 would correctly wait for I6. The ARF holds R1 = 12, then 36, then 42, in program order.

After C43 only I1 has committed, although I2 to I5 have also produced their results. From outside, only I1 has executed: this is the outside view of "executed" from the section on exceptions.

At C48 the ROB and RAT are both empty and the ARF holds the final values: R1 = 42, R2 = 9, R3 = 3, R4 = 33, with R5 to R8 unchanged.

### Final timing table

| Instr | Issue | Execute | Write result | Commit |
|---|---|---|---|---|
| I1 | C1 | C2 | C42 | C43 |
| I2 | C2 | C3 | C13 | C44 |
| I3 | C3 | C4 | C5 | C45 |
| I4 | C4 | C14 | C24 | C46 |
| I5 | C5 | C25 | C26 | C47 |
| I6 | C6 | C43 | C44 | C48 |

Issue is in order by design, and here it proceeds one per cycle without stalling because RSes are freed on dispatch and never run out. Execute and write result are out of order. Commit is in order again, packed into C43 to C48 behind the DIV. The section ROB timing example and timing quizzes reruns this program with two MUL/DIV RSes freed on broadcast, which delays I4 to I6 issue to C14 to C16.

## ROB example quizzes 1 to 8

These quizzes trace six instructions through RSes, a ROB, a RAT and an ARF. The numbers differ from the walkthrough in the previous two sections, so this is a separate example: R3 = 20 and R4 = 5 at the start, DIV takes 10 cycles, MUL 3, ADD and SUB 1.

| Instr | Operation | Result |
|---|---|---|
| I1 | DIV R2 = R3 / R4 | 20 / 5 = 4 |
| I2 | MUL R1 (operands from the ARF) | 8 |
| I3 | ADD R3 (operands from the ARF) | 3 |
| I4 | MUL R1 = R1 * R2 | 8 * 4 = 32 |
| I5 | SUB R4 (waits on R3 from I3) | -1 |
| I6 | ADD R1 = R4 + R2 | -1 + 4 = 3 |

Timing rules for this example (the same as in the walkthrough above):

- An RS can dispatch in the same cycle it captures a broadcast result.
- Execution starts the cycle after dispatch.
- An instruction whose operands are all ready at issue can dispatch in its issue cycle.
- A result broadcasts the cycle after execution finishes.

The source calls the RS a "registration station"; it means reservation station.

### Issue, cycles 1 to 4

**Quiz 1:** I1 issues in C1. What does the RAT hold for R2?

**Answer:** ROB1. I1 takes an RS and ROB1, and reads R3 = 20 and R4 = 5 from the ARF, since the RAT is empty.

In C2, I2 issues with ARF operands and Dst-Tag ROB2; I1, dispatched in C1 with its RS freed, executes C2 to C11. In C3, I3 issues (Dst-Tag ROB3) and dispatches, while I2, dispatched in C2 with its RS now free, executes C3 to C5. In C4, I4 issues, while I3, dispatched in C3 with its RS now free, executes in C4.

**Quiz 2:** What are I4's RS fields and its RAT entry?

**Answer:** The RAT entry for R1 becomes ROB4, overwriting ROB2. Both of I4's sources are still in flight, so the RS holds tags, not values:

| Op | Dst-Tag | Tag1 | Tag2 | Val1 | Val2 |
|---|---|---|---|---|---|
| MUL | ROB4 | ROB2 | ROB1 | N/A | N/A |

### Write result, cycles 5 to 12

**Quiz 3:** In C5, I5 issues and I4 is still waiting. Which ROB entries dispatch, and which write results?

**Answer:** Dispatch box: empty (no RS holds a ready instruction in C5 before the broadcast: I4 waits on ROB2 and ROB1, and I5, issuing this cycle, waits on ROB3). Write box: ROB3. I3 writes 3 under ROB3 and sets its Done bit. As a result of the write, I5 captures ROB3, its last missing operand, and dispatches in the same cycle, so it issues, captures and dispatches all in C5. It executes in C6 and produces -1.

In C6, I6 issues. I2 broadcasts 8 and sets Done on ROB2; I4 captures it but still waits on ROB1. In C7, I5 broadcasts -1 and sets Done on ROB5; I6 captures it but also waits on ROB1.

**Quiz 4:** When does I4 dispatch?

**Answer:** C12. I1 executes C2 to C11 and broadcasts 4 under ROB1 in C12. I4 captures it and dispatches that cycle, then executes C13 to C15. Until then the machine is held up by ROB1. I6 captures ROB1 in C12 too and dispatches with it.

### Commit, cycles 13 to 19

**Quiz 5:** Besides I4 and I6 executing, what happens in C13?

**Answer:** Every instruction has issued, I4 and I6 have no results yet, and I1, written in C12, commits. The Issue/Execute/Write/Commit table at the end of C13 matches the final timeline below, except that only I1 has a commit cycle (C13) and I4 and I6 have no write cycle yet.

At commit, the ARF gets R2 = 4, the RAT entry for R2 still names ROB1 so it is cleared (R2 is read from the ARF again), and ROB1 is freed.

**Quiz 6:** I6 writes 3 in C14. What changes in the RAT?

**Answer:** Nothing. Writing a result fills the ROB entry and sets Done; mapping a register back to the ARF waits for commit, which runs in program order. The source states this as "the RAT is only updated on commit", which overstates it: issue also writes the RAT (R1 = ROB4 above), and commit only clears entries that still name the committing ROB entry. It also says this ensures "in program-order execution"; execution is out of order, and it is commit that stays in program order.

**Quiz 7:** In C14, I2 commits. Which ARF entry changes?

**Answer:** R1 = 8. The RAT entry for R1 names ROB6 (I6, the latest writer), not ROB2, so it stays.

**Quiz 8:** When does I6 commit?

**Answer:** C19. I4 broadcasts in C16 and commits in C17; I5 and I6 are already done and commit behind it in C18 and C19. The source finds this by inspection, then traces every commit (C15 has no write result):

| Cycle | Commits | ARF write | RAT entry | Result |
|---|---|---|---|---|
| C14 | I2 (ROB2) | R1 = 8 | R1 names ROB6 | kept |
| C15 | I3 (ROB3) | R3 = 3 | R3 names ROB3 | cleared |
| C17 | I4 (ROB4) | R1 = 32 | R1 names ROB6 | kept |
| C18 | I5 (ROB5) | R4 = -1 | R4 names ROB5 | cleared |
| C19 | I6 (ROB6) | R1 = 3 | R1 names ROB6 | cleared |

Each commit frees its ROB entry; C13 above is the same pattern for I1. After C19 the ARF holds R1 = 3, R2 = 4, R3 = 3, R4 = -1, and the RAT, ROB and RSes are empty.

The source says the Done bit is "marked" at commit in C17 to C19. Done is set at write result (C5, C6, C7, C12, C14, C16); commit only reads it. It also writes "AFT" for ARF.

Final timeline:

| Instr | Issue | Execute (start) | Write | Commit |
|---|---|---|---|---|
| I1 | C1 | C2 | C12 | C13 |
| I2 | C2 | C3 | C6 | C14 |
| I3 | C3 | C4 | C5 | C15 |
| I4 | C4 | C13 | C16 | C17 |
| I5 | C5 | C6 | C7 | C18 |
| I6 | C6 | C13 | C14 | C19 |

Note: Quiz 5's text has I6 dispatch in C13, execute in C14 and produce 3 in C15. That is one cycle late: I6 captures its last operand from the ROB1 broadcast in C12, dispatches then, executes in C13 and writes in C14. The C13 table and Quiz 6 agree with this.

## ROB timing example and timing quizzes

A ROB processor can be timed cycle by cycle the same way as the Tomasulo examples of Lesson 7. The table gets one extra column, Commit. The lecture figure shows the machine: a ROB, RSes and the execution units they feed.

Conventions for both exercises:

- Cn means clock cycle n.
- Issue, operand capture and dispatch can all happen in the same cycle; execution starts the next cycle.
- Write result (broadcast) cycle = first execute cycle + latency.
- An instruction commits no earlier than the cycle after its broadcast, and never before the instruction ahead of it in program order.

### Example: RSes freed on broadcast

Program:

```mips
I1: DIV R2, R3, R4
I2: MUL R1, R5, R6
I3: ADD R3, R7, R8
I4: MUL R1, R1, R3
I5: SUB R4, R1, R5
I6: ADD R1, R4, R2
```

Latencies: ADD and SUB 1 cycle, MUL 10, DIV 40. The ROB has as many entries as needed (at least 6). There are 2 MUL/DIV RSes and 3 ADD/SUB RSes, and one instruction issues per cycle; no multi-commit is stated, so one commits per cycle. The new assumption is that an RS is freed when its instruction broadcasts, not when it dispatches. Speculative processors do this in practice: they keep the instruction in its RS until they are sure it should have executed.

Step by step:

- I1 (DIV) issues C1 into a MUL/DIV RS, has no dependencies, executes C2, broadcasts at 2 + 40 = C42, commits C43.
- I2 (MUL) issues C2 into the second MUL/DIV RS, executes C3, broadcasts at 3 + 10 = C13. It is done long before I1, but commits only after I1: C44.
- I3 (ADD) issues C3 into an ADD/SUB RS, executes C4, broadcasts C5, commits after I2: C45.
- I4 (MUL) needs a MUL/DIV RS, and both are held by I1 and I2. I2 frees its RS when it broadcasts at C13, so I4 issues C14. Its operands R1 (from I2, C13) and R3 (from I3, C5) are already available, so it executes C15, broadcasts at 15 + 10 = C25, commits C46.
- I5 (SUB) has a free ADD/SUB RS, but issue is in program order, so it waits behind I4 and issues C15. It needs R1 from I4, broadcast C25, so it executes C26, broadcasts C27, commits C47.
- I6 (ADD) issues C16, again because of in-order issue. It needs R4 from I5 (C27) and R2 from I1 (C42). The later one is R2, so it executes C43, broadcasts C44, commits C48.

| Instr | Issue | Execute | Write result | Commit |
|---|---|---|---|---|
| I1 DIV | C1 | C2 | C42 | C43 |
| I2 MUL | C2 | C3 | C13 | C44 |
| I3 ADD | C3 | C4 | C5 | C45 |
| I4 MUL | C14 | C15 | C25 | C46 |
| I5 SUB | C15 | C26 | C27 | C47 |
| I6 ADD | C16 | C43 | C44 | C48 |

The lecture's table has a Comments column. On an exam, write the cause of each delay there (for I4 "issue delayed, both MUL/DIV RSes busy until C13"; for I6 "execute waits for R2 from I1 at C42"). If an early row is wrong, the grader can then see that later rows follow from it.

Commits run C43 to C48, one per cycle, because everything waits for the 40-cycle DIV at the commit end of the ROB. I3 has its result at C5 and then sits in the ROB for 40 cycles.

The earlier ROB walkthrough (cycles 13 to 48 and commit) uses the same program and latencies but issues I4, I5 and I6 at C4, C5 and C6. Neither table is wrong: here the 2 MUL/DIV RSes are held until broadcast, so one structural stall on I4 delays every later issue by ten cycles.

Note: the source prose says I5 "cannot be issued" in C4 and C5 and I6 in C5 and C6; in fact I5 waits through C14 and I6 through C15. Its comment on I6 names only R2; R4 is also a dependency, but R2 arrives later and sets the execute cycle.

### Timing quizzes: RSes freed on dispatch

Program (I4 to I6 differ from the example):

```mips
I1: DIV R2, R3, R4
I2: MUL R1, R5, R6
I3: ADD R3, R7, R8
I4: MUL R1, R1, R2
I5: SUB R4, R2, R5
I6: ADD R1, R4, R3
```

Latencies: ADD and SUB 1 cycle, MUL 2, DIV 4. At least 6 ROB entries, 2 MUL/DIV RSes, 3 ADD/SUB RSes. An RS is freed on dispatch. In one cycle the machine can broadcast one ADD/SUB result and one MUL/DIV result, and commit up to 2 instructions. The quiz slides show the same processor diagram and fill in the timing table one step at a time.

Given: I1 (DIV) issues C1, executes C2, broadcasts at 2 + 4 = C6, commits C7.

**Quiz:** What happens to I2 starting in cycle C2?

**Answer:** I2 (MUL) issues C2 into the other MUL/DIV RS, has no dependencies, executes C3 and broadcasts at 3 + 2 = C5. It cannot commit before I1. I2 commits C8, the lecture's answer, in the cycle after I1. The two-per-cycle rule would also allow C7 with I1, but the lecture does not pair them; I3 then commits with I2 in C8.

**Quiz:** In which cycles do I3 and I4 issue and commit?

**Answer:** I3 (ADD) issues C3, executes C4 and broadcasts C5, the same cycle as I2; this is allowed because one broadcast is ADD/SUB and the other MUL/DIV. It commits C8, together with I2. I4 (MUL) issues C4 into a MUL/DIV RS; one is free because I1 and I2 released theirs at dispatch. It needs R1 from I2 (C5) and R2 from I1 (C6), so it executes C7, broadcasts at 7 + 2 = C9, and commits C10.

**Quiz:** In which cycle does I6 commit?

**Answer:** C11. I5 (SUB) issues C5 (only one of the three ADD/SUB RSes is in use then, and all three are free from C6, so I6 can issue in C6 too), waits for R2 from I1 (C6), executes C7, broadcasts C8, and commits C10 alongside I4. I4 (MUL) and I5 (SUB) both start executing in C7. That is allowed because they use different units. Two ADD/SUB instructions ready in the same cycle would have to start one cycle apart, since there is one ADD/SUB unit. I6 (ADD) issues C6, needs R4 from I5 (C8) and R3 from I3 (C5), executes C9, broadcasts C10, and commits C11.

| Instr | Issue | Execute | Write result | Commit |
|---|---|---|---|---|
| I1 DIV | C1 | C2 | C6 | C7 |
| I2 MUL | C2 | C3 | C5 | C8 |
| I3 ADD | C3 | C4 | C5 | C8 |
| I4 MUL | C4 | C7 | C9 | C10 |
| I5 SUB | C5 | C7 | C8 | C10 |
| I6 ADD | C6 | C9 | C10 | C11 |

Note: the lecture confirms C8 for I2 and I3. Its two-per-cycle rule alone would permit C7 for I2, the same pairing used for I4 and I5 in C10. The source also writes "cycle C2" for the I2/I3 commit, a typo for C8, and puts I4, a MUL, into an ADD/SUB RS instead of a MUL/DIV RS.

## Unified reservation stations

### The problem with separate stations

The ROB processors in this lesson so far give each kind of execution unit its own group of RSes. A typical setup has 3 RSes in front of the ADD/SUB unit and 2 RSes in front of the MUL/DIV unit.

Issue happens in program order. If the next instruction is a MUL and both MUL/DIV RSes are occupied, that MUL cannot issue, and neither can anything behind it, even if the next few instructions are ADDs and all 3 ADD/SUB RSes sit empty. One full group stalls the whole front end while the other group idles.

This is wasteful, because the two kinds of RS do the same work. Each one holds an opcode and operands, watches the broadcast bus for the tags it waits on, captures values when they appear, and signals when it is ready to dispatch. The only difference is which execution unit it feeds.

### Pooling the stations

A unified reservation station design puts all RSes into one shared array. An issuing instruction takes the next free entry, whatever unit it will eventually need. Allocation is first come, first served.

The lecture figure contrasts separate groups with one pooled array. Using the 3 and 2 split above, and the same 5 entries pooled:

| Layout | RSes | What stalls issue |
|---|---|---|
| Separate | 3 for ADD/SUB, 2 for MUL/DIV | The group for the next instruction's unit is full |
| Unified | 5 in one pool, feeding both units | All 5 entries are full |

With the same 5 entries, the unified layout stalls on RSes only when all 5 are taken. As long as any entry is free (and the ROB has room), issue continues, so the pipeline stops less often and the RSes, which are expensive hardware, spend less time unused.

### The cost

The work moves to dispatch. With separate groups, the MUL/DIV unit only looks at its own 2 RSes when picking the next ready instruction. With a unified pool, the dispatch logic must, every cycle, scan a mixed set of pending instructions, find a ready ADD/SUB and a ready MUL/DIV (one for each unit), and route each to the correct unit. That is more selection and routing logic than before.

The trade is usually worth it: RSes are expensive, so extra dispatch logic can cost less than RSes that sit idle whenever the instruction mix does not match the fixed split. Real processors generally use some variant of unified RSes rather than strictly dedicated groups per unit. In practice one pool usually serves a group of units, not every unit in the processor.

Note: one source labels the second unit "MUL/SUB" when describing the separate layout; from the rest of the lesson it is the MUL/DIV unit.

## Superscalar requirements

Every ROB processor in this lesson so far issues one instruction per cycle. Letting it commit two instructions per cycle does not help on average: issue still admits only one instruction per cycle, so throughput in instructions per cycle (IPC) cannot exceed 1. A superscalar processor is one that handles more than one instruction per cycle on average. Getting there means widening every stage of the pipeline, not just one.

### What each stage needs

The lecture figure shows a superscalar pipeline with each stage widened to carry several instructions at once, and the slide lists the requirement for each stage:

| Stage | Requirement | What makes it hard |
|---|---|---|
| Fetch | More than one instruction per cycle | Must read more than one instruction's worth of memory per cycle; with 4-byte instructions, at least 8 bytes per cycle for two |
| Decode | More than one instruction per cycle | Needs several decoders: the first decodes the first fetched instruction, the second the second, and so on |
| Issue | More than one instruction per cycle, still in program order | While one instruction issues, the next is checked too; if one cannot issue (no free RS or ROB entry), every later instruction in the group waits as well |
| Dispatch | More than one instruction per cycle | Needs several execution units; may need more than one unit of the most common types |
| Broadcast | More than one result per cycle | Needs at least two broadcast buses, and every RS must compare each tag it waits for against every bus every cycle |
| Commit | More than one instruction per cycle, still in program order | The commit logic looks ahead from the oldest entry; a later instruction cannot commit while an earlier one is not done |

Three of these deserve a closer look.

**Dispatch and the unit mix.** Having several execution units already lets the machine dispatch more than one instruction per cycle, one per unit. Programs contain many more adds than multiplies, so one unit of each type is not enough: if the next several instructions are all adds, only one can dispatch per cycle. To sustain two dispatches per cycle over many cycles the machine needs something like two ADD units and one MUL unit, so that it can dispatch two instructions per cycle even when only adds are available.

**Broadcast cost.** Each extra bus is not just wiring. Every RS needs comparators for each bus, because in any cycle any bus may carry the result it waits for. The cost of an RS grows roughly linearly, O(n), with the number n of results broadcast per cycle. For example, an RS that watches three buses costs at least three times as much as one that watches one. RSes are already an expensive resource (see the previous section, Unified reservation stations), so this adds up.

**In-order issue and commit.** Both ends stay in program order even when they are wide. Width at these stages helps only while the oldest instructions can proceed: at issue, the next instruction must find a free RS and ROB entry; at commit, the oldest ROB entry must be done. One stuck instruction stalls everything behind it.

### The weakest stage

The achievable IPC is set by the narrowest stage. If every stage handles many instructions per cycle but one handles only 3, the pipeline averages at most 3 instructions per cycle, however wide the rest are. A superscalar design is only as wide as its weakest stage, so all six have to be widened together.

## Terminology, in-order vs out-of-order stages, and lesson summary

### Terminology confusion

This course uses three names for the key stages of a ROB processor, and the figure for this part places them on the pipeline:

- **Issue**: the instruction takes an RS and a ROB entry, in program order.
- **Dispatch**: an RS whose operands are ready is selected and sent to an execution unit.
- **Commit**: the instruction's result is made permanent, in program order.

Issue and Dispatch come from the original Tomasulo paper; Commit comes from the first paper on ROBs. Academia still uses these names. Industry and many other papers use them too, but alongside other names, and the same word can mean a different stage depending on who is writing:

| Course (academic) term | Other names in use |
|---|---|
| Issue | Issue, Allocate (resources such as the RS are allocated), Dispatch (the instruction is dispatched into the RS and ROB) |
| Dispatch | Execute, Issue (the instruction is issued from the RS to the unit), Dispatch |
| Commit | Commit, Complete (misleading, see below), Retire (the instruction is retired from the processor), Graduate (also common in academic writing) |

Two traps follow. "Issue" and "Dispatch" each serve as a name for the other stage, so a paper's "issue" may be this course's "dispatch". "Complete" for commit is misleading, because an instruction finishes executing before it commits. When reading outside material, work out from context which stage is meant.

The register alias table (RAT) is also called the register allocation table; the two names refer to the same structure, which maps each architectural register to the ROB entry (or register) that holds its latest value.

### Which stages are out of order

An OoO processor does not run every stage out of order. Some stages stay in program order to preserve dependences and program semantics:

| Stage | Order | Why |
|---|---|---|
| Fetch | In order | Instructions are read in program order |
| Decode | In order | Same stream, same order |
| Issue | In order | Renaming through the RAT must see instructions in program order to get dependences right |
| Execute (dispatch onward) | Out of order | Instructions run when their operands are ready, which is data-dependence order |
| Write result / Broadcast | Out of order | Follows from out-of-order execution |
| Commit | In order | Gives the outside view that instructions ran in program order |

As in the section on exceptions, commit order is the outside view of execution. Inside, the processor runs instructions in whatever order the data allows, and even runs wrong-path instructions, but none of that is visible past commit.

In a strictly in-order processor, the middle stages (dispatch, execute, broadcast) would also run in program order. The out-of-order part of an OoO processor is only that middle subset.

**Quiz:** For an out-of-order processor, mark each stage as in order or out of order: Fetch, Decode, Issue, Dispatch, Execution stage 1, Execution stage 2, Broadcast, Commit, Release ROB entry.

**Answer:**

| Stage | In order | Out of order |
|---|---|---|
| Fetch | yes | |
| Decode | yes | |
| Issue | yes | |
| Dispatch | | yes |
| Execution stage 1 | | yes |
| Execution stage 2 | | yes |
| Broadcast | | yes |
| Commit | yes | |
| Release ROB entry | yes | |

Fetch through Issue are in order so that dependences are found correctly. Dispatch through Broadcast follow data readiness, so they are out of order. Commit is in order by design, and releasing the ROB entry happens right after commit, so it is in order too. In a strictly in-order processor, Dispatch through Broadcast would be in order as well.

Note: one source's explanation of this quiz says "Fetch through Decode" are in order; its own answer table and the preceding discussion both mark Issue as in order too, and Issue must be in order for renaming to work. The correct range is Fetch through Issue.

### Lesson summary

The ROB lets an OoO processor handle exceptions and branch mispredictions correctly: results wait in the ROB and reach the registers only at in-order commit, so a mispredicted branch is handled by flushing everything younger than it, and a fault by flushing the faulting instruction and everything younger before entering the handler. Real programs need this to run correctly, and virtually every modern high-performance processor includes a ROB.

### Abbreviations used in this lesson

| Abbreviation | Meaning |
|---|---|
| ARF | Architectural register file (REGS in the figures) |
| Dst-Tag | Destination tag |
| FIFO | First in, first out |
| IPC | Instructions per cycle |
| IQ | Instruction queue |
| LW | Load word |
| OoO | Out of order |
| PC | Program counter |
| RAT | Register alias table (register allocation table) |
| REGS | Register file, as labelled in the lecture figures |
| RF | Register file (REGS in the figures, ARF in the worked examples) |
| ROB | Reorder buffer |
| RS | Reservation station |
| TA | Teaching assistant |
