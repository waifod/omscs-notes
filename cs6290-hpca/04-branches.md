# Lesson 04 - Branches

## Control hazards and a branch in the pipeline

Branches and jumps create control dependencies: the instruction to fetch next depends on an outcome the pipeline does not know yet. Every control hazard wastes pipeline cycles, and branches and jumps are common, so a processor that simply flushes the pipeline on each one performs poorly. This lesson covers how to avoid most of that cost.

### What a branch does

Take the conditional branch `BEQ R1, R2, Label` (branch if equal). It compares registers R1 and R2 and, if they are equal, continues execution at `Label`. The instruction does not store the address of `Label`. Its immediate field holds the offset from the next instruction's program counter (PC) to `Label`. With 4-byte instructions:

| Outcome | Condition | Next PC |
|---|---|---|
| Not taken | R1 != R2 | PC + 4 |
| Taken | R1 == R2 | PC + 4 + Imm |

Note: one source says only that the immediate is added to the PC, and another that the offset is added when the branch is taken; neither writes the + 4. Because the immediate is defined relative to the next instruction's PC, the offset is added to PC + 4, so PC + 4 + Imm is correct.

### The branch in a five-stage pipeline

The pipeline has five stages: fetch (F), decode and register read (D), arithmetic logic unit (ALU, written A in the tables), memory (M) and write-back (W). `BEQ` is fetched in cycle C1. In C2 it is in D and reads R1 and R2, but the comparison has not happened, so F must fetch something without knowing which path is right. Call it `?1`. In C3 `BEQ` is in A, `?1` is in D and `?2` is in F. The comparison finishes at the end of C3, and only then is the outcome known.

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | BEQ | ... | ... | ... | ... |
| C2 | ?1 | BEQ | ... | ... | ... |
| C3 | ?2 | ?1 | BEQ | ... | ... |
| C4 | next | X | X | BEQ | ... |

The table shows the misprediction case. The two possibilities are:

1. `?1` and `?2` came from the correct path (fall-through or target). They continue down the pipeline, and the branch costs 1 cycle like any other instruction.
2. They came from the wrong path. In C4 both are cancelled (X) and fetch restarts at the correct PC. The branch effectively takes 3 cycles: its own plus the two wasted slots.

Note: the sources describe the misprediction as "the branch takes 3 cycles" and as "a 2-instruction penalty". These are the same fact. The total cost is 3 cycles; the penalty above the normal 1 cycle is 2.

### Why fetching something beats fetching nothing

A pipeline could refuse to fetch after a branch until it resolves. That guarantees two empty slots behind every branch. Fetching a guess and cancelling it when wrong costs the same two slots, but only some of the time. Paying the penalty occasionally beats paying it always.

### What is known at fetch time

At the end of F for `BEQ`, the processor has only the 4-byte instruction word. It has not decoded it, so it does not know the instruction is a branch at all, let alone its condition or target. Yet in the very next cycle it must choose what to fetch. The only information available for that choice is the address (PC) of the instruction just fetched. Any branch prediction scheme has to work from that address alone, which is the constraint the rest of the lesson builds on.

## Prediction requirements, accuracy and CPI, benefit quiz

### What a predictor has to guess

The previous section ended with the constraint: at fetch, the predictor has only the PC. From that PC alone it must answer three questions (the requirements slide lists exactly these):

1. Is this instruction a branch?
2. If it is a branch, is it taken?
3. If it is taken, what is the target PC?

The first two collapse into one: is this a taken branch, or anything else? A non-branch and a not-taken branch lead to the same action, fetching the next sequential instruction. The predictor therefore needs a direction guess ("taken branch or not") and, for the taken case, a target.

### Accuracy and cycles per instruction

The cost of mispredictions shows up in cycles per instruction (CPI):

```
CPI = 1 + (mispredictions / instruction) x (penalty / misprediction)
```

- The `1` is the ideal pipeline with no hazards. In general this is a base CPI; the lecture examples fix it at 1.
- `mispredictions / instruction` is a rate set by the predictor's accuracy and by how many instructions are branches. If a fraction `b` of instructions are branches and the predictor is right on a fraction `acc` of them (and never wrong on non-branches), the rate is `(1 - acc) x b`.
- `penalty / misprediction` is set by the pipeline: the later the stage where a branch resolves, the more wrongly fetched cycles are thrown away. A branch resolved in stage `k` costs `k - 1` cycles when mispredicted.

Note: one source labels the `mispredictions / instruction` term "predictor accuracy". It is a misprediction rate; accuracy determines it but runs the other way (higher accuracy, lower rate).

### Worked comparison: shallow versus deep pipeline

Assume 20% of instructions are branches, a common figure for real programs, and that non-branches are always predicted correctly. Pipeline A resolves branches in stage 3 (penalty 2); pipeline B resolves them in stage 10 (penalty 9). The accuracy slide tabulates this case.

| Branch accuracy | Misprediction rate | Pipeline A (penalty 2) | Pipeline B (penalty 9) |
|---|---|---|---|
| 50% | 0.5 x 0.2 = 0.1 | 1 + 0.1 x 2 = 1.2 | 1 + 0.1 x 9 = 1.9 |
| 90% | 0.1 x 0.2 = 0.02 | 1 + 0.02 x 2 = 1.04 | 1 + 0.02 x 9 = 1.18 |
| Speedup (50% to 90%) | | 1.2 / 1.04 = 1.15 | 1.9 / 1.18 = 1.61 |

The better predictor helps both pipelines, but the gain grows with depth: 15% for the shallow one, 61% for the deep one. Pipeline B is closer to a modern processor, which is why branch predictor research has not stopped. Modern predictors are well above 90% accurate on branches, and a deep pipeline needs them to be.

### Quiz: benefit of a perfect predictor

**Quiz:** A five-stage pipeline resolves branches in stage 3 (the ALU stage). Without prediction, it fetches nothing until it is certain which instruction comes next. The program runs many iterations of:

```
LOOP:
  ADDI R1, R1, -1
  ADD  R2, R2, R2
  BNEZ R1, LOOP
```

ADDI is add immediate (here, decrement R1); BNEZ is branch if not equal to zero.

What speedup does a perfect predictor (always knows the next fetch address) give over no prediction?

**Answer:** 7 / 3 = 2.33. Without prediction, the next fetch waits until the current instruction is understood well enough:

| Instruction | Next PC known after | Cycles (no prediction) | Cycles (perfect) |
|---|---|---|---|
| ADDI | decode, stage 2 (it is not a branch) | 2 | 1 |
| ADD | decode, stage 2 | 2 | 1 |
| BNEZ | ALU, stage 3 (direction and target) | 3 | 1 |
| Per iteration | | 7 | 3 |

Every non-branch pays a 1-cycle bubble because the processor cannot know it is a non-branch until decode, and the branch pays 2 bubbles. A perfect predictor removes all bubbles, so each instruction takes 1 cycle.

The lesson from the quiz is that even non-branches suffer when the processor refuses to guess. That observation motivates the simplest possible predictor, covered in the next topic.

## Predict not-taken and the multiple-predictions quiz

### Refusing to predict versus predicting not-taken

Use the five-stage pipeline from the first section, with branches resolved at the end of A. The benefit quiz already gave the cost of refusing to predict: 2 cycles per non-branch, because it is only known to be a non-branch after decode, and 3 per branch. Predicting not-taken means always fetching the next sequential instruction, as if no instruction were a taken branch. The slide compares the two:

| Strategy | Branch | Non-branch |
|---|---|---|
| Refuse to predict (stall until sure) | 3 cycles | 2 cycles |
| Predict not-taken (always increment PC) | 1 cycle if actually not taken, 3 if actually taken | 1 cycle |

Predict not-taken is never worse. On non-branches the guess is always right, so there is no penalty at all. On branches the cost is either the same 3 cycles or better. Since it costs nothing to implement (next paragraph), virtually every pipelined processor does at least this much prediction.

### The not-taken predictor

The not-taken predictor is the simplest predictor there is: add the instruction size to the PC. The hardware already does this for normal sequential execution, so it needs no extra logic, no table and no memory.

