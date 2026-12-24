# Lesson 05 - Predication

## Predication versus branch prediction

Lesson 4 built increasingly elaborate branch predictors. Some branches stay hard to predict even with a sophisticated predictor. This lesson looks at a different approach, in which the compiler removes such branches from the instruction stream altogether. The general technique is called predication.

### Two ways to handle a control hazard

A control hazard arises because the processor must keep fetching instructions before it knows which way a branch goes. There are two broad responses. The lecture's opening slide (Figure 05-001) contrasts the two.

**Branch prediction** guesses the direction and fetches down the guessed path.

- If the guess is right, the cost is zero. Fetch continues as if the branch were not there.
- If the guess is wrong, every instruction fetched after the branch is flushed. In a modern processor that is a lot of work, because the pipeline is deep and each stage holds several instructions at once.

**Predication** makes no guess. It fetches and executes the work of both the taken and the not-taken directions, then keeps the results of the correct path and throws away the rest.

- There is never a misprediction penalty, since nothing was predicted.
- There is always waste: the instructions from the wrong path occupied fetch, issue and execution resources for nothing.

### How large is the misprediction penalty

The penalty is roughly the number of instructions in flight between fetch and the stage where the branch resolves. That count is the number of stages before the branch resolves times the issue width; counting the whole pipeline gives an upper estimate. Take a pipeline with 12 stages that fetches 4 instructions per cycle:

```text
in-flight instructions = stages x width
                       = 12 x 4
                       = 48
```

A misprediction therefore discards about 48 to 50 instructions. The course rounds this to "about 50 instructions" and uses 50 in the loop and if-then-else examples that follow; later examples pick other penalties (40 and 30). The figure grows with the length of the pipeline and with its width, which is why the penalty is large in modern deep, wide processors.

### How large is the predication waste

At the point where the branch sits in the pipeline, the instructions fetched so far are split between the two paths. Only one path is correct; when the two paths are the same length, up to half of that in-flight work is discarded. Once the two paths merge again, everything fetched after the merge point is useful regardless of the branch outcome, so, when the two paths are the same length, predication wastes at most 50% of the work, and usually less.

Note: one source says predication "always discards 50%" of fetched work. That overstates it. For paths of equal length, half is the ceiling, reached only while both paths are still being fetched; instructions after the merge point are never discarded, so the lecture's "up to 50%" is correct.

### The trade-off in one table

| | Branch prediction | Predication |
|---|---|---|
| Makes a guess | Yes | No |
| Cost when right | 0 | Wrong-path work, every time |
| Cost when wrong | About 50 instructions (12 stages x 4 wide) | Same as when right |
| Worst-case waste | Whole in-flight window | Up to 50% of in-flight work (equal-length paths) |

Prediction has a cost that is usually zero and occasionally large. Predication has a cost that is never large but is always paid. Which one wins depends on how long the two paths are and how often the predictor is right. The next topic works through loops, calls and returns, and large and small if-then-else blocks to show where each approach pays off.

## Which branches to predicate: loops, calls, large and small if-then-else

The previous topic set up the two costs. A misprediction throws away everything fetched after the branch, about 50 instructions. Predication never mispredicts, but it always executes the path that turns out to be wrong. The lecture introduces this trade-off on a slide that puts prediction and predication side by side, then walks through four kinds of branch to see which cost is smaller. One source sums up the four cases in a single table, reproduced here before the detail.

| Construct | Branch prediction | Predication | Winner |
|---|---|---|---|
| Loop | Accurate; the loop branch usually goes the same way | Work for the path out of the loop is almost always wasted | Predict |
| Call / return | Can be perfect; the target is always taken | Fetching the other path is always wasted | Predict |
| Large if-then-else | A mispredict wastes many instructions | Executing both paths always wastes many instructions | Predict |
| Small if-then-else | A mispredict wastes many instructions | Only a few instructions are wasted | Predicate, depending on predictor accuracy |

### Loops

A loop branch gets easier to predict the more iterations the loop runs, because it goes back into the loop nearly every time. Predication does badly here. At each loop branch it starts work on both paths, one for another iteration and one for the code after the loop. Each path then reaches the next loop branch and splits again. The lecture figure draws this as a tree of paths. The only useful path is the rightmost one, which stays in the loop every time. All the others leave the loop early at some iteration. Each iteration halves the fraction of useful work, so after 1000 iterations almost none of it is useful. Even in the simple view, where only the exit path is wasted, that work is flushed on nearly every iteration. Loops should be predicted.

