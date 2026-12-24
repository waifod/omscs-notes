# Lesson 03 - Pipelining

## Pipelining: latency versus throughput

This lesson is a review. Pipelining is a prerequisite for the course, so the lecture goes over it quickly to set up the advanced topics that come later. The pipeline used as the example is simpler than what real processors do; it is meant to be illustrative, not realistic.

### The oil analogy

Oil has been found far from a gas station, and the question is how to move it.

| Approach | Time to first oil | What happens after that |
|---|---|---|
| Carry it in a bucket | 3 days per transfer | Each further bucket costs another full trip; the station needs 4 round trips to fill |
| Build a pipe | 3 days for oil to travel the length of the pipe and fill it | Oil keeps arriving at the station without a further wait |

Three figures accompany the analogy: one with the bucket trip, and two with the pipe, placed beside the text on filling the pipe and on oil arriving once it is full.

The lecture gives two numbers for the bucket: a transfer takes 3 days, and the station needs 4 round trips to fill. Each bucket fills a quarter of the tank, so four trips are needed, and the lecture puts the total at about ten days. The point is that every load repeats the whole trip. With the pipe, the first oil still arrives after 3 days, which is no faster. The gain comes afterwards: once the pipe is full, every additional unit arrives in quick succession because the oil behind it is already on its way.

### Latency and throughput

Two measures need to be kept apart:

- **Latency**: the time for one unit of work to get from start to finish.
- **Throughput**: the number of units completed per unit of time.

Pipelining leaves latency where it was. The first result takes as long as it always did. What it raises is throughput: after the initial fill, a new result comes out of the pipe at short intervals, so total work finishes much sooner than doing one unit at a time from start to end.

A processor applies the same idea to instructions. Execution is split into stages, and the next instruction enters a stage as soon as the current one leaves it, instead of waiting for the current instruction to finish completely. Each instruction still takes the full pipeline latency; instructions simply complete one after another at a much higher rate. The stages themselves and the cycle-by-cycle overlap are covered in the next topic.

## The five-stage processor pipeline

The lesson uses a deliberately simple processor to show pipelining. Real processors are more complicated, but the simple one is enough to see where the overlap comes from.

### Datapath components

The datapath runs left to right through five components:

| Component | Role |
|---|---|
| program counter (PC) | holds the address of the next instruction |
| instruction memory (IMEM) | supplies the instruction at that address |
| registers (REGS) | hold the operands and receive results |
| arithmetic logic unit (ALU) | does the operation (`ADD`, `SUB`, `XOR`, and so on) |
| data memory (DMEM) | read by loads, written by stores |

The figure draws this as PC feeding IMEM, IMEM feeding REGS, REGS feeding the ALU, the ALU feeding DMEM, and a path from DMEM back into REGS. The process flow adds that an ALU result can also go straight back into REGS.

Note: one source expands DMEM as "dynamic memory" in its component list, then describes it as data memory in the process flow. Data memory is the intended meaning; "dynamic" describes a memory technology, not a role in the datapath.

### Process flow

One instruction goes through these steps:

1. The PC is used to fetch the next instruction from IMEM.
2. The instruction is decoded to find its type, and its source registers are read, possibly at the same time.
3. The register values go to the ALU, which performs the operation the decoder selected.
4. For most instructions the ALU result is written back to a register. A `LOAD` or `STORE` first uses the ALU result as an address into data memory; a load then writes the value it read back into a register.

Branches and other control transfers also happen in this flow. Later topics deal with what they do to the pipeline.

### The five stages

The flow maps onto five pipeline stages, one cycle each; step 4 splits into a memory stage and a write stage:

| Stage | Short name | Work done |
|---|---|---|
| FETCH | F | read the instruction from IMEM at the PC |
| READ/DECODE | D | decode the instruction and read its registers |
| ALU | A | compute the result or the memory address |
| MEM | M | access DMEM (loads and stores only) |
| WRITE | W | write the result into a register |

Note: one source lists the stages as fetch, read, decode, execute, memory access and write, which is six names for a pipeline the rest of the lesson calls five-stage. Register read and decode share one stage (D); the usual names are fetch, decode/register read, execute, memory, write-back. That source also says its list is not exhaustive.

### Overlapping instructions

Without pipelining, the next instruction waits until the current one has finished all five stages. With pipelining, it enters each stage right behind the current one. Writing I1, I2, ... for successive instructions and C1, C2, ... for cycles: while I1 is decoded, I2 is fetched; while I1 is in the ALU, I2 is decoded and I3 is fetched. The overlap diagram shows each instruction shifted one stage to the right per cycle:

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | I1 | | | | |
| C2 | I2 | I1 | | | |
| C3 | I3 | I2 | I1 | | |
| C4 | I4 | I3 | I2 | I1 | |
| C5 | I5 | I4 | I3 | I2 | I1 |

I1 finishes at the end of C5. From then on, one instruction finishes every cycle: I2 at the end of C6, I3 at the end of C7, and so on. Each instruction still spends five cycles in the pipeline. What changes is how often one comes out.

### Latency and throughput in numbers

Suppose one instruction takes 20 nanoseconds (ns) to go through all five stages, and the five stages are equal in length.

1. Time per stage: 20 ns / 5 stages = 4 ns per stage, which is the cycle time.
2. Latency: an instruction still passes through all five stages, so it takes 5 x 4 ns = 20 ns. The first result appears after 20 ns, the same as without pipelining.
3. Throughput: once the pipeline is full, one instruction completes every 4 ns, so throughput is 1 instruction / 4 ns = 0.25 instructions per ns.

Without pipelining the throughput would be 1 instruction / 20 ns = 0.05 instructions per ns. Pipelining keeps the latency and multiplies the throughput by the number of stages, in the ideal case where stages are balanced and nothing stalls.