Its accuracy follows from two rules of thumb:

- About 20% of instructions are branches, so 80% are non-branches, which the predictor always gets right.
- About 60% of branches are taken, so 40% of branches are not taken and are also predicted correctly.

Step by step:

- Correct = 80% + (100% - 60%) x 20% = 80% + 40% x 20% = 80% + 8% = 88%.
- Incorrect = 60% x 20% = 12%.

With the CPI formula from the previous section:

CPI = 1 + 0.12 x penalty

In the five-stage pipeline the penalty is 2 cycles (the two wrong-path instructions fetched before the branch resolves), so CPI = 1 + 0.12 x 2 = 1 + 0.24 = 1.24.

### Multiple-predictions quiz

**Quiz:** Five-stage pipeline, branches resolve in the third stage (A), not-taken predictor. Both branches below are branch-if-not-equal (BNE) instructions and are actually taken; A, B, C, X, Y and Z are non-branch instructions. How many cycles are wasted on mispredictions before instruction Y is reached?

```
      BNE R1, R2, LABEL_A   # taken
      BNE R1, R3, LABEL_B   # taken
      A
      B
      C
LABEL_A:
      X
      Y
LABEL_B:
      Z
```

**Answer:** 2 cycles. The first BNE is fetched in C1. The not-taken predictor then fetches the second BNE in C2 and A in C3. The first BNE resolves at the end of C3 and finds it should have jumped to X, so in C4 the second BNE and A are cancelled and X is fetched. Y follows in C5.

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | BNE (1st) | | | | |
| C2 | BNE (2nd) | BNE (1st) | | | |
| C3 | A | BNE (2nd) | BNE (1st), resolves taken | | |
| C4 | X | cancelled | cancelled | BNE (1st) | |
| C5 | Y | X | cancelled | cancelled | BNE (1st) |

A perfect predictor would have fetched X in C2 and Y in C3, so the misprediction costs two cycles.

Two branches were mispredicted here, but the cost is the same as if the second BNE were an ordinary instruction. The second BNE was flushed before it reached A, so it never resolved and never triggered a flush of its own. It also would never have executed on the correct path, since the first branch jumps past it. The lesson is that after a misprediction what matters is getting to the correct path quickly. Wrong-path branches that are squashed before resolving add no penalty.

Note: one source's second pipeline table writes the flush into row C3, while the first BNE is still in A. The branch only resolves at the end of C3, so the cancellation takes effect in C4, when the correct instruction X is fetched, as in the branch-in-a-pipeline example. The count of 2 wasted cycles is unaffected.

## Why better prediction pays, Prescott quiz, and history as input

The predict not-taken predictor costs nothing beyond the PC increment the processor already does, and it is right for about 88% of instructions. A better predictor needs extra hardware. The question is whether the extra hardware buys enough performance to justify itself. The lecture answers it with a table that compares the two predictors on three pipelines. It repeats the shallow-versus-deep comparison from the accuracy section with different numbers and adds a third, 4-wide pipeline.

### CPI with not-taken versus a 99% predictor

Every row uses the CPI formula from earlier, with the ideal CPI in place of the 1, since a wide pipeline has an ideal CPI below 1.

The not-taken predictor mispredicts 12% of instructions (0.12); the better predictor is right 99% of the time and mispredicts 0.01. The penalty is the number of cycles between fetching the branch and resolving it: resolving at stage 3 costs 2 cycles, at stage 11 costs 10.

| Pipeline | Resolves at | Penalty | CPI, not-taken (88%) | CPI, better (99%) | Speedup |
|---|---|---|---|---|---|
| 5-stage, 1 instruction/cycle | stage 3 | 2 cycles | 1 + 0.12 x 2 = 1.24 | 1 + 0.01 x 2 = 1.02 | 1.24 / 1.02 = 1.22 |
| 14-stage, 1 instruction/cycle | stage 11 | 10 cycles | 1 + 0.12 x 10 = 2.2 | 1 + 0.01 x 10 = 1.1 | 2.2 / 1.1 = 2.0 |
| 14-stage, 4 instructions/cycle | stage 11 | 10 cycles (40 instruction slots) | 0.25 + 0.12 x 10 = 1.45 | 0.25 + 0.01 x 10 = 0.35 | 1.45 / 0.35 = 4.14 |

Step by step for the last row: a 4-wide pipeline finishes 4 instructions per cycle at best, so its ideal CPI is 1/4 = 0.25. The misprediction terms are 0.12 x 10 = 1.2 and 0.01 x 10 = 0.1. Adding the ideal CPI gives 1.45 and 0.35, and 1.45 / 0.35 = 4.142, which rounds to 4.14. This 4-wide, 14-stage design is the one closest to a modern processor. In instructions per cycle, the not-taken predictor leaves the 4-wide machine at 1 / 1.45 = 0.69, worse than a scalar pipeline. The 99% predictor brings it to 1 / 0.35 = 2.9, close to its ideal of 4.

The pattern is the point: the same accuracy gain is worth 1.22x on a short scalar pipeline, 2x on a deep one, and 4.14x on a deep, wide one. Better prediction helps everywhere, and the help grows with depth and with issue width.

Note: one source rounds the 4-wide speedup to "a speedup of 4"; the computed value is 4.14.

Note: one source lists the 4-wide penalty as 40 instructions while its CPI formula multiplies by 10. Both are right about different things. The flush lasts 10 cycles, which is what CPI counts; in those 10 cycles a 4-wide machine loses 4 x 10 = 40 instruction slots.

### Wasted work per misprediction

A second view of the same table counts the fetched instructions thrown away on each misprediction: 2 for the 5-stage pipeline, 10 for the 14-stage one, and 4 x 10 = 40 for the 4-wide one. A deeper pipeline has more instructions in flight behind an unresolved branch, and a wider one has several per stage. Both multiply the waste, so accuracy matters most on exactly the machines people build.

### Predictor impact quiz (Pentium 4 Prescott)

**Quiz:** The Intel Pentium 4 "Prescott" fetches, runs through 29 further stages, and resolves branches at stage 31. It predicts branches and issues several instructions per cycle. A program has 20% branches, 1% of branches mispredicted, and an overall CPI of 0.5. If a worse predictor mispredicts 2% of branches, what is the new CPI?

**Answer:** 0.56. First recover the ideal CPI X (the CPI with a perfect predictor). Resolving at stage 31 means a penalty of 31 - 1 = 30 cycles. Mispredictions per instruction are 0.2 x 0.01 = 0.002, so the misprediction term is 0.002 x 30 = 0.06. From 0.5 = X + 0.06, X = 0.44. With 2% mispredicted: 0.2 x 0.02 = 0.004, times 30 is 0.12, and 0.44 + 0.12 = 0.56. Doubling a 1% misprediction rate raises CPI by 12%, which is a lot for one percentage point.

Note: one source describes the pipeline as "fetch, then 29 stages, then resolve at stage 31." Fetch is stage 1 and the 29 stages are 2 through 30, so resolution at stage 31 gives the 31 - 1 = 30-cycle penalty the quiz uses. Another source has the numbers only in an image.

### How to predict better: use history

The not-taken predictor computes the next PC from the current one alone:

```
PC_next = f(PC_now)        (implemented as PC_now + 4)
```

With only PC_now as input, nothing beats this. Three facts would help: whether the instruction is a branch, whether it is taken, and its offset field, which gives the target. As the first section showed, none of them is known at fetch time.

What the processor can know is how the instruction at PC_now behaved the previous times it ran. Branches tend to repeat the same behavior or follow regular patterns, so past behavior predicts future behavior well. The better predictor takes that history as a second input:

```
PC_next = f(PC_now, history(PC_now))
```

Every predictor in the rest of the lesson, starting with the branch target buffer in the next topic, is a particular choice of what history to keep and what f to apply to it.

## Branch target buffer: structure, sizing, indexing, quiz

### What the BTB does

The branch target buffer (BTB) is the simplest predictor that uses history. It is a table indexed by the current PC, written PC_NOW, and each entry holds the best guess for the next PC to fetch, PC_NEW. In the lecture figure, PC_NOW goes into the table, a predicted PC_NEW comes out, and a second path writes the table after the branch resolves.