### Function calls and returns

A call always goes to its target, and a return always goes back to the return address. No "not taken" path exists, so predicating one is meaningless. Fetching the fall-through instructions after a return only wastes work. Prediction wins, and it can be perfect.

### Large if-then-else

The figure shows a branch that splits into two long paths that join again later. Take 100 instructions on each path, 200 in all.

- Prediction: a correct guess wastes nothing. A wrong guess wastes up to the mispredict cost, about 50 instructions.
- Predication: both paths always run. Half the 200 instructions belong to the losing path, so 100 are wasted every time.

Even if every prediction were wrong, 50 is less than 100. Prediction wins.

### Small if-then-else

The figure shows a branch with 5 instructions on each path.

- Predication runs all 10 instructions. The 5 on the losing path are always wasted: 1.00 x 5 = 5 instructions wasted per branch.
- Prediction wastes nothing when right and about 50 instructions when wrong. With a misprediction rate m, the expected waste is m x 50.

Set the two equal to find the break-even point:

```text
m x 50 = 5
m      = 5 / 50 = 0.10
```

A 10% misprediction rate, or 90% accuracy, wastes 0.10 x 50 = 5 instructions, the same as predication. Above 90% accuracy, predict. Below it, predicate.

The general rule: the smaller the if-then-else, the more predication is favored, unless the predictor is accurate. Predication's waste grows with the size of the paths. A mispredict costs about the same however short the paths are.

Note: one source attributes the 50-instruction cost to a "50-stage pipeline". The cost counts instructions in flight, not stages; see the 12 x 4 derivation at the start of the lesson.

## If conversion

Predication needs code that does the work of both paths. Producing that code is the compiler's job, and the transformation has a name.

**If conversion:** the compiler rewrites an if-then-else so that both the then path and the else path are computed unconditionally, followed by a step that selects which results to keep.

The lecture slide for this part introduces if conversion on a small if-then-else and its converted form.

### Worked example

Start with a small if-then-else in which each path does one load and one update:

```c
if (cond) {
  x = arr[i];
  y = y + 1;
} else {
  x = arr[j];
  y = y - 1;
}
```

If conversion gives every result of each path its own name, computes all of them, and then picks:

```c
x1 = arr[i];      // then-path value of x
x2 = arr[j];      // else-path value of x
y1 = y + 1;       // then-path value of y
y2 = y - 1;       // else-path value of y
x = cond ? x1 : x2;
y = cond ? y1 : y2;
```

The four computations no longer depend on `cond`, so they can be fetched and executed without waiting for, or guessing, the condition. The cost is the work of the path that turns out to be wrong: two of the four computations are thrown away every time. The original branch is gone. What remains is the two selects at the end.

### The select must not be a branch

The obvious way to compile `x = cond ? x1 : x2` is with a branch:

```mips
      BEQ  ..., Then     # branch on cond
      MOV  x, x2         # not taken: x gets x2
      B    Done
Then: MOV  x, x1         # taken: x gets x1
Done: ...
```

A second slide shows this branch-based select and marks it as the thing that defeats the purpose. The code has not removed the hard-to-predict branch; it has moved it into the select. Worse, the converted code has two selects, one for `x` and one for `y`, so a single branch has become two branches on the same condition. Each can mispredict, so one possible misprediction becomes two. A correlating predictor, such as a global history predictor, can learn that the second branch goes the same way as the first and so avoid the second misprediction; without one, both can mispredict.

If a branch is the only way the processor can perform the select, the compiler does not if-convert at all. The original code is at least no worse.

What if conversion needs is an instruction that performs the move only when a condition holds, written informally as `MOV x, x1, cond`: copy `x1` into `x` if `cond` is true, otherwise leave `x` unchanged. There is no branch, so there is nothing to predict. The next topic covers this instruction in MIPS (Microprocessor without Interlocked Pipelined Stages) and x86.

Note: one source describes the branch version as moving "`x` into `x1`" on the taken path. The instruction `MOV x, x1` copies `x1` into `x`, which is also what `x = cond ? x1 : x2` requires.

## Conditional move: MIPS MOVZ/MOVN and x86 CMOVcc