## Laundry and instruction pipelining quizzes

The lecture runs two short quizzes on the same arithmetic. A pipeline does not make any single job faster; it lets later jobs start before earlier ones finish. The total time for a batch therefore splits into two parts: the time for the first job to pass through every stage, and one stage time for each job after it.

For `n` jobs, `k` stages, and `t` time per stage (all stages equal):

```
unpipelined time = n * k * t
pipelined time   = k * t + (n - 1) * t
```

The first term of the pipelined formula is the fill latency. Only the first job pays it in full; each later job adds just one stage time, because it finishes one stage behind its predecessor.

### Laundry

The setup has three devices, used in order, each taking 1 hour per load:

| Device | Time per load |
|---|---|
| Washer | 1 hr |
| Dryer | 1 hr |
| Folder | 1 hr |

**Quiz:** For 10 loads of laundry, what is the total completion time without pipelining and with pipelining?

**Answer:** 30 hours without pipelining, 12 hours with it.

- Without pipelining, each load goes through all three devices before the next load starts. Washing takes 1 x 10 = 10 hr, drying 1 x 10 = 10 hr, folding 1 x 10 = 10 hr, for 10 + 10 + 10 = 30 hr.
- With pipelining, the first load takes 3 x 1 = 3 hr to get through washer, dryer and folder. While it dries, load 2 washes, and so on, so each of the remaining 10 - 1 = 9 loads finishes 1 hour after the one before. Total: 3 + 9 = 12 hr.

The first few hours of the pipelined schedule look like this:

| Hour | Washer | Dryer | Folder |
|---|---|---|---|
| 1 | load 1 | | |
| 2 | load 2 | load 1 | |
| 3 | load 3 | load 2 | load 1 |
| 4 | load 4 | load 3 | load 2 |

Load 1 is done at the end of hour 3, and one more load is done every hour after that. Load 10 is done at the end of hour 12. The saving comes from keeping all three devices busy once the pipeline is full, instead of letting two of the three sit idle at any moment.

### Instructions

The same calculation carries over to a processor, with stages instead of devices and clock cycles instead of hours.

**Quiz:** A 5-stage processor pipeline takes 1 clock cycle per stage and runs a program of 10 instructions. What is the total execution time in cycles without pipelining and with pipelining?

**Answer:** 50 cycles without pipelining, 14 cycles with it.

- Without pipelining: 5 stages per instruction x 1 cycle per stage x 10 instructions = 50 cycles.
- With pipelining: the first instruction needs 5 x 1 = 5 cycles to fill the pipeline. Each of the remaining 10 - 1 = 9 instructions then completes one cycle later, adding 9 x 1 = 9 cycles. Total: 5 + 9 = 14 cycles.

The source writes the pipelined case as 5 x 1 x 1 + 1 x 1 x (10 - 1): 5 stages x 1 cycle per stage x 1 instruction for the fill, plus 1 stage x 1 cycle per stage x (10 - 1) = 9 later instructions, since each later instruction adds one stage time.

### Caveat on fill latency

The first instruction (or load) always pays the full pipeline latency. With 10 jobs the fill is a visible share of the total: 5 of the 14 cycles. Over a program of billions of instructions it becomes negligible, which is why the average cycles per instruction approaches 1, as the next section explains.

## Pipeline CPI and stalls in general

Cycles per instruction (CPI) is the average number of clock cycles the processor spends per completed instruction. For a pipeline with one cycle per stage, the ideal is a CPI of 1: once the pipeline is full, one instruction leaves the last stage every cycle. Real pipelines miss this ideal for several reasons; this topic covers two of them, the initial fill and stalls. Both push CPI above 1; in a pipeline that issues one instruction per cycle, nothing pushes it below 1.

### Initial fill

The first instruction needs one cycle per stage before it completes, and no instruction completes during that time, although later instructions are already entering behind it. In a 5-stage pipeline, N instructions take 5 + (N - 1) = N + 4 cycles (the same count as the 14-cycle answer in the instruction pipelining quiz). The CPI is therefore (N + 4) / N:

| N instructions | Cycles | CPI |
|---|---|---|
| 10 | 14 | 1.4 |
| 1,000 | 1,004 | 1.004 |
| 1,000,000,000 | 1,000,000,004 | 1.000000004 |

A real program runs billions of instructions, so the fill cost is negligible and CPI approaches 1 as the instruction count grows toward infinity. In steady state, the fill does not matter.

### Stalls

A stall happens when an instruction cannot move to its next stage and stays where it is for one or more cycles. The stage behind it cannot advance either, and the stage ahead of it receives nothing, so it does no work on the next cycle. That empty slot, called a bubble, then travels down the pipeline one stage per cycle. Each bubble is a cycle in which nothing completes at the end of the line.

The lecture illustrates this with a car assembly line. The stages are install doors, install front wheels, install rear wheels, and so on, and four cars enter in order: black, purple, green, blue. While the purple car is getting its front wheels, the machine damages them, and the purple car must stay in the front-wheel stage for another cycle while new wheels go on. Meanwhile:

- the black car, already ahead, continues normally;
- the rear-wheel worker has no car for one cycle and sits idle;
- the green car cannot move into the front-wheel stage, because the purple car is still there.

Once the purple car is fixed, the line resumes and the blue car starts, but the idle slot keeps moving through every later stage. One plausible timeline for the first three stages:

| Cycle | Doors | Front wheels | Rear wheels |
|---|---|---|---|
| 1 | black | | |
| 2 | purple | black | |
| 3 | green | purple | black |
| 4 | green (waits) | purple (repair) | (idle) |
| 5 | blue | green | purple |
| 6 | | blue | green |