The update works as follows:

1. At fetch, PC_NOW indexes the BTB and the predicted PC_NEW is fetched next.
2. PC_NOW and the prediction travel down the pipeline with the instruction.
3. When the branch resolves, the actual next PC is known and is compared with the prediction.
4. If they match, nothing happens. If they differ, it is a misprediction: PC_NOW indexes the BTB again and the actual next PC is written into that entry for next time.

### How big it would have to be

The BTB has two requirements that pull in opposite directions, as the sizing slide sets out:

| Requirement | Pushes the table to be |
|---|---|
| Lookup must finish in 1 cycle, so the next fetch is not delayed | small |
| Each entry holds a full target address: 8 bytes with 64-bit addresses | large |
| One entry for every PC that can be fetched | large, as large as the program itself |

An entry per instruction is not realistic. The fix is to drop the third requirement.

### A realistic BTB

The BTB only needs entries for instructions likely to execute soon, which is the point of the realistic-BTB slide. It behaves somewhat like a cache of recently used PCs. A loop of 100 instructions needs about 100 entries: the first iteration fills them, and every later iteration hits the same entries, which stay unchanged while the loop runs. When the program moves on, new code overwrites the old entries, which is fine because the old code is no longer running.

Suppose timing experiments show that 1024 entries can be read in one cycle. The PC-to-entry mapping then has to be trivial, because any time spent computing an index comes out of the same cycle and would force a smaller table. The cheapest mapping is to take bits of the PC directly. With 1024 entries, the index needs log2(1024) = 10 bits.

Those bits come from the low end of the PC, the least-significant bits (LSBs), not the most-significant bits (MSBs). Instructions near each other in a program share their high bits: an `ADD` at 0x24AC and a `MUL` at 0x24B0 both start with 0x24, so MSB indexing would map them to the same entry and they would keep overwriting each other. The LSBs differ between neighbouring instructions, so nearby code spreads across distinct entries.

### Word alignment

The "low 10 bits" rule needs one correction. With fixed 4-byte instructions that must be word-aligned, every PC is a multiple of 4, so its two lowest bits are always 00. Indexing with bits 9..0 would then only produce indices that are multiples of 4: 0, 4, 8, ..., 1020, which is 256 of the 1024 entries. Three quarters of the table would never be used.

The fix is to skip the two always-zero bits and use the next 10: bits 11..2.

Note: one source says bits "12-2" for the 1024-entry case. That is 11 bits; 10 index bits starting at bit 2 end at bit 11, so the range is 11..2.

**Quiz:** A BTB has 1024 entries, numbered 0 to 1023. Instructions are a fixed 4 bytes and word-aligned, and the PC is 32 bits. Which entry does PC = 0x0000AB0C use?

**Answer:** 0x2C3 (707 in decimal). Skip the two low bits, which are always 00, and take the next 10 bits.

Step by step:

1. The upper hex digits are zero, so only 0xAB0C matters. In binary: A = 1010, B = 1011, 0 = 0000, C = 1100, giving `1010 1011 0000 1100`.
2. Bits 1..0 are `00`, the alignment padding. Drop them.
3. Bits 11..2 are, from bit 11 down: 1, 0, 1, 1, 0, 0, 0, 0, 1, 1, so `1011000011`.
4. Regrouped from the right as `10 1100 0011`, that is 0x2C3.
5. In decimal: 512 + 128 + 64 + 2 + 1 = 707.

Equivalently, shift right by 2 (0xAB0C / 4 = 0x2AC3) and keep the low 10 bits of the result: 0x2AC3 AND 0x3FF = 0x2C3.

The answer slide marks the bits like this, with `|` under the first and last index bits (bits 11 and 2) and `^` under the padding zeros:

```
  A   B   0   C
  1010101100001100
      |        |^^
```

The quiz is the point where the naive rule fails: using bits 9..0 directly would give 0x30C, a multiple of 4, and waste most of the table.

## Direction predictor (1-bit BHT) and the BTB/BHT quizzes

### The branch history table

The BTB answers "where does this branch go". A second table answers "is this a taken branch at all". That table is the branch history table (BHT). Like the BTB, it is indexed by the LSBs of the current PC (PC_NOW), skipping the always-zero byte-offset bits.

The simplest BHT entry is a single bit:

| Entry | Meaning | Next fetch |
|---|---|---|
| 0 | not a taken branch | PC + 4; the BTB is not read |
| 1 | taken branch | target read from the BTB |

In the lecture figure, PC_NOW feeds both tables, and the BHT bit selects between the incremented PC and the BTB's target. When the instruction resolves, the BHT entry is written with the outcome. If it was a taken branch, the entry becomes 1 and the target is written into the BTB. If it was a non-branch or a not-taken branch, the entry becomes 0 and the BTB is not touched, so the BTB only holds targets that are really needed.

Because each entry is one bit, the BHT can have many entries and few conflicts, while the BTB stays small, since it needs entries only for branches that are taken.

Note: one source writes "least insignificant bits"; least-significant bits is meant.

### Shared quiz setup

All five quizzes use this program, with 4-byte instructions so consecutive addresses differ by 4:

```
      MOV R2, 100        # 0xC000
      MOV R1, 0          # 0xC004
Loop: BEQ R1, R2, Done   # 0xC008
      ADD R4, R3, R1     # 0xC00C
      LW  R4, 0(R4)      # 0xC010
      ADD R5, R5, R4     # 0xC014
      ADD R1, R1, 1      # 0xC018
      B   Loop           # 0xC01C
Done:                    # 0xC020
```

Quizzes 1 to 4 assume a 16-entry BHT and a 4-entry BTB, both predicting perfectly, so no wrong-path instruction is ever fetched.

R1 starts at 0 and R2 at 100. BEQ is checked with R1 = 0, 1, ..., 100: 101 checks. It falls through 100 times and is taken once, on the 101st check, when R1 = R2 = 100. The loop body, including B Loop, runs 100 times.

**Quiz 1:** How many times is the BHT accessed for each instruction?

**Answer:** MOV R2 1, MOV R1 1, BEQ 101, and 100 each for ADD, LW, ADD, ADD and B Loop. The BHT is read on every fetch, because at fetch the processor does not yet know whether the instruction is a branch. The total is 2 + 101 + 5 x 100 = 603 accesses, one per executed instruction.

Note: one source's explanation says BEQ "only executes once", which contradicts its own count of 101; 101 is right. The same passage writes "BHB" for BHT.

**Quiz 2:** Which BHT entry does each instruction use?

**Answer:** 0xC000 through 0xC01C map to entries 0 through 7 in order. With 16 entries the index is 4 bits, taken from address bits 5:2, just above the 2-bit byte offset:

| Address | Low 8 bits | Bits 5:2 | Entry |
|---|---|---|---|
| 0xC000 | 0000 0000 | 0000 | 0 |
| 0xC004 | 0000 0100 | 0001 | 1 |
| 0xC008 | 0000 1000 | 0010 | 2 |
| 0xC00C | 0000 1100 | 0011 | 3 |
| 0xC010 | 0001 0000 | 0100 | 4 |
| 0xC014 | 0001 0100 | 0101 | 5 |
| 0xC018 | 0001 1000 | 0110 | 6 |
| 0xC01C | 0001 1100 | 0111 | 7 |

Had the code reached entry 15 (bits ...11 1100), the next instruction would wrap to entry 0. This program is too short for that.

**Quiz 3:** How many times is the BTB accessed for each instruction?

**Answer:** BEQ 1, B Loop 100, every other instruction 0. The BTB is read only when the BHT says taken; a not-taken prediction just increments the PC. BEQ is taken once (the exit) and B Loop all 100 times.

**Quiz 4:** Which BTB entry does each instruction use?

**Answer:** With 4 entries the index is 2 bits, address bits 3:2. BEQ at 0xC008 (low bits 10 00) uses entry 2; B Loop at 0xC01C (low bits 11 00) uses entry 3. The other instructions use no entry, since they are never predicted taken.