If conversion leaves a select such as `x = cond ? x1 : x2`. Implementing that select with a branch puts the hard-to-predict branch back, so the instruction set architecture (ISA) has to offer an instruction that writes its destination only when a condition holds. The simplest hardware support for predication is the **conditional move**: one instruction, no branch, so nothing to predict.

### MIPS: MOVZ and MOVN

MIPS has two conditional moves. Each takes a destination `Rd` and two sources, `Rs` (the value) and `Rt` (the condition).

| Instruction | Operands | Effect |
|---|---|---|
| `MOVZ` (move if zero) | `Rd, Rs, Rt` | `if (Rt == 0) Rd = Rs;` otherwise `Rd` is unchanged |
| `MOVN` (move if not zero) | `Rd, Rs, Rt` | `if (Rt != 0) Rd = Rs;` otherwise `Rd` is unchanged |

The two are complements on the same test. Given the same `Rt`, exactly one of them writes.

### Example: `x = cond ? x1 : x2`

Compute the condition and both candidate values into registers, then issue one move of each kind:

```mips
R3 = cond          # nonzero means true
R1 = ... x1 ...
R2 = ... x2 ...
MOVN x, R1, R3     # cond true:  x = x1
MOVZ x, R2, R3     # cond false: x = x2
```

Walk through both cases:

| `R3` | `MOVN x, R1, R3` | `MOVZ x, R2, R3` | final `x` |
|---|---|---|---|
| nonzero (true) | writes `x = R1` | no write | `x1` |
| 0 (false) | no write | writes `x = R2` | `x2` |

Both moves execute every time; only one changes `x`. Whatever `x` held before does not matter, because one of the two always overwrites it. The cost is visible in the code: a register for each path's result, since both are computed, plus the two move instructions that select between them. The original if-then-else wrote `x` directly on whichever path ran. The MOVZ/MOVN topic that follows puts numbers on whether this pays off.

### x86: the CMOVcc family

x86 has a family of conditional moves, written `CMOVcc`, where `cc` is a condition code: `CMOVZ` (move if zero), `CMOVNZ` (move if not zero), `CMOVG` (move if greater; the lecture writes it `CMOVGT`), and others. Each does:

```c
if (cc)
  Dst = src;
```

The difference from MIPS is where the condition lives. MIPS reads it from a general-purpose register, so the code needs `R3 = cond`. x86 reads it from the flags left by an earlier compare or arithmetic instruction, so no register has to hold the condition; the choice of `cc` in the opcode picks which flag test applies. Otherwise the pattern matches the MIPS version: compute both values, then let the conditional move pick.

### MIPS and x86 side by side

The lecture slide for this topic puts both ISAs in one table:

| ISA | Instructions | Condition source | Semantics |
|---|---|---|---|
| MIPS | `MOVZ`, `MOVN` | third register operand `Rt` | `Rd = Rs` if `Rt` is zero (`MOVZ`) or nonzero (`MOVN`) |
| x86 | `CMOVZ`, `CMOVNZ`, `CMOVG`, ... | flags (condition codes) | `Dst = src` if `cc` holds |

## MOVZ/MOVN quiz, performance, and break-even accuracy

This section takes one small if-then-else in MIPS assembly, if-converts it with the conditional moves from the previous topic, and then asks whether the result is faster. As a reminder, `MOVZ Rd, Rs, Rt` (move if zero) copies `Rs` into `Rd` when `Rt == 0`, and `MOVN` (move if not zero) does the same when `Rt != 0`. In the code below, `BEQZ` is branch if equal to zero, `ADDI` is add immediate, and `B` is an unconditional branch.

### The quiz: if-converting a branch

The starting code:

```mips
  BEQZ R1, Else
  ADDI R2, R2, 1
  B    End
Else:
  ADDI R3, R3, 1
End:
```

If `R1` is nonzero, the branch falls through and `R2` is incremented. If `R1` is zero, the branch jumps to `Else` and `R3` is incremented. This is an if-then-else, not a loop.

**Quiz:** The if-converted version starts by doing the work of both paths into scratch registers. Fill in the two missing instructions.

```mips
ADDI R4, R2, 1
ADDI R5, R3, 1
?
?
```

**Answer:**

```mips
ADDI R4, R2, 1
ADDI R5, R3, 1
MOVN R2, R4, R1
MOVZ R3, R5, R1
```