The table is a reconstruction for illustration; the lecture figure shows the line as a picture, not a grid.

A single isolated stall fades like the fill cost. A real program can stall again at any point, so CPI stays above 1 whenever stalls are possible; if stalls recur regularly, they set a steady-state CPI above 1. With one stall cycle for every 5 instructions, 5 instructions need 6 cycles:

CPI = 6 cycles / 5 instructions = 1.2

That is a 20% slowdown relative to the ideal pipeline, from a single lost cycle in every five. The processor-specific causes of stalls, such as an instruction waiting on a load, are covered in the next topic.

## Processor pipeline stalls

In a processor pipeline, a stall usually happens because an instruction needs a result that an earlier instruction has not produced yet. The classic case is an instruction that uses a value just loaded from memory. The dependent instruction cannot move on, so it is held in its stage and a bubble enters the next stage, the one it would have moved into. That bubble flows down the pipeline like the idle slot in the car assembly line, and every bubble is a cycle in which no instruction completes. CPI therefore rises above 1.

### The example program

The lecture runs the program below on the five-stage pipeline (F, D, A, M, W). The lecture figure draws this sequence in the pipeline with the dependent ADD held behind the load word (LW) and the resulting bubbles. The table below follows the figure.

```
LW  R1, ...       ; load word from memory into R1
ADD R2, R1, 1     ; needs the loaded R1
ADD R3, R2, 1     ; needs R2 from the first ADD
```

At the start of the example, the LW is in A, the first ADD is in D and the second ADD is in F. The first ADD reads R1 during D, but LW will not write R1 until it reaches W, two cycles later. Reading now would give a stale value, so the ADD stays in D and re-reads R1 each cycle until the value is there. The hardware detects this condition itself; the program does not ask for the stall.

### Cycle by cycle

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ADD R3, R2, 1 | ADD R2, R1, 1 | LW R1 | | |
| C2 | ADD R3, R2, 1 | ADD R2, R1, 1 | -- | LW R1 | |
| C3 | ADD R3, R2, 1 | ADD R2, R1, 1 | -- | -- | LW R1 |
| C4 | MUL ... | ADD R3, R2, 1 | ADD R2, R1, 1 | -- | -- |

- C1: LW computes its address in A. The first ADD reads R1 in D and finds it not yet written.
- C2: LW moves to M. The first ADD stays in D, so nothing enters A: the first bubble. The second ADD also stays in F, since D is occupied.
- C3: LW moves to W and writes R1. The first ADD is still in D, and a second bubble enters A. The table assumes a register can be written in W and read in D in the same cycle, so the ADD gets the correct R1 during C3.
- C4: the first ADD finally moves to A, the second ADD to D, and the next instruction (a multiply, MUL; the next topic replaces it with a jump) is fetched. The two bubbles are now in M and W.

If the register write took the whole of C3, the ADD could not read the new R1 until C4, giving a third bubble. The lecture assumes the write and the read fit in one cycle, for example the write in the first half and the read in the second, which is why the stall is two cycles.

The single dependency on R1 cost two bubbles. The dependent instruction waits two cycles, until the load has passed through the ALU and memory stages and written its register.

### The CPI of 5/3

The lecture counts the three instructions (LW and the two ADDs) over 5 cycles: 3 cycles for the instructions and 2 for the bubbles, so CPI = 5 cycles / 3 instructions = 1.67. Following the W column forward gives the same count. LW completes in C3. The two bubbles reach W in C4 and C5. The first ADD, in A at C4, reaches W in C6, and the second ADD, in D at C4, reaches W in C7. The three instructions complete across C3 to C7, which is 5 cycles for 3 instructions: 3 useful cycles plus 2 bubbles. 5 / 3 = 1.666..., which rounds to 1.67. Without the stall the same three would complete in 3 consecutive cycles, CPI 1.

The 1.67 describes this short window only. Over a whole program the CPI depends on how often such load-use pairs occur, the same way one stall per 5 instructions gave 6 cycles / 5 instructions = 1.2 in the general case.

Note: one set of notes describes the example as a load, an increment, and a store "into a different register", and says the load must precede "the increment and load instruction". The program is LW followed by two ADDs; there is no store, and a store would write memory, not a register. Read "store into a different register" as the second ADD writing R3, and "the increment and load instruction" as a slip for the increment and the store, which in the lecture's program are the two ADDs.

## Pipeline flushes after a jump

A stall holds an instruction in place until it can proceed correctly. A flush is the other way a processor pipeline loses cycles, and it has no counterpart in the car assembly line: the pipeline throws away instructions it has already fetched or decoded because they should never have entered it. Each discarded instruction leaves a bubble that travels down the pipeline like a stall bubble. Flushes therefore also push CPI above 1.

### The jump example

The example continues the stall program from the previous topic, with `JUMP` in place of the `MUL` that followed the two `ADD` instructions:

```
LW    R1, ...
ADD   R2, R1, 1
ADD   R3, R2, 1
JUMP  ...
SUB   ...
ADD   ...
SHIFT ...      ; the jump target
```

The pipeline is the same five-stage pipeline (F, D, A, M, W). The jump target is not known when the `JUMP` is fetched; it may even depend on values computed by earlier instructions. The fetch stage cannot wait for it, so it keeps fetching the next sequential instructions, `SUB` and `ADD`. The target is known only when `JUMP` reaches the ALU stage.