Note: one source's answer table labels the column "BHT Entry" and its explanation says "BHT entries" where BTB is meant. It also says the "four least-significant bits" are used; a 4-entry table needs log2(4) = 2 index bits, which is what its own bit split shows.

### Quiz 5: a real 1-bit BHT

The BHT is now 16 one-bit entries, all initialized to 0 (predict not taken). The BTB is still 4 entries and perfect.

**Quiz 5:** How many mispredictions occur for each instruction?

**Answer:** BEQ 1, B Loop 1, all others 0, for 2 in total. Every instruction has its own BHT entry (quiz 2), so there is no aliasing. Step by step:

1. Each non-branch's entry stays 0 (not taken), which is always right for it.
2. Iteration 1: BEQ falls through, and its entry (entry 2, value 0) predicts that correctly. B Loop is taken but its entry (entry 7) holds 0: one misprediction, and the entry becomes 1.
3. Iterations 2 to 100: BEQ still falls through (correct), B Loop is taken and its entry is now 1 (correct).
4. 101st check: BEQ is taken while its entry is 0: one misprediction, and the entry becomes 1.

That is 2 mispredictions in 603 executed instructions.

Note: one source says no collisions occur "in the BTB table" while citing the unique BHT entries of quiz 2; the BHT is meant.

A 1-bit predictor suits a long loop like this one. It does worse on other code, such as loops with few iterations.

## Problems with the 1-bit predictor

The 1-bit predictor of the previous topic keeps one bit per BHT entry and simply predicts whatever the branch did last time. That handled the 100-iteration loop of the quizzes with two mispredictions. The lecture slides on this topic sort branches into the ones a 1-bit predictor handles well, the ones it handles poorly, and the ones where it is worst. Below, T means taken and N means not taken.

### Where it works

- Branches that are always taken or always not taken. If the initial bit is wrong, the branch mispredicts once, the bit flips, and every later prediction is right. One misprediction spread over many executions costs almost nothing.
- Branches that are heavily biased: taken far more often than not taken, or the reverse. Mispredictions still happen, but they are rare enough to be amortized over the run.

### The anomaly costs two mispredictions

The biased case hides the weakness. Take a branch that is almost always taken and has one odd outcome, an anomaly, in the middle. The bit starts at T because of the earlier taken outcomes.

| Outcome | T | T | T | T | N | T | T | T |
|---|---|---|---|---|---|---|---|---|
| Prediction (bit before update) | T | T | T | T | T | N | T | T |
| Result | right | right | right | right | wrong | wrong | right | right |

Step by step:

1. The first four outcomes are T, the bit is T, all four are predicted correctly.
2. The fifth outcome is N against a bit of T: misprediction 1. The bit flips to N.
3. The sixth outcome is T again, but the bit now says N: misprediction 2. The bit flips back to T.
4. The last two are predicted correctly.

One anomaly cost two mispredictions: 2 of the 8 predictions were wrong, 75% accuracy, where a predictor that ignored the anomaly would have been wrong only once. The bit "changes its mind" completely on a single outcome, so it is wrong on the anomaly and again on the return to normal.

### Where it does poorly

- Branches whose bias is weak: taken somewhat more often than not taken, or the reverse, but not by much. Each short run of the minority outcome is an anomaly: the bit mispredicts when the run starts and again when it ends, so the errors pile up.
- Short loops. The loop branch is right only while the program stays in the loop. Its exit leaves the bit at N, so the next time the loop runs, its first taken outcome mispredicts as well.

A worked example of the short-loop case, for a backward loop branch that is taken on every iteration except the last:

| Loop length | Outcomes per run of the loop | Mispredictions per run (after the first) | Misprediction rate |
|---|---|---|---|
| 3 iterations | T T N | 1 on entry (bit is N from the last exit) + 1 on exit = 2 | 2 of 3, 67% |
| 100 iterations | 99 T, then N | 1 on entry + 1 on exit = 2 | 2 of 100, 2% |

The two mispredictions per run are the same in both cases. The long loop amortizes them; the short loop does not.

### Where it is worst

The 1-bit predictor is worst when the counts of taken and not-taken outcomes are about equal. There, anomalies stop being rare and become the normal behavior. In the extreme of a branch that strictly alternates (T N T N ...), the bit always holds the previous outcome, which is always the wrong one, so every prediction is a misprediction.

The obvious next fix is to stop one outcome from flipping the prediction. That is the 2-bit counter of the next topic.

## The 2-bit counter and its worst-case sequence

The 1-bit predictor flips its prediction after every misprediction, so a single odd outcome costs it two mispredictions: one for the odd outcome and one for the normal outcome that follows. The 2-bit counter (2BC), also called the 2-bit predictor, adds one bit of memory to each BHT entry to fix this.

### The two bits

- The MSB is the **prediction bit**. It plays the same role as the single bit of the 1-bit predictor: 0 predicts not taken, 1 predicts taken.
- The LSB is the **hysteresis bit**, also called the conviction bit. It records how sure the predictor is of the prediction bit.

| Bits | State | Predicts |
|---|---|---|
| 00 | Strong not-taken (SN) | not taken |
| 01 | Weak not-taken (WN) | not taken |
| 10 | Weak taken (WT) | taken |
| 11 | Strong taken (ST) | taken |

### State machines

The lesson draws the two predictors side by side as state diagrams:

- **1-bit predictor:** two states, 0 and 1. A taken outcome moves to 1, a not-taken outcome moves to 0. Every misprediction changes the prediction.
- **2-bit counter:** four states in a row, 00, 01, 10, 11. A taken outcome moves one step right, a not-taken outcome one step left. The ends do not wrap: taken in 11 stays at 11, not taken in 00 stays at 00.

That second diagram is a **saturating counter**: increment on taken, decrement on not taken, clamp at 0 and 3. The prediction is the counter's top bit. This makes the hardware simple.

### Why one anomaly now costs one misprediction

From a strong state, one wrong guess only moves the counter into the weak state on the same side, so the prediction does not change. From 00 it takes two taken outcomes in a row (00 to 01 to 10) before the counter predicts taken. Branches with stable behavior spend most of their time in a strong state, so a lone anomaly costs one misprediction. Only a real change of behavior, which walks the counter through both weak states, costs two.

Take the outcome sequence T T T T N T T T (T and N as before), with the counter already in 11:

| Outcome | T | T | T | T | N | T | T | T |
|---|---|---|---|---|---|---|---|---|
| State before | 11 | 11 | 11 | 11 | 11 | 10 | 11 | 11 |
| Predicts | T | T | T | T | T | T | T | T |
| Correct? | yes | yes | yes | yes | no | yes | yes | yes |

The N moves the counter from 11 to 10, which still predicts taken, so the next T is predicted correctly and moves it back to 11. Total: 1 misprediction. The 1-bit predictor on the same sequence mispredicts the N and the T after it, for 2.

### The worst-case sequence

**Quiz:** A 2-bit counter starts at SN (00). Is there a sequence of outcomes that it never predicts correctly? If so, give its first five outcomes.

**Answer:** Yes: T T N T N. Each step:

| Step | State before | Predicts | Outcome | Correct? | State after |
|---|---|---|---|---|---|
| 1 | 00 (SN) | N | T | no | 01 (WN) |
| 2 | 01 (WN) | N | T | no | 10 (WT) |
| 3 | 10 (WT) | T | N | no | 01 (WN) |
| 4 | 01 (WN) | N | T | no | 10 (WT) |
| 5 | 10 (WT) | T | N | no | 01 (WN) |

The first two taken outcomes walk the counter up into the weak-taken state. From then on the outcomes alternate, and each one bounces the counter between the two weak states, always landing on the side opposite to the next outcome. Every prediction is wrong.

To build such a sequence for any predictor, make each outcome the opposite of what the predictor currently predicts. From a strong state, one outcome against the prediction reaches a weak state. From there, outcomes that alternate against each prediction keep the counter bouncing between the two weak states.