`MOVN R2, R4, R1` commits the fall-through path's result (`R2 = R2 + 1`) only when `R1 != 0`. `MOVZ R3, R5, R1` commits the `Else` path's result only when `R1 == 0`. Exactly one of the two writes happens, so the behaviour matches the original. The result is four straight-line instructions and no `BEQZ`, which was the hard-to-predict branch.

Note: one source calls the original code a "branched loop"; it is an if-then-else with no backward branch.

### Performance: 10.5 versus 4

The lecture figure puts the two versions side by side with their instruction counts:

| Version | Instructions executed | Branches to predict |
|---|---|---|
| Branchy, `R1 != 0` | 3 (`BEQZ`, `ADDI`, `B End`) | `BEQZ`, `B End` |
| Branchy, `R1 == 0` | 2 (`BEQZ`, `ADDI`) | `BEQZ` |
| If-converted | 4, always | none |

`B End` is unconditional, and the lecture assumes it is predicted perfectly. The branch that matters is `BEQZ`.

Assumptions: `BEQZ` is unbiased (taken 50% of the time), the predictor is 80% accurate, and a misprediction costs 40 instructions of wasted work.

Branchy version, step by step:

1. Average useful work: 0.5 x 3 + 0.5 x 2 = 1.5 + 1 = 2.5 instructions.
2. Misprediction rate: 1 - 0.8 = 0.2.
3. Average penalty: 0.2 x 40 = 8 instructions.
4. Total: 2.5 + 8 = 10.5 instructions on average.

The if-converted version executes 4 instructions every time and never mispredicts. It does more work than either branchy path, and still wins by a factor of about 2.6.

Note: one source states the penalty as "40%" and writes the last term as (1 - 0.8) x 0.4; that evaluates to 2.5 + 0.08 = 2.58, not 10.5. The 10.5 only follows from a 40-instruction penalty, as another source has it.

Note: that other source gets the 2.5 as "5 x 0.5"; the right derivation is the average of the 3-instruction and 2-instruction paths, which happens to give the same number.

Note: the source that writes "40%" also says `B End` "is therefore the only one of practical concern". It has this backwards: `B End` is perfectly predicted and harmless, and `BEQZ` is the one of concern.

### Break-even accuracy

**Quiz:** Same code, `BEQZ` taken 50% of the time, misprediction penalty 30 instructions. Below what prediction accuracy is the if-converted version better?

**Answer:** 95%. With perfect prediction the branchy code averages 2.5 instructions, as computed above; the converted code costs 4. Let m be the misprediction rate and set the costs equal:

```text
2.5 + 30 x m = 4
30 x m = 1.5
m = 1.5 / 30 = 0.05
```

A misprediction rate of 5% is break-even, so the accuracy threshold is 1 - 0.05 = 0.95. Check: 2.5 + 0.05 x 30 = 2.5 + 1.5 = 4. Below 95% accuracy, mispredictions push the branchy code above 4 instructions and if conversion wins; above 95%, keep the branch.

Note: one source writes the last step as 1 - 0.5 = 0.95; it should be 1 - 0.05.

The threshold is demanding. The if-converted code pays only 1.5 instructions more than perfect prediction, and a 30-instruction penalty eats that margin at one miss in twenty.

## Conditional-move summary and the case for full predication

If conversion with conditional moves (the family that includes MIPS `MOVZ` and `MOVN` and x86 `CMOVcc`) has four properties. The lecture's summary slide (Figure 05-013) lists them and labels each one by whether if conversion actually needs it. The fourth property has two parts with different labels, so it takes two rows below.

| Property | Why it happens | Label |
|---|---|---|
| Needs compiler support | The compiler must find the branch and rewrite it as both paths plus selects | necessary |
| Removes hard-to-predict branches | The point of the exercise; such branches can be found by profiling | useful |
| Uses more registers | Both paths compute results, and both results must sit somewhere until the select | not strictly necessary |
| Executes more instructions: both paths | Work from the path that loses is still done | useful (this is predication) |
| Executes more instructions: the conditional-move selects | Extra instructions only to pick which result survives | not strictly necessary |

### Compiler support and backward compatibility

The hardware does nothing on its own. If the compiler does not perform if conversion, the branch stays in the code and the conditional moves go unused. This makes the approach less than fully backward compatible: once conditional moves are added to the ISA, only code compiled to use them benefits. Old binaries keep their branches, hard to predict or not.

### Which costs are inherent