Cycles C1 to C3 repeat the load stall from the previous topic:

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ADD R3 | ADD R2 | LW R1 | | |
| C2 | ADD R3 | ADD R2 | -- | LW R1 | |
| C3 | ADD R3 | ADD R2 | -- | -- | LW R1 |
| C4 | JUMP | ADD R3 | ADD R2 | -- | -- |
| C5 | SUB | JUMP | ADD R3 | ADD R2 | -- |
| C6 | ADD, then flushed | SUB, then flushed | JUMP | ADD R3 | ADD R2 |
| C7 | SHIFT | -- | -- | JUMP | ADD R3 |

Step by step:

1. C4: `JUMP` is fetched behind the two dependent `ADD` instructions.
2. C5: `JUMP` is in decode; its target is still unknown, so the next sequential instruction, `SUB`, is fetched.
3. C6: `JUMP` reaches the ALU, which resolves the target. `SUB` (in D) and `ADD` (in F) are the wrong path, so both are flushed and become bubbles.
4. C7: the correct target, `SHIFT`, is fetched. The two bubbles have moved to D and A.

The figure in the lecture shows this as a pipeline diagram in which `JUMP` follows the stalled instructions, the two wrong-path instructions behind it are flushed, and `SHIFT` is fetched once the jump resolves.

### CPI

The lecture gives the result as CPI = 4 cycles / 2 instructions = 2.

The lecture counts the `JUMP`, the two bubbles that follow it, and the next correct instruction (`SHIFT`): 4 cycles for 2 instructions, so CPI = 4 / 2 = 2. The jump costs 2 extra cycles, one per flushed instruction, because it resolves in the third stage.

### Takeaways

- A flush happens after a control transfer (jump or branch) whose target is learned late. Instructions fetched in the meantime come from the wrong address.
- The number of flushed instructions equals the number of stages from fetch up to, but not including, the stage that resolves the target. Here the jump resolves in A, the third stage, so the instructions in F and D, two of them, are flushed.
- Apart from the initial fill, which fades as instruction count grows, stalls and flushes are the two mechanisms in this lesson that keep a real pipeline's CPI above the ideal of 1.

## Control dependencies and their CPI cost

The jump and flush problems from the previous topics have a name. An instruction is **control dependent** on a branch when whether it executes depends on the branch outcome. Once a branch appears in the program, every instruction that follows it in execution is control dependent on it: both the fall-through path and the path at the branch target.

The lecture example, in MIPS (Microprocessor without Interlocked Pipelined Stages) assembly:

```mips
  ADD R1, R1, R2     # L1
  BEQ R1, R3, Label  # L2
  ADD R2, R3, R4     # L3
  SUB R5, R6, R8     # L4
  # ...
Label:
  MUL R5, R6, R8     # L5
  # ...
```

`BEQ` (branch if equal) jumps to `Label` when R1 equals R3. L3 and L4 run only if the branch is not taken; L5 runs if it is. Both groups are control dependent on L2. The fetch stage has to pick the next instruction address every cycle, but it does not know which group to fetch from until the branch is resolved further down the pipeline. Whatever it fetches in the meantime is a guess.

The lecture figure shows this situation: a branch pointing at a label, the two candidate code blocks, and the CPI calculation described next.

### What it costs

In the five-stage pipeline the branch outcome is known in stage 3, the ALU stage. By then the pipeline has fetched two instructions behind the branch, in stages 1 and 2. If the branch is taken, those two are on the wrong path and get flushed, which leaves two bubbles. If it is not taken, the fall-through guess was right and nothing is lost.

The general form:

```
CPI = 1 + (fraction of instructions that are branches/jumps)
        x (fraction of those that are taken)
        x (bubbles per taken branch)
```

where bubbles per taken branch = (stage that resolves the branch) - 1.

The lecture's statistics: about 20% of instructions are branches or jumps, and slightly more than 50% of those are taken. Step by step:

1. Fraction of all instructions that are taken branches: 0.20 x 0.50 = 0.10.
2. Extra cycles each: 3 - 1 = 2.
3. Extra cycles per instruction: 0.10 x 2 = 0.2.
4. CPI = 1 + 0.2 = 1.2.

One instruction in ten pays two extra cycles. The calculation rounds "slightly more than 50%" down to 50%, so 1.2 is a small underestimate; at 55% taken it would be 1 + 0.20 x 0.55 x 2 = 1.22.

Note: one source says a taken branch causes "at least two" bubbles in this pipeline. For the five-stage pipeline with resolution in stage 3 it is exactly two; more than two only happens when the branch resolves later, as in a deeper pipeline.

### Deeper pipelines and branch prediction

In a pipeline with more than five stages the branch is usually resolved later, so more wrong-path instructions are in flight when the mistake is found and more get flushed. The penalty per taken branch grows with depth, and deep pipelines are the norm in modern processors. The remedy is to guess better. **Branch prediction**, covered later in the course, predicts the branch outcome and target so the fetch stage usually fetches the right instructions, which cuts the penalty or nearly removes it.

Two other factors also raise the CPI penalty: the fraction of instructions that are branches, and the fraction of those that are taken. Branch prediction attacks the fraction of branches that cost the full penalty.

### Quiz

**Quiz:** A pipeline has 10 stages. 25% of all instructions are branches or jumps that are taken. The correct target is known in stage 6. Nothing else stalls. What is the CPI?

**Answer:** 2.25. When the target is known in stage 6, stages 1 to 5 hold five wrong-path instructions, so each taken branch costs 5 bubbles. The 25% is already the taken fraction, so there is no separate taken probability to multiply in: CPI = 1 + 0.25 x 5 = 1 + 1.25 = 2.25. The total of 10 stages does not matter. Only the stage that resolves the branch (6) sets the penalty.

A CPI of 2.25 means the pipeline finishes 1 / 2.25, about 0.44 instructions per cycle, against 1 for the ideal case. Branches alone cut throughput by more than half. This is the argument for branch prediction in one number.