This particular counter could be modified so that this sequence stops being a total loss, but that only moves the problem. Every predictor has some sequence on which it mispredicts 100% of the time. A good predictor makes that sequence rare in real programs, not impossible.

## 2-bit counter initialization and wider counters

### Where should the counter start?

Each entry of the BHT now holds a 2BC, with the four states from the previous section. Before a branch has run, the hardware knows nothing about it, so the starting state is a guess. The lecture slide compares a strong start (00) with a weak start (01) on a few short outcome sequences. In each trace below, the state shown is the one used for that prediction.

| Start | Outcomes | States used | Result |
|---|---|---|---|
| 00 (strong) | N N N | 00 00 00 | all correct |
| 00 (strong) | T T T T | 00 01 10 11 | wrong, wrong, right, right: 2 mispredictions |
| 01 (weak) | N N N | 01 00 00 | all correct |
| 01 (weak) | T T T T | 01 10 11 11 | wrong, right, right, right: 1 misprediction |

If the first guess is right, both starts predict perfectly. If it is wrong, a strong start pays two mispredictions before it flips and a weak start pays one. On this evidence a weak start looks better, and either weak state (01 or 10) gives the same one-miss behavior. If a weak start is used, weak taken is the slightly better choice, because taken branches are a little more common than not-taken ones.

### The alternating branch

The lecture then turns to a branch that flips every time, T N T N.

| Start | Outcomes | States used | Predictions | Mispredictions |
|---|---|---|---|---|
| 00 (strong) | T N T N | 00 01 00 01 | N N N N | 2 of 4 (every T) |
| 01 (weak) | T N T N | 01 10 01 10 | N T N T | 4 of 4 |

From 00, each T only moves the counter to 01, which still predicts not-taken, so the following N is predicted correctly and the counter drops back to 00. From 01, each T crosses into 10 (predict taken) just in time for an N, and each N crosses back into 01 just in time for a T. The counter always predicts the previous outcome, which is the worst possible strategy for an alternating branch.

The 100% figure depends on phase. If the same 01 counter saw N T N T instead, it would predict N, N, N, N and miss only half the time. The general point holds anyway: some start state and some sequence always produce constant mispredictions, and no start is best for every program.

### What to do in practice

Real branches are mostly stable, and strict alternation is uncommon. For a stable branch, the start state only affects the first one or two executions, and that cost is amortized over the rest of the run. Designers usually start every counter at 00, the simplest state to reset to.

Note: the sources agree on these facts and differ only in emphasis. One says a weak start is usually better but 00 is fine. One says no start is best, so use 00. The third says the choice hardly matters and most designs use 00.

### More bits than two?

Going from one bit to two helps because a single one-off outcome no longer flips the prediction. Adding a third or fourth bit extends the same idea. A 3-bit counter has eight states, and the top bit still gives the prediction. From the strongest state it takes four opposite outcomes in a row to change the prediction.

- Cost: storage per BHT entry grows in proportion to the bit count. A 3-bit counter is 1.5 times the size of a 2-bit one, so a BHT of the same area has fewer entries.
- Benefit: more hysteresis (the counter holds its current prediction for longer before switching), which helps only when anomalous outcomes arrive in streaks, a run of several opposite outcomes inside an otherwise stable pattern.

Such streaks happen sometimes but not often. Three bits might occasionally pay off. Four or more bits are usually not worth it, and the 2-bit counter remains the standard choice.

Wider counters also do nothing for a branch that switches often, like the alternating branch above. A deeper counter only resists change for longer, which makes the miss rate on a flip-flopping branch no better. Predicting those branches takes a different idea: using the branch's recent outcome history, which the next topic covers.

## History-based prediction and the 1-bit history predictor

### Why history

Some branches switch direction often but in a fixed, repeating way. Write a branch's outcomes as a string of T and N, with `(...)*` meaning "repeat forever". Two examples are `(NT)*` (N T N T ...) and `(NNT)*` (N N T N N T ...). Both are fully predictable, yet a counter of any width (1-bit, 2-bit or more) does poorly on them. A counter can only follow the majority outcome: `(NT)*` has none, and on `(NNT)*` following the majority (N) still misses every T.

A history-based predictor does something else. It records the branch's most recent outcomes (its history) and learns what usually follows each history. In the lecture figure, this is a lookup from "what just happened" to "what comes next":

| Pattern | History looked at | Prediction |
|---|---|---|
| `(NT)*` | last outcome N | T |
| `(NT)*` | last outcome T | N |
| `(NNT)*` | last two N N | T |
| `(NNT)*` | last two N T | N |
| `(NNT)*` | last two T N | N |

`(NT)*` needs one outcome of history; `(NNT)*` needs two, since a single N is followed sometimes by N and sometimes by T. The predictor learns this mapping as the program runs.

### Structure of the 1-bit history predictor

The PC still indexes the BHT, as with the plain direction predictor. What changes is the entry. Each entry holds:

- one history bit H, the branch's last outcome (0 = N, 1 = T);
- two 2BCs, one used when H = 0 and one when H = 1.

In the lecture figure, the PC selects a BHT entry, and inside it H acts as a selector between the two counters. Each counter has the usual four states, SN, WN, WT and ST.

One prediction step:

1. H picks a counter; that counter's upper bit is the prediction.
2. When the branch resolves, the chosen counter moves toward the actual outcome (up on T, down on N, saturating at SN and ST).
3. H is overwritten with the actual outcome.

Below, the state of an entry is written `(H, counter for H=0, counter for H=1)`.

### Worked trace: `(TN)*` from `(0, SN, SN)`

The trace starts on a T, so the pattern is written `(TN)*`, the same alternating branch as `(NT)*`.

| Step | State | Prediction | Actual | Result | Update |
|---|---|---|---|---|---|
| S1 | (0, SN, SN) | N | T | miss | first counter SN to WN, H = 1 |
| S2 | (1, WN, SN) | N | N | hit | second counter stays SN, H = 0 |
| S3 | (0, WN, SN) | N | T | miss | first counter WN to WT, H = 1 |
| S4 | (1, WT, SN) | N | N | hit | H = 0 |
| S5 | (0, WT, SN) | T | T | hit | first counter WT to ST, H = 1 |
| S6 | (1, ST, SN) | N | N | hit | H = 0 |
| S7 | (0, ST, SN) | T | T | hit | H = 1 |

After two mispredictions (S1 and S3) the counter for "last was N" sits at ST and the counter for "last was T" at SN. From S5 on, every prediction is correct. A single 2-bit counter on the same alternating branch never settles, so this is the case the history bit was added for.

### Quiz: `(NNT)*` on a 1-bit history

**Quiz:** A 1-bit history predictor starts with H = 0 and both 2-bit counters at SN. The branch follows `(NNT)*` for 100 repetitions, 300 outcomes in total. How many mispredictions occur?

**Answer:** 100. Every T is mispredicted and every N is predicted correctly, one miss per triplet.

The trace, recomputed:

| Step | State | Prediction | Actual | Result | Update |
|---|---|---|---|---|---|
| S1 | (0, SN, SN) | N | N | hit | first counter stays SN, H = 0 |
| S2 | (0, SN, SN) | N | N | hit | H = 0 |
| S3 | (0, SN, SN) | N | T | miss | first counter SN to WN, H = 1 |
| S4 | (1, WN, SN) | N | N | hit | second counter stays SN, H = 0 |
| S5 | (0, WN, SN) | N | N | hit | first counter WN to SN, H = 0 |
| S6 | (0, SN, SN) | N | T | miss | first counter SN to WN, H = 1 |
| S7 | (1, WN, SN) | N | N | hit | H = 0 |

S7 has the same state as S4, so S4 to S6 is the repeating cycle, with one miss in each. The first triplet S1 to S3 also has exactly one miss. That gives 1 + 99 = 100 mispredictions out of 300, a third.

The reason is structural. With one bit of history, "last was N" covers two situations: the first N of the triplet (followed by N) and the second N (followed by T). The counter for H = 0 sees N and T in alternation, bounces between SN and WN, and always predicts N. The counter for H = 1 only sees the N after T, stays at SN, and is always right. The T is never predicted. Separating NN from TN takes two bits of history, the subject of the next topic.