Compiler support is the one hard requirement, covered above. Of the remaining rows, two are the reason to do if conversion at all: removing a hard-to-predict branch is the goal, and executing both paths is what predication means; you cannot predicate without doing the work of the path that turns out to be wrong.

The two rows labeled not strictly necessary are side effects of how a conditional move does the selection. Each path writes its result into its own register, and a separate conditional move then copies the winner into the real destination. In the MOVZ/MOVN quiz code this meant two scratch registers (R4, R5) and two extra instructions (MOVN, MOVZ) on top of the two ADDIs.

### Full predication

Both side effects disappear if every instruction, not only a move, can be made conditional. Under **full predication**, each instruction computes its result and then writes it to its destination only if its condition is true; otherwise the write is dropped. The instructions from the losing path still execute but leave no trace, so they can target the real destination register directly. There is no scratch register to hold a result that might be thrown away, and no select instruction to choose between two results, because only one result is ever written. The price is extensive ISA support: a condition has to be attached to every instruction. The next topic covers how Itanium does this.

Note: one source argues that the extra registers are unnecessary because comparisons can be made "directly against values in memory". That is not the lecture's reasoning. Full predication saves the registers because the losing path's result is never written, not because operands move to memory.

## Full predication hardware: Itanium qualifying predicates

### From a conditional-move opcode to condition bits everywhere

A conditional move, such as MIPS `MOVZ`/`MOVN` or x86 `CMOVcc`, is its own instruction. The instruction set needs a separate opcode to mark the move as conditional, and in practice one opcode per condition (move-if-zero, move-if-not-zero, move-if-greater, and so on). Predication through conditional moves is therefore confined to one kind of instruction: the move.

Full predication takes the other route. It keeps the ordinary opcodes (ADD, ADDI, loads, and the rest) and adds condition bits to every instruction. Each instruction word then carries a few bits that name the condition deciding whether the instruction writes its destination register. If the condition is false, the instruction still flows through the pipeline but its result is not written, as the previous topic described.

The cost is in the ISA: every instruction format must reserve room for the condition field. That is the "extensive ISA support" the previous topic said full predication requires.

### Itanium's qualifying predicate

Intel Itanium is the standard example of an ISA with full predication. Every Itanium instruction contains a field called the qualifying predicate (qp). The qp names a predicate register, and the value of that register decides whether the instruction's destination is written.

Take `ADD r1 = r2, r3`:

| Part | Value |
|---|---|
| Opcode | ADD |
| Destination register | r1 |
| Source registers | r2, r3 |
| Qualifying predicate (qp) | the predicate register that decides whether r1 is written |

The figure in the lecture shows this format: an Itanium instruction word laid out as opcode and register fields, with the qp field in the low bits.

The numbers:

- An Itanium instruction is 41 bits long.
- The 6 least significant bits are the qp field.
- 6 bits can name 2^6 = 64 different registers, so there are 64 predicate registers.
- Each predicate register is 1 bit wide. It holds the true/false result of an earlier condition check, written by a predicate-set instruction (the next topic uses `MP.EQZ`).

| Field | Width | Meaning |
|---|---|---|
| qp (least significant bits) | 6 bits | which of the 64 predicate registers gates this instruction |
| opcode and register fields | remaining 35 bits | the ordinary instruction: operation, destination, sources |
| Whole instruction | 41 bits | |

Note: the qp names a 1-bit predicate register that gates the write. It does not name the register being compared; the comparison happens earlier, in the predicate-set instruction that fills the predicate register. One source's description ("specify what register will be used to conduct a comparison for a conditional move") blurs these two steps.

Note: two sources write that the 6 bits select one of "the 64-bit conditional registers". The registers are 1 bit wide and there are 64 of them; "64-bit" is a slip for "64 one-bit". The same sentence in both sources says the predicates are 1-bit registers, so the reading is not in doubt.

Note: one source lists the source registers of `ADD r1 = r2, r3` as r1 and r2. They are r2 and r3; r1 is the destination.

## Full predication example

The lecture reuses the if-then-else from the MOVZ/MOVN quiz and converts it a second time, now with full predication. When R1 is 0 the program increments R3, otherwise it increments R2.

### The starting point

The lecture figure shows the original branchy code from the MOVZ/MOVN quiz:

```mips
      BEQZ R1, Else      # branch if R1 == 0
      ADDI R2, R2, 1     # then path: R1 != 0
      B    End
Else: ADDI R3, R3, 1     # else path: R1 == 0
End:
```

The conditional-move conversion from earlier in the lesson computes both results into spare registers and then selects:

```mips
      ADDI R4, R2, 1
      ADDI R5, R3, 1
      MOVN R2, R4, R1    # R2 = R4 if R1 != 0
      MOVZ R3, R5, R1    # R3 = R5 if R1 == 0
```

That is 4 instructions: 2 that do the work of both paths, and 2 conditional moves that write the right result back to R2 or R3.

### The fully predicated version

On Itanium the same code becomes:

```text
      MP.EQZ P1, P2, R1
(P2)  ADDI   R2, R2, 1
(P1)  ADDI   R3, R3, 1
```

The predicated-code figure shows this listing, with the predicates written p1 and p2.

- `MP.EQZ` is a predicate-set instruction. It tests whether R1 equals 0 and writes the result into two predicate registers, P1 and P2, which always hold opposite values. If R1 is 0, P1 is true and P2 is false; if R1 is not 0, P1 is false and P2 is true.
- Each `ADDI` carries a qualifying predicate in parentheses. Both instructions are fetched and executed, but only the one whose predicate is true writes its destination. With R1 = 0, the `(P1)` instruction updates R3 and the `(P2)` instruction has no effect. With R1 != 0, the reverse holds and R2 is updated.

The mapping matches the branchy code: R1 = 0 sends the branch to `Else`, which increments R3, and R1 = 0 is also the case that sets P1, which guards the R3 increment.

### What full predication saves

Compared with the conditional-move version, the predicated code drops both overheads named in the conditional-move summary. R4 and R5 are no longer needed, because each `ADDI` writes its real destination. MOVN and MOVZ are gone, because each instruction's predicate does the selecting.

What remains is the cost every form of predication pays: the work of both paths is executed, not just one.

### Instruction counts

| Version | Instructions executed | Misprediction risk |
|---|---|---|
| Branch (BEQZ) | 3 on the then path, 2 on the else path | yes |
| Conditional move (MOVZ/MOVN) | 4 | no |
| Full predication (Itanium) | 3 | no |

With each direction taken half the time, the branch averages 2.5 instructions, as in the MOVZ/MOVN quiz.

That 2.5 assumes perfect prediction; any misprediction adds its penalty on top. Full predication's 3 instructions sit between the ideal branch average of 2.5 and the conditional move's 4, and never pay a misprediction penalty. The gap of 0.5 instructions against the perfectly predicted branch is the net cost of executing both paths: one extra ADDI, partly offset by no longer needing the B End jump on the then path. Whether that price is worth paying depends on how often the branch mispredicts; the next topic's quiz works out the break-even for a similar if-then-else.

## Full predication quiz

This quiz applies full predication to a second if-then-else. It then asks how accurate the branch predictor must be before keeping the branch beats converting it.

### The code

The original code branches on R2:

```mips
  BEQZ R2, Else
  ADD  R1, R1, 1
  B    Done
Else:
  ADD  R1, R1, -1
Done:
```

If R2 is not zero, the "then" path runs `BEQZ`, `ADD R1, R1, 1` and the unconditional `B Done`, three instructions. If R2 is zero, the `Else` path runs `BEQZ` and `ADD R1, R1, -1`, two instructions.

The fully predicated version replaces the branch with a predicate-set instruction and two guarded ADDs:

```text
     MP.EQZ P1, P2, R2
(P?) ADD    R1, R1, 1
(P?) ADD    R1, R1, -1
```

`MP.EQZ P1, P2, R2` sets P1 when R2 == 0 and P2 when R2 != 0. The two predicates are always opposite.

The lecture figure shows the two listings side by side: the branchy code above, and the predicated form with the `(P?)` guards left blank for the student to fill in.

### Part 1: which predicates

**Quiz:** Which predicate guards each ADD in the converted code?

**Answer:**

```text
     MP.EQZ P1, P2, R2
(P2) ADD    R1, R1, 1
(P1) ADD    R1, R1, -1
```

R2 == 0 sends the original code to `Else`, which subtracts 1. That case sets P1, so P1 guards `ADD R1, R1, -1`. The "then" path, taken when R2 != 0, gets P2.

### Part 2: break-even prediction accuracy