## Data dependencies: RAW, WAW, WAR

Control dependencies are about which instructions to fetch. Data dependencies are about values: one instruction depends on a value that another instruction produces or uses. They are the reason a dependent instruction cannot simply be fed into the pipeline right behind its producer as if the two were independent, and they are a source of stalls. The lecture figure shows exactly that: a pipeline in which a later instruction waits because it needs a register that an earlier instruction has not yet written. The companion diagram lays out one small register example for each of the three kinds below.

### The three kinds

All three examples use the same short program:

```mips
ADD R1, R2, R3   # line 1
SUB R7, R1, R8   # line 2
MUL R1, R5, R6   # line 3
```

| Kind | Other names | Pair in the program | What must be preserved |
|---|---|---|---|
| Read after write (RAW) | flow dependency, true dependency | line 1 writes R1, line 2 reads it | the read must see the value the earlier write produced |
| Write after write (WAW) | output dependency | lines 1 and 3 both write R1 | the writes must happen in program order, so later readers see line 3's value |
| Write after read (WAR) | anti dependency | line 2 reads R1, line 3 overwrites it | the read must happen before the later write |

Each name says what happens second, then what happens first. RAW is a read that comes after a write.

**RAW.** SUB needs the R1 that ADD computes. "Flow" describes the data moving from producer to consumer. "True" reflects that the value SUB needs does not exist until ADD writes it; no amount of rearranging makes this dependency go away.

**WAW.** ADD and MUL both write R1. Instructions after MUL expect R1 to hold MUL's result. If the two writes were swapped, R1 would end up holding ADD's value, which is wrong for everyone downstream of MUL.

**WAR.** SUB reads R1, then MUL overwrites it. SUB expects the old value, the one ADD produced. If MUL's write slipped ahead of SUB's read, SUB would get MUL's value instead. This is called an anti dependency because it is RAW with the order reversed: the read comes first and the write second.

### False dependencies, and why there is no RAR

WAW and WAR are grouped together as false dependencies, also called name dependencies. In both cases the instructions do not pass any value to each other; they conflict only because they happen to use the same register name. The course explains later why this matters.

There is no read after read (RAR) dependency. Two instructions that only read the same register cannot affect each other, because the register's value does not change between the reads:

```mips
ADD R1, R3, R4
ADD R2, R3, R7
```

Both read R3. In either order, both get the same correct value of R3, so the pair can be reordered freely.

### Quiz

**Quiz:** For this program, mark which of RAW, WAR and WAW apply to each pair: I1 to I2, I1 to I3, I1 to I4, I2 to I3. (The lecture figure shows this program with the dependency table to fill in; the I1 to I2 row and the RAW cell for I1 to I3 were given, which leaves eight cells to work out.)

```mips
MUL R1, R2, R3   # I1
ADD R4, R4, R1   # I2
MUL R1, R5, R6   # I3
SUB R4, R4, R1   # I4
```

**Answer:**

| Pair | RAW | WAR | WAW |
|---|---|---|---|
| I1 to I2 | yes | | |
| I1 to I3 | | | yes |
| I1 to I4 | | | |
| I2 to I3 | | yes | |

Why, row by row:

- I1 to I2: I1 writes R1 and I2 reads it, so RAW. I2 writes R4, which I1 does not touch, so neither WAR nor WAW.
- I1 to I3: both write R1, so WAW. I3 reads only R5 and R6, which I1 does not write, so no RAW. I3 writes R1, which I1 never read (I1 reads R2 and R3), so no WAR.
- I1 to I4: I4 does read R1, but the value it gets is I3's, since I3 overwrote R1 in between. So there is no RAW from I1. I4 writes R4, which I1 neither reads nor writes, so no WAR and no WAW. Even if I4 wrote R1, that write would depend on I3, the most recent writer, not on I1.
- I2 to I3: I2 reads R1 and I3 then overwrites it, so WAR. I3 reads nothing I2 wrote (I2 writes R4), so no RAW. They write different registers, R4 and R1, so no WAW.

Caveat: the quiz asks only about these four pairs, so the table is not the program's full list of dependencies. Two pairs are missing:

- I2 to I4: I2 writes R4 and I4 reads it (RAW); both write R4 (WAW); and I2 reads R4 before I4 overwrites it (WAR).
- I3 to I4: I3 writes R1 and I4 reads it (RAW).

## Dependencies versus hazards

A dependency is a property of the program alone. You find it by reading the instructions and checking which registers each one reads and writes; the pipeline does not enter into it. A hazard is a dependency that produces incorrect execution in a particular pipeline. Hazards therefore depend on both the program, which supplies the dependency, and the pipeline, which decides when each instruction reads and writes. In a given pipeline some dependencies can cause trouble and others never can.

The examples below use the five-stage pipeline (F, D, A, M, W). An instruction reads its source registers in D and writes its destination register in W. One instruction enters the pipeline per cycle.

### Output dependency: never a hazard here

```mips
ADD R1, R2, R3
MUL R1, R4, R5
```

Both instructions write R1, a WAW (output) dependency. The writes must land in program order.

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ... | ... | ... | MUL | ADD |
| C2 | ... | ... | ... | ... | MUL |

In C1, ADD writes R1 while MUL, which has already read R4 and R5 and computed its result, sits in M doing nothing (it is not a memory operation). In C2, MUL writes R1. Every instruction writes in the same stage, one cycle behind its predecessor, so writes always happen in program order. The pipeline satisfies the dependency without any help.

### Anti dependency: never a hazard here

```mips
ADD R1, R2, R3
MUL R1, R4, R5
SUB R4, R6, R7
```