Note: one set of source notes lists S7 as `(0, SN, SN)`; after the S6 miss on T it is `(1, WN, SN)`, so the cycle is S4 to S6, not S1 to S3. The count of 100 is unaffected.

## 2-bit and N-bit history predictors, cost and sizing quizzes

### The 2-bit history predictor

The 1-bit history predictor gets one in three outcomes of `(NNT)*` wrong. Two bits of history fix that. As before, the PC indexes the BHT. Each entry now holds 2 history bits (the last two outcomes of that branch) and four 2BCs, C0 to C3, one per history value. The history value picks the counter, the counter predicts, the counter is updated with the actual outcome, and the outcome is shifted into the history.

Entry size: 2 + 4 x 2 = 10 bits.

On `(NNT)*` the histories cycle through three values:

| History (last two outcomes) | Next outcome | Counter used | Counter moves |
|---|---|---|---|
| 00 (N N) | T | C0 | up every time, settles at ST |
| 01 (N T) | N | C1 | down every time, settles at SN |
| 10 (T N) | N | C2 | down every time, settles at SN |
| 11 (T T) | never occurs | C3 | never touched |

After a short warmup every prediction is right. The price is one counter, C3, that does nothing.

On `(NT)*` only two histories appear: 01 (after N T, the next outcome is N, so C1 goes down) and 10 (after T N, the next outcome is T, so C2 goes up). This pattern is also predicted perfectly, and two counters, C0 and C3, are wasted. Other short patterns are predicted well too; the next subsection says exactly which.

### The general N-bit history predictor

With n history bits, each entry has n history bits and 2^n 2BCs. Two properties follow:

- It predicts every repeating pattern of length up to n + 1 with 100% accuracy after warmup.
- Cost per BHT entry = n + 2 x 2^n bits.

The cost grows exponentially in n, and most of it is idle: a pattern of length k touches at most k of the 2^n counters. Long patterns do exist in real code (loops are the obvious case), so the open problem is how to predict them without paying for thousands of counters that never get used. The next topic, shared counters, is the answer.

### Quiz: cost and waste for n = 1, 4, 8, 16

**Quiz:** A predictor has n history bits, one 2BC per history value, and 1024 BHT entries (one per branch). For n = 1, 4, 8 and 16: what is the total cost in bits, is `(NNNT)*` predicted well, and how many 2BCs does `(NT)*` need?

**Answer:** Cost is (n + 2 x 2^n) x 1024.

| n | Bits per entry | Total bits | `(NNNT)*` predicted well? | 2BCs used by `(NT)*` | Share of the 2^n counters used |
|---|---|---|---|---|---|
| 1 | 1 + 2 x 2 = 5 | 5 x 1024 = 5,120 | no | 2 | 2/2 = 100% |
| 4 | 4 + 2 x 16 = 36 | 36 x 1024 = 36,864 | yes | 2 | 2/16 = 12.5% |
| 8 | 8 + 2 x 256 = 520 | 520 x 1024 = 532,480 | yes | 2 | 2/256 = 0.0078, about 0.78% |
| 16 | 16 + 2 x 65,536 = 131,088 | 131,088 x 1024 = 134,234,112 | yes | 2 | 2/65,536 = 3.05 x 10^-5, about 0.003% |

Why: `(NNNT)*` has length 4, so it needs n + 1 >= 4, which n = 1 fails and the others pass. `(NT)*` produces only two history values whatever n is. With 1 bit they are 0 and 1; with 4 bits they are 0101 and 1010. Two counters are used in every case, so the 16-bit design spends about 134 million bits to do what 5,120 bits already did for this pattern.

Note: one source writes the n = 16 term as 2 x 16^16; it should be 2 x 2^16, which is what its own result of 131,088 x 1024 uses. The same source says the 4-bit predictor "uses patterns 01 and 10", but the 4-bit histories are 0101 and 1010.

### Quiz: sizing for nested loops

**Quiz:** For this loop nest, how many BHT entries does a history predictor need, how many history bits per entry, and how many 2BCs per entry?

```c
for (int i = 0; i != 8; i++)
  for (int j = 0; j != 8; j++)
    // do something
```

**Answer:** At least 4 entries, two branches per loop. At least 8 history bits per entry. That means 2^8 = 256 2BCs per entry.

Why: each loop's condition branch runs 9 times per pass of that loop, 8 times one way and once the other, giving the pattern `(N N N N N N N N T)*`. The pattern has length 9, so n + 1 >= 9 gives n = 8. An 8-bit window sliding over a length-9 pattern takes only 9 distinct values, so 9 of the 256 counters do any work and the other 247 are waste. This is the cost problem from above in a loop nest of three lines.

Note: one source attributes the 9-outcome pattern to the outer loop while justifying 8 bits by the inner loop. Both loops run 8 iterations, so both condition branches have this pattern; the inner one repeats it on every outer iteration.

## History with shared counters

The n-bit history predictor from the previous topic gives every entry its own array of 2^n 2BCs, and most of them sit unused. A repeating pattern of period p produces at most p distinct n-bit histories, so it touches at most p counters. An n-bit history predicts every repeating pattern of length up to n + 1, and such a pattern touches at most n + 1 counters, not 2^n. (Some longer patterns are predictable too and use more counters: (NNTT)* with n = 2 uses all 4.) The goal here is to keep a long history while paying for roughly n counters per branch instead of 2^n.

Note: the sources count differently. One source says a pattern of n outcomes needs n counters; another says an n-bit history needs n + 1 (it is guaranteed to predict every pattern of up to n + 1 outcomes); a third says "about n". For example, (NNT)* with 2 history bits uses 3 of the 4 counters.

### The idea: one shared pool of counters

Instead of a private counter array per entry, all branches draw from one large table of single 2BCs. Two separate tables do the work:

| Table | Indexed by | Each entry holds |
|---|---|---|
| History table | low bits of the PC | n history bits only, no counters (an 11-bit history is an 11-bit entry) |
| Counter table | history exclusive OR (XOR) PC index bits | one 2BC |

In the lecture figure, the design is a chain: PC, then history table, then an XOR of the history with the PC bits, then the counter table, whose counter gives the taken/not-taken prediction.

Naming varies. All three sources call the history table the pattern history table (PHT) and the counter table the branch history table (BHT). The standard literature (Yeh and Patt) uses the reverse: the BHT holds per-branch histories and the PHT holds the counters. This section says "history table" and "counter table" instead.

### Lookup and update

1. Predict: the low PC bits select a history entry. That history is XORed with the PC index to select one counter. The counter's upper bit is the prediction.
2. Resolve: when the branch outcome is known, the same PC and history combination selects the same counter, which is incremented on taken and decremented on not-taken.
3. Shift the outcome into the branch's history entry, ready for the next prediction.

### Why sharing works

Simple patterns occupy few counters, which leaves the rest of the pool for branches that need more. The cost of each pattern:

| Pattern | Histories seen | Counters used |
|---|---|---|
| T T T T ... | 1111... | 1 |
| N N N N ... | 0000... | 1 |
| N T N T ... | 0101... and 1010... | 2 |
| N N N N T ... | 5 rotations of the pattern | 5 |

For N T N T with a 4-bit PC index of 0110, the two histories give 0101 XOR 0110 = 0011 and 1010 XOR 0110 = 1100: two distinct counters. The always-taken branch costs one history entry (say 11 bits) plus one 2-bit counter, compared with 11 bits plus 2 x 2^11 counter bits in the unshared design. The counter table therefore hands out counters in proportion to what each branch's history needs. The only addition is the history table itself. Some counters still go unused, but far fewer than the 2^n per entry of the unshared design.

The N N N N T pattern needs at least 4 history bits to be predictable. With a longer history, say 16 bits, it still produces only 5 distinct histories and so 5 counters. One source describes this case as using "all n" counters for an n-bit history, which overstates it.

### Worked cost example

The prefixes are binary: Ki = 2^10, Mi = 2^20, against decimal k = 10^3 and M = 10^6, so 1 Kibit = 1,024 bits and 1 KiB = 1,024 bytes.