**Quiz:** The code runs at a cycles per instruction (CPI) of 0.5 when there are no mispredictions, and a misprediction costs 10 cycles. Below what prediction accuracy for `BEQZ` should the compiler do the if conversion?

**Answer:** 97.5%.

The calculation compares cycles per execution of the code.

| version | instructions | cycles at CPI 0.5 | misprediction cost |
|---|---|---|---|
| predicated | 3, every time | 3 x 0.5 = 1.5 | none |
| branch | (3 + 2) / 2 = 2.5 on average | 2.5 x 0.5 = 1.25 | rate x 10 |

The branch average assumes each path runs half the time.

Step by step:

1. The predicated code always executes `MP.EQZ` and both ADDs: 3 instructions, 1.5 cycles.

   A CPI of 0.5 means two instructions per cycle, so 3 instructions cost 1.5 cycles only if the unused half of the last cycle can be filled with other work from the program. The lecture assumes it can.
2. The branch code executes 2.5 instructions on average: 1.25 cycles before mispredictions.
3. The two break even when mispredictions add 1.5 - 1.25 = 0.25 cycles per execution.
4. Each misprediction costs 10 cycles, so the break-even misprediction rate is 0.25 / 10 = 1/40 = 2.5%. One branch in 40 mispredicted.
5. The required accuracy is 1 - 0.025 = 0.975, or 97.5%.

Above 97.5% accuracy, keep the branch: its average cost stays below 1.5 cycles. Below 97.5%, do the if conversion. Even with a 10-cycle penalty, the predictor has to be right 39 times out of 40 to win. That says something about how cheap the predicated version is for short paths.

Note: one source writes the predicated cost as 0.5 x 3 + 0.5 x 3 = 1.5, a path-weighted sum in which both paths cost 3 instructions. The result is right, but the plain form is 3 instructions x CPI 0.5 = 1.5 cycles, since the predicated code has no paths.

Note: the same source ends by saying accuracy must be "at least 97.5% to avoid performing the if conversion". That is the correct direction: at or above 97.5% keep the branch, below it convert. The source also labels the pre-conversion average "2.5 cycles" in one step; 2.5 is instructions, and 1.25 is cycles.

## Lesson summary and abbreviations

### Summary

This lesson covered a second way to deal with control hazards. Branch prediction guesses one direction and pays a misprediction penalty when wrong. Predication avoids the guess: it does the work of both directions and keeps only the result of the correct one.

The compiler technique behind it is if conversion. It takes a branch that is hard to predict and rewrites the surrounding code so that the branch disappears. The converted code is longer, because it executes both paths, but it never mispredicts. Whether that trade pays off depends on how accurate the predictor would have been on the original branch: a well-predicted branch is cheaper to keep, and a poorly predicted one is cheaper to convert.

If conversion needs help from the instruction set. Selecting the right result with an ordinary branch only replaces one branch with another, so the hardware has to offer one of two kinds of special instruction:

- Conditional moves, such as MIPS `MOVZ` (move if zero) and `MOVN` (move if not zero), or x86 `CMOVcc` (conditional move on condition code `cc`), which copy a value into a register only if a condition holds. They need their own opcodes and extra temporary registers.
- Full predication, as in Itanium, where every instruction carries a qualifying predicate that decides whether it writes its result. This removes the extra moves and registers, leaving only the cost of doing both paths.

With control hazards handled, the next lesson turns to data hazards: how to keep instructions flowing through the pipeline when they depend on each other's results.

### Abbreviations

| Abbreviation | Meaning |
|---|---|
| ADDI | add immediate |
| CMOVcc | x86 conditional move on condition code cc |
| CPI | cycles per instruction |
| ISA | instruction set architecture |
| MIPS | Microprocessor without Interlocked Pipelined Stages |
| MOVN | move if not zero |
| MOVZ | move if zero |
| qp | qualifying predicate |

### Abbreviations from the branch-prediction lessons

| Abbreviation | Meaning |
|---|---|
| 2BP | 2-bit predictor |
| 2BC | 2-bit counter |
| 2BCs | 2-bit counters |
| ALU | arithmetic logic unit |
| BHT | branch history table |
| BTB | branch target buffer |
| IF | instruction fetch (the pipeline stage; unrelated to if conversion) |
| PC | program counter |
| PHT | pattern history table |
| RAS | return address stack |
| XOR | exclusive OR |