MUL reads R4 and the later SUB writes it: a WAR (anti) dependency.

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | SUB | MUL | ... | ... | ... |
| C2 | ... | SUB | MUL | ... | ... |
| C3 | ... | ... | SUB | MUL | ... |
| C4 | ... | ... | ... | SUB | MUL |
| C5 | ... | ... | ... | ... | SUB |

MUL reads R4 in D during C1, while SUB is only being fetched. SUB writes R4 in W four cycles later, in C5. The read always comes well before the overwrite.

Note: one source labels this row C4. Counting one stage per cycle from F in C1 (D in C2, A in C3, M in C4) puts SUB in W in C5.

Note: one source labels this R4 case "write after read (RAW)" and then calls it "the RAW dependency". MUL reads R4 before SUB writes it, so it is WAR; RAW (read after write) is the reverse order.

### True dependency: a hazard

```mips
ADD R1, R2, R3
MUL R1, R4, R5
SUB R4, R6, R7
DIV R10, R4, R8
```

DIV reads R4, which SUB writes just before it: a RAW (true) dependency.

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ... | DIV | SUB | ... | ... |
| C2 | ... | ... | DIV | SUB | ... |
| C3 | ... | ... | ... | DIV | SUB |
| C4 | ... | ... | ... | ... | DIV |

In C1, DIV reads R4 in D while SUB is still computing the new value in A. DIV gets the stale value of R4. SUB writes the correct R4 in C3, by which time DIV has already computed its result from the old value. In C4, DIV writes that wrong result into R10. Left alone, the program produces an incorrect R10.

Note: one source says DIV writes the stale value "into register R4" in C4. DIV's destination is R10, as the same source says a few lines later; R4 belongs to SUB.

In this pipeline, output and anti dependencies cannot become hazards. True dependencies can.

### How far apart is safe

Not every true dependency is a hazard. It depends on the distance between producer and consumer.

```mips
ADD R1, R2, R3
MUL R7, R4, R5
SUB R4, R6, R7
DIV R10, R4, R8
XOR R11, R1, R7
```

XOR reads R1 (written by ADD) and R7 (written by MUL).

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ... | XOR | DIV | SUB | MUL |

- ADD to XOR via R1: three instructions sit between them. ADD wrote R1 in W the cycle before C1 and has left the pipeline, so XOR reads the correct value. No hazard.
- MUL to XOR via R7: two instructions sit between them. In C1, MUL writes R7 in W in the same cycle that XOR reads it in D. If MUL writes late in the cycle and XOR reads early, XOR gets the stale value. This is a potential hazard; whether it bites depends on the timing within the cycle. The stall example earlier in this lesson took the favourable case, write in the first half of the cycle and read in the second, which is why its ADD could read R1 in C3. Under that design two instructions of separation are enough; without it, three are needed.

The lecture's rule: in this pipeline a true dependence is not a hazard when three or more instructions sit between producer and consumer, and is a hazard when fewer than three do. So MUL to XOR, with two between, is a hazard. This treats a write and a read in the same cycle as unsafe. The stall example earlier in this lesson assumed the favourable timing instead.

The arithmetic behind the rule: if the consumer is d instructions after the producer, it reaches D in the cycle the producer is d stages past D. The producer reaches W three stages after D. With d = 4 (three instructions between), the read comes one cycle after the write. With d = 3 (two between), they coincide. With d = 1 or 2, the read comes first. (The same program also has adjacent pairs of this kind, MUL to SUB via R7 and SUB to DIV via R4; the example ignores them.)

So this pipeline avoids true-dependency hazards when three or more instructions separate the producer from the consumer. With two in between it avoids them only if the register file writes before it reads within a cycle, which the lecture's rule does not assume.

Note: another source says a dependency "3 instructions apart" may not cause a hazard. Its reason, that the result is written before the dependent instruction reads it, matches three instructions in between, and in that case the write precedes the read every time, so the guarantee is firm. The uncertainty applies only to the two-between case. A third source explains the rule by saying the consumer is still being fetched when the producer "executes and writes". That is loose: the producer executes in A well before the consumer is fetched. The precise picture is that the consumer is in F while the producer is in W, and the consumer reads in D the next cycle.

## Three-stage pipeline hazards quiz

This quiz applies the dependency and hazard definitions from the previous topic to a short pipeline. The lecture slide (03-025A) shows the program, a table to tick for each pair, and a cycle-by-cycle view of the pipeline.

### Setup

The pipeline has three stages:

| Stage | Work done |
|---|---|
| S1 | fetch and decode |
| S2 | read registers, ALU operation |
| S3 | read memory, write the result register |

The relevant fact is where registers are read and written: an instruction reads its source registers in S2 and writes its destination register in S3.

The program:

```mips
ADD R1, R2, R3  # I1
SUB R5, R1, R4  # I2
DIV R6, R1, R7  # I3
MUL R7, R1, R8  # I4
```

**Quiz:** For each pair I1 to I2, I1 to I3 and I1 to I4, is there a dependency, and is it a hazard?

The lecture says these three RAW dependencies through R1 are the only dependencies in the program.

**Answer:** All three pairs have a dependency; only I1 to I2 is a hazard.

### Dependencies

ADD writes R1, and SUB, DIV and MUL each read R1. Each pair is therefore a RAW dependency through R1. Answering this part needs only the program text; the pipeline plays no role.

### Hazards

Whether a dependency becomes a hazard depends on when the consumer reads R1 relative to when ADD writes it. With one instruction entering per cycle, the stage occupancy from the cycle in which ADD reaches S3 (labelled C1) is:

| Cycle | S1 | S2 | S3 |
|---|---|---|---|
| C1 | DIV | SUB | ADD |
| C2 | MUL | DIV | SUB |
| C3 | ... | MUL | DIV |