Take an 11-bit PC index, 11-bit history entries, and a counter table of 2^11 entries (an 11-bit XOR result indexes 2^11 counters).

- History table: 2^11 x 11 = 2048 x 11 = 22,528 bits
- Counter table: 2^11 x 2 = 2048 x 2 = 4,096 bits
- Total: 22,528 + 4,096 = 26,624 bits = 26 Kibit = 3.25 KiB

The unshared version with the same 2^11 entries and 11-bit history costs 11 + 2 x 2^11 = 4,107 bits per entry, and 4,107 x 2,048 = 8,411,136 bits, about 8 Mibit (1 MiB). One source gives the unshared cost only as O(MBi) to O(GBi); the computed figure sits at the low end of that range. Sharing is roughly 300 times cheaper, and the gap widens with longer histories.

Note: the same source writes the total as "26 KBi"; its note defines only the 2^10 prefix, and the "B" reads as bytes. The figure is 26,624 bits, which is 26 Kibit or 3.25 KiB.

The widths do not have to match. With a 10-bit PC index and a 16-bit history, the history table has 2^10 entries of 16 bits and the counter table has 2^16 counters: 2^10 x 16 + 2^16 x 2 = 16,384 + 131,072 = 147,456 bits, about 144 Kibit. The lecture calls this "tens of kilobits", which is loose. It is still far below the unshared design with a 16-bit history, which needs 2^16 counters in every entry.

### Collisions

The PC and history combination is not guaranteed unique, so two different branches (each with its own history) can land on the same counter and disturb each other. A single branch collides with itself only if its history is wider than the counter-table index and has to be truncated. In practice this is rare if the counter table is large relative to the history table. Each counter entry is only 2 bits, so a large counter table is cheap.

The next topic names this arrangement (private history, shared counters) pshare and introduces its global-history sibling, gshare.

## Pshare, gshare and the pshare-vs-gshare quiz

### Pshare

The shared-counter design from the previous topic has a name: **pshare**, for *private* history and *shared* counters.

- Private history: each branch keeps its own history bits in a table indexed by the low bits of the PC.
- Shared counters: the history is combined with PC bits, usually by XOR, to index one table of 2BCs. Different branches, or different histories of one branch, can land on the same counter.

Pshare works whenever a branch's own past predicts its future. Two typical cases are even-odd (flip-flop) behavior and short loops, such as a loop of 8 iterations whose exit pattern fits in the history.

Note: one source's pshare bullet puts the per-branch history in the "branch history table (BHT)", though its previous section calls the history table the pattern history table (PHT) and the counter table the BHT. Only the label moved; this section says "history table" and "counter table".

### Gshare

**Gshare**, for *global* history and *shared* counters, keeps the shared counters but replaces the per-branch histories with one global history register. Every branch outcome, from any branch, is shifted into it. To predict, the PC is XORed with the global history and the result indexes the counter table.

Gshare suits **correlated branches**: branches whose outcome depends on what other branches did recently. These are common, since code after one test often depends on that same test. The standard example:

```c
if (shape == "square") { // branch 1
  // ...
}
// ...
if (shape != "square") { // branch 2
  // ...
}
```

Exactly one of the two conditions holds, so once branch 1's outcome is in the global history, branch 2 is predicted perfectly. The first branch of the pair still has no such hint and can mispredict.

In the lecture figure, the two designs sit side by side:

| | Pshare | Gshare |
|---|---|---|
| History | one entry per branch, PC-indexed | one global register |
| Counter index | PC XOR that branch's history | PC XOR global history |
| Counters | shared 2BCs | shared 2BCs |
| Good for | self-similar branches, even-odd, short loops | correlated branches |

### Quiz: history bits for pshare and gshare

The code:

```c
for (int i = 1000; i != 0; i--)
  if (i % 2)
    n += i;
```

and its assembly:

```mips
LOOP:
  BEQ R1, zero, EXIT   # exit when i == 0
  AND R2, R1, 1        # low bit of i
  BEQ R2, zero, EVEN   # skip the add if i is even
  ADD R3, R3, R1       # n += i
EVEN:
  ADD R1, R1, -1       # i--
  B   LOOP
EXIT:
```

**Quiz:** How many history bits do pshare and gshare need for good accuracy on all three branches?

**Answer:** Pshare needs 1 bit, gshare needs 3 bits.

Why, branch by branch:

- `B LOOP` is always taken. Any history, or none, predicts it.
- `BEQ R1, zero, EXIT` is not taken for 1000 iterations and taken once at the end. A plain 2BC gets it right 1000 times and misses once.
- `BEQ R2, zero, EVEN` alternates: taken when i is even, not taken when odd. It needs to know the previous iteration's parity.

For pshare, the even branch's own last outcome is that parity, so 1 history bit predicts it perfectly. The same bit does no harm to the other two branches.

For gshare, write taken as 1 and list each iteration's outcomes in order (EXIT, EVEN, B):

| i | EXIT | EVEN | B | bits |
|---|---|---|---|---|
| 1000 (even) | 0 | 1 | 1 | 011 |
| 999 (odd) | 0 | 0 | 1 | 001 |
| 998 (even) | 0 | 1 | 1 | 011 |

The global stream is `011 001 011 001 ...`. When the EVEN branch is about to be predicted, the two most recent outcomes are always B = 1 and EXIT = 0, which carry no information. The useful bit, the previous EVEN outcome, sits three positions back. Reading the last 3 outcomes oldest first gives two patterns, `110` (previous iteration even, so this one is odd: predict not taken) and `010` (previous odd, now even: predict taken). Only the oldest position, the previous EVEN outcome, varies; the trailing `10` from B and EXIT is fixed. Three history bits are therefore needed.

Gshare can match pshare on a self-similar branch, but pays in history length, because other branches' outcomes are interleaved in the register. In exchange, it captures correlations pshare cannot see.

Note: one source says `BEQ R1, zero, EXIT` "is taken all 1000 times, except for the last iteration". It is the reverse: not taken 1000 times, taken once, which matches the 0 that source itself puts in that branch's slot of the global pattern. The same source also frames the two patterns as a varying middle bit inside `1_0` or `0_0`; read oldest first, the varying bit is the first one and the fixed part is `10`. Another source describes the test only as an "even/odd test" over 1000 values; the code above (i from 1000 down to 1, `if (i % 2)`) is the precise version, and both sources reach the same answer.

### Gshare or pshare?

Early processors picked one of the two. Designers soon found it better to have both: gshare for correlated branches and pshare for self-similar branches, which pshare handles with a short history. Choosing between them per branch is the job of the tournament predictor in the next topic.

## Tournament and hierarchical predictors

Gshare (global history, shared counters) handles correlated branches, pshare (private per-branch history, shared counters) handles branches that repeat their own short patterns, and a processor should have both. That leaves the matter of which one to believe for a given branch. The two schemes below settle it differently.

### Tournament predictor

A tournament predictor runs two component predictors side by side. One is better for some branches, the other for others, and nobody knows in advance which branch belongs to which. The usual pair is gshare and pshare.

In the lecture figure, the PC indexes three structures at once: gshare, pshare, and a meta-predictor. The meta-predictor is an array of 2BCs, also indexed by the PC, whose output drives a selector between the two component predictions. Its output is not a taken/not-taken guess. It is a guess about which component to trust for this branch.

The component predictors train as usual on each outcome. The meta-predictor trains on how the components did, not on the branch direction:

| gshare | pshare | meta-predictor counter |
|---|---|---|
| correct | correct | no change |
| correct | wrong | decrement (toward gshare) |
| wrong | correct | increment (toward pshare) |
| wrong | wrong | no change |

The counter's prediction bit picks the component. The hysteresis bit means that if gshare is usually better for a branch, an occasional pshare win does not flip the choice. Because the meta-predictor is PC-indexed, each branch has its own entry, so the choice follows each branch's behavior in the running program.

### Hierarchical predictor

A hierarchical predictor also combines predictors, but of unequal quality: one good (expensive) predictor and one OK (cheap) predictor. In the lecture figure, the cheap predictor sits in front, backed by the expensive one. The OK predictor takes the easy branches; the good one is kept for the hard ones.