Taking each pair in turn:

- I1 to I2: in C1, SUB is in S2 reading R1 while ADD is in S3 writing it. The read and the write fall in the same cycle. The quiz does not assume the register file writes before it reads, so SUB may get the old value of R1. That is a hazard.
- I1 to I3: DIV reads R1 in S2 during C2. ADD finished S3, and so wrote R1, in C1. DIV sees the new value; no hazard.
- I1 to I4: MUL reads R1 in S2 during C3, two cycles after the write. It reads the same updated value DIV read; no hazard.

The pattern: in this pipeline the write happens one stage after the read, so only the instruction immediately behind the producer can collide with it. Compare the five-stage pipeline of the previous topic, where the gap between read and write is larger and a dependent instruction needs three instructions of separation to be safe, or two if the register file writes before it reads within a cycle.

A side observation the quiz does not ask about: DIV reads R7 and MUL later writes R7, a WAR dependency between I3 and I4. In this in-order pipeline MUL writes R7 in S3 during C4, well after DIV read it in C2, so it is not a hazard either. This conflicts with the lecture's statement that the three RAW dependencies are the only ones, so the register numbers on the slide may differ from the program as written here.

### The general point

Dependencies are a property of the program alone and can be listed from the code. Hazards are a property of the program running on a particular pipeline: they come from the distance between the stage that writes a value and the stage that reads it. The same four instructions on a pipeline with a different gap between the read stage and the write stage could give a different hazard column, with the same dependency column.

## Handling hazards: flush, stall, forward

A program can be full of dependencies and still run correctly, because many of them never turn into hazards in a given pipeline. Only the hazards need handling. The rest can be ignored, which is the one simplification on offer here.

Handling a hazard takes two steps. First the processor has to detect it. Then it applies one or more corrective actions to the dependent instructions:

1. **Flush** them: remove them from the pipeline and replace them with bubbles.
2. **Stall** them: hold them in place so they read the register later, once the value in it is correct.
3. **Fix** the values they already read: supply the correct value directly. This is called forwarding.

The lecture slide for this part (slide 03-026) and the matching diagram in one set of notes summarize the three mechanisms: flush, stall and forward.

### Which action fits which hazard

| Hazard type | Flush | Stall | Forward |
|---|---|---|---|
| Control | Required | Does not apply | Does not apply |
| Data | Does not apply | Possible | Possible, preferred when it works |

Control hazards need a flush. When a branch or jump turns out to go somewhere other than where fetch went, the instructions that entered the pipeline behind it came from the wrong place, so they are not merely early, they are the wrong instructions. Waiting does not make them right and neither does patching their operands. They must be removed and the correct instructions fetched from the target.

Data hazards are the opposite case: the instruction is the right one but would read a stale value. It can be stalled until the value is in the register, or the value can be forwarded to it so it does not have to wait.

### Forwarding

Forwarding uses the fact that a result usually exists somewhere inside the pipeline before it is written to the register file. The pipeline passes that value straight to the stage where the dependent instruction uses it, replacing the stale operand it read earlier. One source describes this as letting the ALU stage "keep" the result so the next instruction can use it.

Example, on the five-stage pipeline (F, D, A, M, W):

```
ADD R1, R2, R3
SUB R4, R1, R5
```

| Cycle | F | D | A | M | W |
|---|---|---|---|---|---|
| C1 | ... | SUB | ADD | ... | ... |
| C2 | ... | ... | SUB | ADD | ... |

Step by step:

1. In cycle C1, SUB is in D and reads R1 from the register file. ADD is in A and is computing the new R1 during that same cycle, so the value SUB reads is stale.
2. At the end of C1, ADD has its result, but it will not write it into R1 until it reaches W, two cycles later.
3. In cycle C2, SUB enters A and ADD moves to M. The result ADD produced at the end of C1 is forwarded to SUB as it starts A, replacing the stale R1.
4. SUB computes with the correct R1, and no cycle is lost.

Without forwarding, SUB would have to stall until ADD's write-back made R1 correct in the register file.

### When forwarding is not enough

Forwarding only works if the value exists by the time the dependent instruction needs it. If the producer finishes its result later than the consumer's point of use, there is nothing to forward yet. Forwarding cannot send a value backward in time. In that case the dependent instruction must stall until the value is produced, and forwarding can then be used to avoid stalling any longer than that. A load followed immediately by an instruction that uses the loaded value is the standard case; the next topic's quiz works through it.

## Flush, stall, or forward quiz

This quiz applies the three corrective actions from the previous topic (flush, stall, forward) to one short program. The lecture slide for it (03-030A) shows the program, the five-stage pipeline, and a grid with one row per instruction pair and one column per action, to be ticked.

The pipeline is the same five-stage pipeline as before; the slide labels D as R and A as A/B, because the third stage also evaluates branches. The tables below use the slide's labels:

| Stage | Name in the tables | Work |
|---|---|---|
| 1 | F | fetch the instruction |
| 2 | R | decode the instruction and read registers |
| 3 | A/B | ALU operation and branch evaluation |
| 4 | M | load from or store to memory |
| 5 | W | write the result to a register |

The program:

```mips
BNE R1, R0, Label  # I1
ADD R4, R5, R6     # I2  wrong path
SUB R5, R4, R3     # I3  wrong path
MUL R1, R2, R3     # I4  produces R1
LW  R1, 0(R1)      # I5  reads R1, produces R1
ADD R1, R1, R1     # I6  reads R1
```

BNE is branch if not equal. The branch is resolved in A/B, its third stage. By then two more instructions have been fetched, I2 and I3, and they are the wrong ones. The correct next instruction is I4. That gives one control hazard (I1 against I2 and I3) and two data dependencies through R1: I4 to I5, and I5 to I6.

**Quiz:** For each group, should the pipeline flush, stall, and/or forward?
(a) I2 and I3, (b) I4 and I5, (c) I5 and I6.

**Answer:**

- (a) Flush only. I2 and I3 should never execute, so there is nothing to wait for and no value to fix. They are removed and replaced with bubbles. Stalling and forwarding apply only to data hazards.
- (b) Forward only. MUL computes R1 in A/B. One cycle later LW needs R1 in A/B to compute its address. MUL's result already sits in the latch after A/B, so it can be passed straight to LW. LW read a stale R1 in its R stage, but the forwarded value replaces it before use. Forwarding works here, and when it works it is preferred over a stall because it costs no cycle. A flush is never used for a data dependency.
- (c) Stall and forward. LW only has the loaded value at the end of its M stage. ADD needs R1 at the start of its A/B stage, which in an unstalled pipeline is the same cycle LW spends in M. The value arrives one cycle too late, so forwarding alone fails. ADD stalls one cycle; the value is then forwarded from LW to ADD, which avoids waiting further for LW to write the register in W.

The (c) case is the usual load-use penalty: a load followed immediately by a consumer of its result costs one bubble even with forwarding.

### Cycle by cycle

Numbering cycles from the fetch of BNE, with "--" for a bubble:

| Cycle | F | R | A/B | M | W |
|---|---|---|---|---|---|
| 1 | BNE | | | | |
| 2 | ADD (I2) | BNE | | | |
| 3 | SUB (I3) | ADD (I2) | BNE | | |
| 4 | MUL | -- | -- | BNE | |
| 5 | LW | MUL | -- | -- | BNE |
| 6 | ADD (I6) | LW | MUL | -- | -- |
| 7 | next | ADD (I6) | LW | MUL | -- |
| 8 | next (held) | ADD (I6), stalled | -- | LW | MUL |
| 9 | ... | next | ADD (I6) | -- | LW |

Step by step:

1. In cycle 3, BNE in A/B resolves the branch. I2 and I3 are flushed, which leaves two bubbles; MUL is fetched in cycle 4.
2. In cycle 6, MUL computes R1 in A/B while LW reads the stale R1 in R.
3. In cycle 7, LW is in A/B and receives MUL's result by forwarding. Meanwhile ADD (I6) reads the stale R1 in R.
4. In cycle 8, LW reads memory in M; the value exists only at the end of this cycle. ADD cannot enter A/B, so it stays in R and a bubble enters A/B. The instruction in F is held too.
5. In cycle 9, ADD enters A/B and gets LW's value forwarded from the latch after M.

Note: the source's cycle table puts the flushed I2 and I3 in W and M in its first row (cycle 6 here), where there should be bubbles, and its third row puts ADD in A/B next to LW in M with no bubble. Recomputed as above, ADD must wait in R for one cycle, which matches the source's own text that ADD stalls once.

## How many stages

The pipelines in this lesson have an ideal CPI of 1: when the pipeline is full and nothing goes wrong, one instruction finishes every cycle. Later lessons cover processors that issue several instructions per cycle, and those can reach a CPI below 1. Each pipeline design has its own ideal CPI that it aims for.

Note: the lecture says the ideal CPI of these later pipelines is "larger than one", and one source says they have "a CPI higher than 1", because they execute more than one instruction per cycle. That is backwards. Finishing more than one instruction per cycle means fewer than one cycle per instruction, so CPI drops below 1.

### The tradeoff

Adding stages changes two of the factors that determine performance, in opposite directions:

- **CPI goes up.** A longer pipeline has more instructions in flight behind any given instruction, so more of them can be caught by a hazard. Branches show this directly: a taken branch resolved in stage k flushes k - 1 instructions, so moving resolution from stage 3 to stage 10 raises the cost from 2 to 9.
- **Cycle time goes down.** Each stage does less work, so the clock can run faster.

The Iron Law ties these together:

```
execution time = number of instructions x CPI x cycle time
```

For a fixed program the instruction count does not change, so execution time moves with the product CPI x cycle time. A higher CPI hurts; a shorter cycle helps. The stage count is chosen to minimize that product. Too few stages gives a long cycle time; too many gives a high CPI.

### Where the optimum lands

The lecture figures plot execution time against the number of stages; one source's figure also shows CPI, cycle time and power. The table summarizes the trends the text describes, not values read off the figures:

| Number of stages | Cycle time | CPI | Execution time | Power |
|---|---|---|---|---|
| Few | Long | Near 1 | High (slow clock) | Low |
| Moderate (10 to 15) | Medium | Somewhat above 1 | Somewhat above the minimum | Acceptable |
| Deep (30 to 40) | Short | Higher | Minimum | High |
| Deeper still | Shorter still | Hazards dominate | Rising again | Higher |

Execution time falls at first, because the shorter cycle more than pays for the few extra hazards. Past some point each extra stage shortens the cycle by less, while the hazard penalty keeps growing, so execution time climbs again. One source notes the curve can have local minima, where a cut in cycle time happens to arrive without new hazards. For modern processors, the performance-only optimum sits around 30 to 40 stages, which is a deep pipeline.

Performance is not the only cost. More stages means more cycles per second, and each cycle drives more pipeline latches, the registers between stages that hold intermediate results. Each latch spends energy every cycle. Power therefore rises quickly with stage count. Counting both performance and power, modern processors settle on about 10 to 15 stages: somewhat slower than the 30 to 40 stage optimum, at a much lower power bill.

## Lesson wrap-up

A pipeline trades a higher clock frequency against the stalls and flushes that hazards cause. Nearly every processor today is pipelined, so later lessons build on this material.