| | Tournament | Hierarchical |
|---|---|---|
| Predictors | 2 good ones, each tuned for different branches | 1 good, 1 OK |
| Per branch | pays for two good predictions, uses one | good predictor used only where needed |
| Updates | both components on every outcome | OK predictor on every outcome; good predictor updated, and an entry allocated, only when the OK predictor does poorly on that branch |
| Result | balanced cost and performance per component | few expensive entries, many cheap ones |

The hierarchical design usually wins. Many branches are predicted well by a plain 2BC, so there is little point paying for gshare-quality prediction on them. Both schemes generalize to more than two predictors.

### A real example: Pentium M

The Pentium M uses a three-level hierarchy:

1. A large, cheap array of 2BCs.
2. A local-history predictor: a history per branch plus 2BCs selected by that history.
3. A global-history predictor: a global history, longer than the local one, plus 2BCs.

Prediction looks up the PC in all three at once, then picks in priority order:

- If the global predictor's tag matches, use the global prediction.
- Otherwise, if the local predictor's tag matches, use the local prediction.
- Otherwise, use the 2BC.

Update always trains the 2BC. It also trains the local entry if the branch is present there, and the global entry if the branch is present there, whether or not the prediction was right. Separately, if the branch is not in the local predictor and the 2BC mispredicts it, the branch is inserted into the local predictor. If the local predictor also does not predict it well, the branch is inserted into the global predictor.

The presence check uses tags. In the local predictor, some PC bits index the history table, and the matching entry of a tag array beside it stores upper PC bits of the branch that owns the entry. Several branches can map to the same entry, but only the one whose tag matches is predicted there; for the rest, the local predictor reports a miss.

This is where the savings come from. Always-taken or mostly-taken branches are predicted by the 2BC array and rarely reach the local or global predictors, so those two need fewer entries than they would if they had to predict every branch.

Note: one source writes "neither the global predictor nor the global predictor" for the fall-through case; the second should be the local predictor. Another source says a poorly predicted branch goes to the local "or" the global predictor; the order is local first, then global only if local also mispredicts.

### Multi-predictor quiz

**Quiz:** A program's branches behave as follows. A 2-bit predictor predicts 95% of them well. Pshare predicts the same 95% plus another 2% (97% total). Gshare predicts the same 95% plus a different 3% (98% total). Together they cover about 100%. How should these be combined? Options: 2-bit predictor, pshare, gshare, tournament, hierarchical, return address stack (RAS, a return-target predictor covered in the next section).

**Answer:** A hierarchical predictor that chooses between a 2-bit counter and a tournament predictor, where the tournament chooses between pshare and gshare. The 2BC is the cheapest and covers the most branches, so it sits at the front and handles 95%. The expensive tournament is reserved for the remaining 5% that the 2BC mispredicts. Inside it, pshare and gshare cover complementary 2% and 3% slices of those branches and neither is better than the other in general, which is the case a tournament is for.

## Return address stack, predecoding, outro and glossary

### What each branch type needs

Every branch prediction has a direction (taken or not taken) and, if taken, a target. A direction predictor such as the BHT handles direction; the BTB handles the target.

| Branch type | Direction | Target |
|---|---|---|
| Conditional branch, e.g. `BNE R0, R1, Label` | Needs a direction predictor | BTB works, since `Label` never changes |
| Unconditional jump or function call | Always taken, so trivial | BTB works, since it recalls the previous target |
| Function return (`RET`) | Always taken, so trivial | Hard: the target depends on the call site |

Note: one source calls `BEQ`/`BNE` "complex" and `JUMP`/`CALL` "simple" branches; the real distinction is conditional versus unconditional.

A return is easy only if its function is called from one place. In the lecture figure, `CALL FUN` at `0x1230` and at `0x1250` both call the same function, `FUN`. The BTB remembers the last target of the `RET`: after the call from `0x1230` it holds `0x1234`, so the return from the `0x1250` call is predicted to `0x1234`, which is wrong. Every switch between call sites mispredicts.

### The return address stack

The RAS is a separate predictor used only for function returns. It is a small hardware stack with a pointer.

- On a call, push the return address (the call's PC + 4) and move the pointer up.
- On a return, pop the top entry and use it as the predicted target.

In the example, `CALL FUN` at `0x1230` pushes `0x1234` and the `RET` pops it, a correct prediction. `CALL FUN` at `0x1250` then pushes `0x1254` and the `RET` pops that, also correct.

The program's call stack in memory cannot do this job. It grows until memory runs out and sits far from fetch. The RAS must sit next to the other predictors and answer in one cycle, so it is small, with few entries.

### When the RAS is full

A small stack fills up in deeply nested code. There are two policies:

1. Do not push: keep the existing entries and drop new return addresses.
2. Wrap around: overwrite the oldest entries with new ones.

**Quiz:** When the RAS is full, which policy is better: do not push, or wrap around?

**Answer:** Wrap around. Take `main()` calling `doit()`, which calls `func()`, then `doless()`, then `add()` many times; deeper functions are smaller and called more often. With one entry and do not push, `doit()`'s return address holds the entry, every inner return mispredicts, and only the final return from `doit()` is right. With two entries, do not push saves one misprediction at `doit()`'s return and one at `func()`'s; the many inner returns still miss. Wrap around keeps the most recent return addresses, so the frequent inner returns hit and only the rare outer returns miss.

Either policy mispredicts sometimes. The real stack still holds the correct address, so the pipeline recovers at the usual misprediction cost. Wrap around simply mispredicts less.

The rule is to count mispredictions saved per entry. Under do not push, an entry stays occupied by a large function's return address for the whole function and saves one misprediction. Under wrap around, an entry is freed within a few instructions, so it is reused for many small calls.

### Knowing that an instruction is a `RET`

The RAS is read during fetch, before the instruction is decoded. The processor cannot pop on every instruction: popping on an `ADD` corrupts the stack and yields a wrong target. It must know, or accurately predict, that the fetched instruction is a `RET`. There are two ways.

**Predict it.** Train a predictor, indexed by PC, on whether the instruction at that PC is a `RET`. One bit per PC is enough. If the PC `0xABC` held a `RET` last time, it almost certainly holds one now, so this predictor is accurate.

**Predecode it.** Instructions are fetched from the cache and come from memory only on a miss. Predecoding decodes part of each instruction as it moves into the cache and stores the result beside it. For 32-bit instructions the cache might store 33 bits: 32 instruction bits plus 1 bit marking a `RET`. Decoding once per cache fill costs less power than decoding on every fetch, so predecoding is the more popular choice.

Predecode bits can carry more than the `RET` flag:

- Whether the instruction is a branch at all. Non-branches can skip the branch predictors entirely, which saves power.
- For variable-length instruction sets, the instruction's length, so the next fetch does not wait for decode.

Modern processors do a lot of work at predecode so that it is off the critical path at fetch time.

### Lesson outro

The processor can now predict which instruction to fetch next; a course project builds on this. Some branches remain hard to predict regardless. The next lesson covers compiler techniques that remove such branches from the program, so there is nothing to predict.

### Abbreviations used in this lesson

| Abbreviation | Meaning |
|---|---|
| 2BC, 2BCs | 2-bit counter, 2-bit counters |
| ALU | Arithmetic logic unit |
| BHT | Branch history table |
| BTB | Branch target buffer |
| CPI | Cycles per instruction |
| F, D, A, M, W | Fetch, decode, ALU, memory, write-back stages |
| Kibit, KiB, Mibit, MiB | 2^10 bits, 2^10 bytes, 2^20 bits, 2^20 bytes |
| LSB, MSB | Least-significant bit, most-significant bit |
| PC | Program counter |
| PHT | Pattern history table (the sources and the literature disagree on which table this names; see "History with shared counters") |
| RAS | Return address stack |
| SN, WN, WT, ST | Strong not-taken, weak not-taken, weak taken, strong taken |
| T, N | Taken, not taken |
| XOR | Exclusive OR |
