# Lesson 06 - Instruction-Level Parallelism

## Lesson introduction and the all-in-one-cycle ideal

Earlier lessons dealt with control hazards. Branch prediction (Lesson 4) and if-conversion (Lesson 5) remove most of the stalls that branches cause. Data dependencies remain: an instruction that needs a value another instruction has not produced yet still keeps the pipeline from finishing one instruction every cycle. The lesson asks two questions. What can be done about data dependencies, and why stop at one instruction per cycle at all?

Instruction-level parallelism (ILP) is the measure the lesson builds toward. Informally, it says how many instructions could possibly execute in parallel. The precise definition, and how to compute it, come in later topics.

### The ideal: every instruction in the same cycle

Start from the most optimistic machine imaginable. All pending instructions enter a five-stage pipeline (fetch F, decode D, execute E, memory M, write-back WB) together and move through it in lockstep. The example program uses high-level-language notation rather than assembly opcodes. Columns C1 to C5 are clock cycles; rows I1 to I5 are the instructions in program order. XOR is bitwise exclusive OR.

| Instruction | C1 | C2 | C3 | C4 | C5 |
|---|---|---|---|---|---|
| I1: R1 = R2 + R3 | F | D | E | M | WB |
| I2: R4 = R1 - R5 | F | D | E | M | WB |
| I3: R6 = R7 XOR R8 | F | D | E | M | WB |
| I4: R5 = R8 * R9 | F | D | E | M | WB |
| I5: R4 = R8 + R9 | F | D | E | M | WB |

The lecture figure shows exactly this: five instruction rows, each occupying the same stage in the same cycle, with more rows implied below. Results are written in the last stage, C5.

Adding more instructions does not add cycles. With N instructions, all of them finish in 5 cycles, so cycles per instruction (CPI) is:

```
CPI = 5 / N
N = 5     ->  CPI = 1
N = 50    ->  CPI = 0.1
N = 500   ->  CPI = 0.01
N -> infinity  ->  CPI -> 0
```

A CPI of 0 is the limit, and it is ideal only on paper.

### Why the ideal breaks

The second lecture figure takes the same table and marks R1 in the first two rows. I1 writes R1. I2 reads R1. If both execute in the same cycle, I2 reads R1 before I1 has produced the new value, so I2 computes with a stale operand. The error does not stay local: any later instruction that uses a result computed from a stale value is wrong too, and the program runs incorrectly.

Note: one source says the first two instructions "both read" R1. Per the table, only I2 reads R1; I1 writes it.

The conclusion is that an instruction cannot share a cycle with the instruction whose result it reads. The ideal of everything at once holds only for instructions with no such read-after-write (RAW) dependency between them, and real programs are full of them. Some mechanism has to sequence the dependent ones. Whether forwarding can do that within a single cycle is the subject of the next topic.

## Why forwarding cannot help in the same cycle

The all-in-one-cycle ideal from the previous topic breaks on the second instruction. The running example is:

| # | Instruction | Reads | Writes |
|---|---|---|---|
| I1 | `R1 = R2 + R3` | R2, R3 | R1 |
| I2 | `R4 = R1 - R5` | R1, R5 | R4 |
| I3 | `R6 = R7 XOR R8` | R7, R8 | R6 |
| I4 | `R5 = R8 * R9` | R8, R9 | R5 |
| I5 | `R4 = R8 + R9` | R8, R9 | R4 |

I2 needs the R1 that I1 produces. If both are in E in the same cycle, I2 operates in E on a value of R1 that is not valid yet.

### Forwarding and its timing

Forwarding (from Lesson 3) passes a result from the producing instruction straight to the consuming one, before the result is written to the register file. In an ordinary pipeline this hides most of the cost of a dependency: the consumer is one cycle behind the producer, and the value arrives just in time.

Here the producer and consumer are in E in the same cycle. Draw that cycle as a timeline from its start to its end:

| Point in the cycle | I1 | I2 |
|---|---|---|
| Start | begins computing R2 + R3 | needs R1 now, as an input |
| End | R1 is available | already too late to use it |

The only moment forwarding could deliver R1 is the end of the cycle, when I1 finishes. I2 needs R1 at the start of the same cycle. Making that work would require the value to travel backwards in time, which processors do not offer. Forwarding can give R1 to I2 in the next cycle, not in the current one.

### The fix: stall the dependent instruction

The processor stalls I2 for one cycle. In the next cycle I2 executes and receives R1 by forwarding from I1. The instructions that do not depend on I1, namely I3, I4 and I5, are not held back; they execute in the original cycle alongside I1. The figure for this step shows E over two cycles, with I2 moved to the second.

| Execute cycle | Instructions in E |
|---|---|
| 1 | I1, I3, I4, I5 |
| 2 | I2 (R1 forwarded from I1) |

Note: one source says I2 then runs "concurrently with I3", which contradicts its own next sentence: I3 has no dependency on I1, so it runs in the first cycle with I4 and I5. The CPI computed below is 2 / 5 under either reading.

### Effect on CPI

Count only the execute cycles and ignore the cycles spent filling the pipeline. CPI is cycles divided by instructions.

- Without the dependency, all five instructions execute in 1 cycle: CPI = 1 / 5 = 0.2.
- With the one stall, they take 2 cycles: CPI = 2 / 5 = 0.4.

One dependency doubled the CPI of this five-instruction group. Real code has many such dependencies, and each one pushes CPI further from the ideal. The next topic turns this into a general rule: the chain of RAW dependencies sets the lowest CPI any processor can reach.

Note: one source gives the ideal CPI as 0 in the previous topic and as 0.2 here. Both numbers are right for their own setup: 0 is the limit of all 5 pipeline cycles divided by an unbounded number of instructions, while 0.2 counts only the 1 execute cycle, for exactly 5 instructions. The difference is the baseline, not an error in the arithmetic.

## RAW dependencies set the CPI floor

The previous topic showed that forwarding cannot hand a result to an instruction executing in the same cycle. That limit does not go away on better hardware. Take an ideal processor: it fetches any number of instructions per cycle, reads any number of registers at once, and executes everything it is given in one cycle. It still has to obey RAW dependencies. An instruction that reads a register must wait until the earlier instruction that writes it has produced the value. Waiting costs cycles, so even this processor cannot reach a CPI of 0. The hardware can be made arbitrarily wide; it cannot be made to travel back in time.

### Example: three RAW dependencies

The lecture figure shows five abstract instructions, I1 to I5 (not the running example), with RAW dependencies drawn as green arrows into I2, I4 and I5:

| Dependency | Producer | Consumer |
|---|---|---|
| 1 | I1 | I2 |
| 2 | I3 | I4 |
| 3 | I4 | I5 |

I1 and I3 depend on nothing earlier, so they go first. Each consumer runs one cycle after its producer:

| Cycle | Instructions executing | Why |
|---|---|---|
| 1 | I1, I3 | no producers to wait for |
| 2 | I2, I4 | I1 and I3 finished in cycle 1 |
| 3 | I5 | I4 finished in cycle 2 |

Five instructions take 3 cycles:

```
CPI = 3 cycles / 5 instructions = 0.6
```

Two independent chains (I1 to I2, and I3 to I4 to I5) run side by side. The longer chain, three instructions, sets the cycle count.

### Example: a full chain

The figure then adds a red arrow from I2 to I3. Now every instruction depends on the one before it: I1 to I2 to I3 to I4 to I5. Nothing can overlap, so each instruction gets its own cycle:

| Cycle | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Executing | I1 | I2 | I3 | I4 | I5 |

```
CPI = 5 cycles / 5 instructions = 1
```

The ideal processor's extra width is useless here. It performs exactly like a one-instruction-per-cycle pipeline.

### The general rule

On the ideal processor, RAW dependencies alone decide the lowest CPI a program can reach. With one-cycle execution, the cycle count equals the length of the longest dependency chain, so the floor lies between 0 and 1:

- close to 0 when most instructions are independent and many share each cycle;
- 1 when every instruction depends on the previous one.

RAW dependencies that lengthen the longest chain push CPI up toward 1; a dependency that does not lengthen it costs nothing on this processor. Adding a RAW dependency from I1 to I4 in the first example still gives 3 cycles and a CPI of 0.6. The lecture's shorter version, that more RAW dependencies mean a higher CPI, holds only in this sense. This floor is a property of the instruction sequence, which is the idea the lesson later formalizes as ILP.

## WAW hazards caused by RAW stalls

A RAW stall does more than cost a cycle. Once one instruction is held back while its neighbours proceed, instructions finish out of program order, and that opens the door to a second kind of hazard: write-after-write (WAW). A WAW dependency exists when two instructions write the same register; program order says the later write must be the one that sticks.

### The setup

Take five instructions on the ideal processor from the previous topics, where every independent instruction executes in the same cycle. What each instruction computes does not matter here, only which register it writes:

1. `R1 = ...`
2. `R4 = ...` (reads `R1`, so it has a RAW dependency on instruction 1)
3. `R7 = ...`
4. `R8 = ...`
5. `R4 = ...`

Instructions 2 and 5 both write `R4`. In program order, instruction 5 comes last, so after the whole sequence `R4` should hold instruction 5's result.

### What goes wrong

Instruction 2 cannot execute alongside instruction 1, because forwarding cannot deliver a result within the same cycle. It waits one cycle. Instructions 3, 4 and 5 read nothing that instructions 1 or 2 produce, so they go ahead. The lecture figure shows the following schedule (C5 to C9 are clock cycles 5 to 9, `(...)` is a stall):

| Instruction | C5 | C6 | C7 | C8 |
|---|---|---|---|---|
| 1: `R1 = ...` | E | M | WB R1 | |
| 2: `R4 = ...` | (...) | E | M | WB R4 |
| 3: `R7 = ...` | E | M | WB R7 | |
| 4: `R8 = ...` | E | M | WB R8 | |
| 5: `R4 = ...` | E | M | WB R4 | |

Step by step:

- C5: instructions 1, 3, 4 and 5 execute. Instruction 2 waits for `R1`.
- C6: instruction 2 executes, using the forwarded `R1`. The others are in M, one stage ahead of it.
- C7: instructions 1, 3, 4 and 5 write back. Instruction 5 puts its value in `R4`.
- C8: instruction 2 writes back, also to `R4`, and overwrites instruction 5's value.

The final `R4` now holds instruction 2's result. The programmer expected instruction 5's. Nothing about instruction 5 itself was wrong; the trouble comes entirely from the delay that the RAW dependency imposed on instruction 2.

Note: one source says the C7 write to `R4` is done by "the first instruction". The table shows the first instruction writes `R1` in C7; the C7 write to `R4` is the fifth instruction's.

### The fix

The processor has to notice that a later instruction writes a register that an earlier, still-unfinished instruction will also write, and hold the later write back until the earlier one is done. Here, instruction 5 stalls for two cycles after M:

| Instruction | C5 | C6 | C7 | C8 | C9 |
|---|---|---|---|---|---|
| 1: `R1 = ...` | E | M | WB R1 | | |
| 2: `R4 = ...` | (...) | E | M | WB R4 | |
| 3: `R7 = ...` | E | M | WB R7 | | |
| 4: `R8 = ...` | E | M | WB R8 | | |
| 5: `R4 = ...` | E | M | (...) | (...) | WB R4 |

Instruction 2 writes `R4` in C8 and instruction 5 writes it in C9, so the last write is the one program order intended. One stall would put both writes to `R4` in C8; the lecture stalls instruction 5 twice so that its write lands in a cycle strictly after instruction 2's.

The cost is that instruction 5, which had no data dependency at all, now finishes two cycles late. This is a hazard created only by reusing the register name `R4`, which is why later topics treat WAW as a false dependency that register renaming can remove.

## Dependency quiz

This quiz puts RAW and WAW dependencies together on a processor that tries to finish several instructions per cycle, which means a CPI value below 1. The lecture figure shows the six-instruction sequence with the answer cells filled in.

Note: one source describes the processor as aiming for "CPI > 1". A machine that completes many instructions per cycle aims for CPI < 1; the ">" is a typo.

### Setup

- Classic five-stage pipeline: fetch (F), decode (D), execute (E), memory (M), write-back (WB).
- Forwarding is available: once a result is produced, a dependent instruction can use it in its own E in the next cycle, before the value reaches the register file. An arithmetic result is produced at the end of E; a load result is produced at the end of M, so a dependent instruction waits one cycle longer. The quiz has no loads.
- Each stage handles up to 10 instructions per cycle, so without dependencies all six instructions move through the pipeline together.
- Cycles are numbered from C0, the cycle in which the first instruction is fetched. An instruction with no stalls therefore does F in C0, D in C1, E in C2, M in C3 and WB in C4. In general WB = E + 2.

**Quiz:** The first row is given. Fill in the E and WB cycles for the rest.

| # | Instruction | E | WB |
|---|---|---|---|
| 1 | `MUL R2, R2, R2` | C2 | C4 |
| 2 | `ADD R1, R1, R2` | C3 | ? |
| 3 | `MUL R3, R3, R3` | ? | ? |
| 4 | `ADD R1, R1, R3` | ? | ? |
| 5 | `MUL R4, R4, R4` | ? | ? |
| 6 | `ADD R1, R1, R4` | ? | ? |

**Answer:**

| # | Instruction | Waits on | E | WB |
|---|---|---|---|---|
| 1 | `MUL R2, R2, R2` | nothing | C2 | C4 |
| 2 | `ADD R1, R1, R2` | R2 from #1 (E in C2) | C3 | C5 |
| 3 | `MUL R3, R3, R3` | nothing | C2 | C4 |
| 4 | `ADD R1, R1, R3` | R1 from #2 (E in C3), R3 from #3 (E in C2) | C4 | C6 |
| 5 | `MUL R4, R4, R4` | nothing | C2 | C4 |
| 6 | `ADD R1, R1, R4` | R1 from #4 (E in C4), R4 from #5 (E in C2) | C5 | C7 |

The rule: an instruction executes one cycle after the latest E among its producers, or in C2 if it has none. Step by step:

1. #2 needs R2. #1 executes in C2, the result is forwarded, so #2 executes in C3 and writes back in C3 + 2 = C5.
2. #3 reads and writes only R3, which no earlier instruction touches. It runs unstalled: E in C2, WB in C4.
3. #4 needs R1 from #2 (C3) and R3 from #3 (C2). The later one is C3, so E is in C4 and WB in C6.
4. #5 reads and writes only R4. Like #3 it is independent: E in C2, WB in C4.
5. #6 needs R1 from #4 (C4) and R4 from #5 (C2). The later one is C4, so E is in C5 and WB in C7.

Note: the source's explanation of #4 says it "must wait to execute in cycle C3". That cannot be right: #2 itself executes in C3, and forwarding only delivers its result in the following cycle. The source's own answer table says C4, which is correct.

Note: the source calls #5 "analogous to the second instruction, i.e., no dependencies". The second instruction depends on #1; the independent instruction #5 resembles is #3.

### The WAW check

Three instructions write R1: #2, #4 and #6. Their write-backs land in C5, C6 and C7, which is program order. The last write, in C7, belongs to #6, the last writer in the program, so the register ends with the intended value and no extra stall is needed. The RAW chain through R1 is what forces this order here: each ADD has to wait for the previous one anyway, so the writes cannot overtake each other. Compare this with the WAW topic, where an independent later writer would have finished first and had to be held back.

There is also no write-after-read (WAR) problem, where a later instruction overwrites a register before an earlier one has read it (Lesson 3; the next topic returns to it). #4 overwrites R1 in C6, but #2 had already read R1 in its own execute cycle, C3, and finished its write-back in C5.

## True versus false (name) dependencies

The previous topics showed two kinds of register dependency causing trouble for a processor that wants to run many instructions per cycle. A RAW dependency costs time, because the later instruction needs a value the earlier one has not produced yet; it must wait for that value to be forwarded. A WAW dependency matters because the register must end up holding the value of the last writer in program order, even if an earlier writer was delayed and finishes later. A third kind, the WAR dependency or anti-dependency, matters for the mirror-image reason: a later instruction must not overwrite a register before an earlier instruction has read the old value from it.

The lesson illustrates all three with one figure, a short instruction sequence containing a RAW, a WAR and a WAW dependency. A minimal sequence of the same kind (not the figure's own instructions):

```
I1: R1 = R2 + R3
I2: R4 = R1 - R5    ; RAW on R1 with I1
I3: R1 = R6 + R7    ; WAW on R1 with I1, WAR on R1 with I2
```

### True dependencies

RAW is the **true dependency**. The data really flows from one instruction to the other: I2 computes with the number I1 produced, and that flow is part of what the program means. Nothing can remove it. The only way to resolve a RAW dependency is to delay the reader until the value exists.

### False dependencies

WAR (anti) and WAW (output) dependencies are **false dependencies**, also called **name dependencies**. Nothing fundamental links the instructions involved. They conflict only because the program reuses the same register name for two different results. In the example, I3 does not care about I1's value or I2's read; it just happens to put its result in R1. If I3 wrote to an unused register, say R8, both its WAW with I1 and its WAR with I2 would disappear, and I3 could run whenever its own inputs were ready.

This makes the distinction practical. A true dependency can only be waited out. A false dependency can be removed entirely by changing which registers the instructions use, which is what the next two topics do: first by keeping several versions of a register, then by register renaming.

Note: one source, explaining that two writers to the same register create a WAW dependency, then says that giving the later writer another register makes "the WAR dependency" go away. The case being described is WAW; changing the register removes both kinds, but the sentence meant WAW.

## Duplicating register values

The first fix proposed for false dependencies is blunt: if two instructions want to write the same register, let both of them, and keep both results. Each write creates a new version of the register, and every reader picks the version it is supposed to see.

### The example program

The lecture uses this sequence, with some later instruction that reads R4:

```
1: R1 = R2 + R3
2: R4 = R1 - R5
3: R3 = R4 + 1
4: R4 = R8 - R9
   ...
   ... = R4 ...
```

The RAW chain 1 to 2 to 3 sets the timing. Instruction 1 executes in cycle C100. Forwarding hands R1 to instruction 2, which executes in C101. Forwarding then hands R4 to instruction 3, which executes in C102. Instruction 4 reads only R8 and R9, so nothing stops it from executing in C100 alongside instruction 1. The one thing it shares with instruction 2 is the destination R4: a WAW dependency, which is a false (name) dependency. (It also has a WAR dependency with instruction 3 on R4, which the same versioning handles.)

The E stage alone looks like this:

| Instruction | C100 | C101 | C102 |
|---|---|---|---|
| 1: R1 = R2 + R3 | E | | |
| 2: R4 = R1 - R5 | | E | |
| 3: R3 = R4 + 1 | | | E |
| 4: R4 = R8 - R9 | E | | |

### Where it goes wrong

The second figure adds the M and WB stages, and the problem becomes visible:

| Instruction | C100 | C101 | C102 | C103 |
|---|---|---|---|---|
| 1: R1 = R2 + R3 | E | | | |
| 2: R4 = R1 - R5 | | E | M | WB |
| 3: R3 = R4 + 1 | | | E | |
| 4: R4 = R8 - R9 | E | M | WB | |

Instruction 4 writes R4 in C102. Instruction 2, held back one cycle by its RAW dependency on instruction 1, writes R4 in C103. With a single R4, the last write in time wins, so R4 ends up holding instruction 2's result. The program says the later reader should see instruction 4's result. The out-of-order schedule has quietly changed the program's meaning.

### The versioning rule

Instead of one R4, the processor stores two: the version written by instruction 2 and the version written by instruction 4. A reader searches the stored versions and takes the one produced by the closest earlier writer in program order. Which write landed last in cycle time does not matter.

Applied to the example:

- Instruction 3 comes after instruction 2 and before instruction 4 in program order, so it reads instruction 2's version of R4. That instruction 4 produced its value earlier in time (C100 to C102) is irrelevant.
- The later reader comes after instruction 4, so it reads instruction 4's version, even though instruction 2's write happened later, in C103.

Both readers get the value the program intends, and instruction 4 is free to run in C100 without being stalled to protect the write order.

Note: one source says a reader should search the past versions and "select the most recent" one, and another source says each read uses a version "based upon the chronological order of the writes", namely "the value generated by the most recent write operation". Read as most recent in time, that rule would give the later reader instruction 2's C103 value, which is wrong. Both sources do give the right answer for each reader in the example; only the general wording is loose. The correct rule, stated by a third source, is most recent in program order before the reader.

### Caveat

The scheme is correct, but storing several versions of each register and searching them on every read is complicated to build, and one source adds that it is time consuming. The complexity is the motivation for register renaming, which gets the same result with a mapping table instead of a search.

## Register renaming and the RAT

Register renaming removes the same false dependencies as versioning (the previous topic), without storing and searching several versions of each register.

### Architectural and physical registers

Renaming splits the idea of a register in two:

- **Architectural registers** are the names the programmer and compiler use, such as `R1` in `ADD R1, R2, R3`.
- **Physical registers** are all the places in the processor where a value can actually be stored. There are more of them than architectural registers.

While the processor fetches and decodes instructions, it rewrites each one to name physical registers instead of architectural ones. Because the program the processor actually runs no longer reuses a storage location for two different results, WAR and WAW hazards from name reuse disappear. RAW dependencies stay, since those are real data flow.

### The register allocation table (RAT)

The processor tracks the mapping in a table called the **register allocation table (RAT)**. It has one entry per architectural register (`R0`, `R1`, ...), and each entry holds the physical register that currently contains that architectural register's value. The RAT comes back repeatedly in later lessons.

Note: all three sources expand RAT as "register allocation table". Much of the literature calls the same structure the "register alias table". The table is the same either way.

Note: one source says the RAT maps physical registers to architectural registers. Its own next sentence, and the other sources, have the direction right: the RAT is indexed by architectural register and gives the physical one.

### Renaming rules

For each instruction, in program order:

1. Look up each **source** register in the RAT and replace it with the physical register found there.
2. Take a new free physical register for the **destination**, rewrite the destination to it, and update that architectural register's RAT entry to point at it.

Sources are looked up before the destination entry is updated, so an instruction that reads and writes the same architectural register reads the old value. A later instruction that reads the register finds the new entry, so it gets the latest write before it in program order.

Note: for `ADD R1, R2, R3`, one source lists `R1`, `R2` and `R3` as the registers that are read. Only `R2` and `R3` are read; `R1` is the destination and gets a new physical register.

Note: another source says a renamed read gets its value "from the instruction prior, not the most recent write to the register". The rule is simpler: a read gets the most recent write to that architectural register that comes earlier in program order. That write may not be the one that finishes last in time.

### Worked example

Start with `Rn` mapped to `Pn` (`R1` to `P1`, `R2` to `P2`, and so on), and take `P17` as the first free physical register.

| # | Fetched | Source lookups | New destination | Renamed |
|---|---|---|---|---|
| 1 | `ADD R1, R2, R3` | R2 = P2, R3 = P3 | R1 to P17 | `ADD P17, P2, P3` |
| 2 | `SUB R4, R1, R5` | R1 = P17, R5 = P5 | R4 to P18 | `SUB P18, P17, P5` |
| 3 | `XOR R6, R7, R8` | R7 = P7, R8 = P8 | R6 to P19 | `XOR P19, P7, P8` |
| 4 | `MUL R5, R8, R9` | R8 = P8, R9 = P9 | R5 to P20 | `MUL P20, P8, P9` |
| 5 | `ADD R4, R8, R9` | R8 = P8, R9 = P9 | R4 to P21 | `ADD P21, P8, P9` |

What changed in the RAT after the five instructions: `R1` to `P17`, `R4` to `P18` and then `P21`, `R5` to `P20`, `R6` to `P19`. All other entries still hold their starting `Pn`.

The steps:

- Instruction 1 writes `R1` into `P17`, not `P1`. Each result goes to a fresh register, so nothing an earlier instruction still needs gets overwritten. In the lecture figure the physical register number simply goes up by one with each write.
- Instruction 2 reads `R1` and finds `P17`, so the true RAW dependency on instruction 1 is kept.
- Instruction 4 writes `R5`, which instruction 2 reads. Before renaming this is a WAR dependency. After renaming, instruction 2 reads `P5` and instruction 4 writes `P20`, so the two do not interfere.
- Instructions 2 and 5 both write `R4`, a WAW dependency. After renaming they write `P18` and `P21`. The RAT ends with `R4` mapped to `P21`, so any later reader of `R4` gets instruction 5's value. It does not matter which write finishes first.

## Renaming quiz and false dependencies after renaming

### The quiz

**Quiz:** The processor fetches the six instructions below. Before the first one, the RAT maps each architectural register to the physical register of the same number: R1 to P1, R2 to P2, and so on up to R6 to P6. Free physical registers are handed out in order starting at P7, and the first instruction is already renamed for you as `MUL P7, P2, P2`. Rename the remaining five instructions and give the final RAT.

```
MUL R2, R2, R2
ADD R1, R1, R2
MUL R2, R4, R4
ADD R3, R3, R2
MUL R2, R6, R6
ADD R5, R5, R2
```

**Answer:** Each instruction first looks up its source registers in the current RAT, then takes the next free physical register for its destination and updates the RAT entry for that destination. Sources are read before the destination is remapped, which matters when a register is both read and written (`ADD R1, R1, R2` reads the old R1).

| # | Fetched | Sources looked up | Destination gets | Renamed | RAT change |
|---|---|---|---|---|---|
| 1 | `MUL R2, R2, R2` | R2 = P2 | P7 | `MUL P7, P2, P2` | R2 to P7 |
| 2 | `ADD R1, R1, R2` | R1 = P1, R2 = P7 | P8 | `ADD P8, P1, P7` | R1 to P8 |
| 3 | `MUL R2, R4, R4` | R4 = P4 | P9 | `MUL P9, P4, P4` | R2 to P9 |
| 4 | `ADD R3, R3, R2` | R3 = P3, R2 = P9 | P10 | `ADD P10, P3, P9` | R3 to P10 |
| 5 | `MUL R2, R6, R6` | R6 = P6 | P11 | `MUL P11, P6, P6` | R2 to P11 |
| 6 | `ADD R5, R5, R2` | R5 = P5, R2 = P11 | P12 | `ADD P12, P5, P11` | R5 to P12 |

Final RAT:

| Architectural | Physical |
|---|---|
| R1 | P8 |
| R2 | P11 |
| R3 | P10 |
| R4 | P4 |
| R5 | P12 |
| R6 | P6 |

R4 and R6 are only read, so they keep their initial mappings. R2 is written three times and ends at P11, the last of its three versions.

Note: one source's step-by-step RAT tables show R3 mapped to "R3" in the snapshots after instructions 1 to 3; it should read P3 until instruction 4 remaps it to P10.

### Dependencies before and after renaming

The lecture figure draws the quiz program with true dependencies as solid purple arrows and output and anti-dependencies as dashed green arrows.

In the original program, all the dependencies that constrain ordering involve R2 (longer-range ones, such as the output dependency from 1 to 5, are implied by these):

| Kind | Between instructions | Register |
|---|---|---|
| True (RAW) | 1 -> 2, 3 -> 4, 5 -> 6 | R2 |
| Anti (WAR) | 2 -> 3, 4 -> 5 | R2 |
| Output (WAW) | 1 -> 3, 3 -> 5 | R2 |

The RAW and WAR links together form an unbroken chain 1 -> 2 -> 3 -> 4 -> 5 -> 6. If false dependencies must be respected, each instruction waits for the one before it, one instruction per cycle. Measured as CPI and as instructions per cycle (IPC):

- CPI = 6 cycles / 6 instructions = 1
- IPC = 1 / CPI = 1

After renaming, the three writes to R2 go to P7, P9 and P11, so no two instructions share a destination and no instruction overwrites a value someone else still has to read. The WAR and WAW links disappear. The true dependencies survive, now through P7 (1 -> 2), P9 (3 -> 4) and P11 (5 -> 6). Renaming cannot remove those; the consumer still needs the producer's value.

What remains is three independent pairs. On a processor that can run any number of ready instructions per cycle:

| Cycle | Instructions |
|---|---|
| 1 | 1, 3, 5 (the producers) |
| 2 | 2, 4, 6 (the consumers) |

- CPI = 2 cycles / 6 instructions = 1/3, about 0.33
- IPC = 1 / CPI = 3

The same six instructions go from six cycles to two. Nothing about the computation changed; the program simply stopped reusing one register name for three unrelated results.

## What ILP is

With register renaming in hand, the lesson can give a precise name to the quantity it has been chasing. ILP is the IPC a program achieves on an imaginary ideal processor, the same one used in `RAW dependencies set the CPI floor`, now defined precisely.

### The ideal processor

The ideal processor has two properties:

1. It completes an entire instruction in 1 cycle. There is no pipeline to fill and no multi-cycle latency; every stage of the instruction (fetch, decode, execute, memory access and write-back) happens inside that one cycle.
2. It can complete any number of instructions in the same cycle. There is no limit on issue width, functional units or registers.

The one rule it must still follow is that true dependencies are obeyed. A true dependency is a RAW dependency: an instruction reads a value that an earlier instruction produces, so it cannot run before or alongside that producer. The false (name) dependencies, WAR and WAW, do not count, because renaming removes them.

Without the dependency rule, this processor would run the whole program in a single cycle, however long the program is. That would be fast and wrong: dependent instructions would read stale values. The true dependencies are what keep the result valid, and they alone decide how many cycles the program takes. ILP therefore measures how parallel the code is once only real data flow is allowed to hold it back.

| Ideal processor property | Consequence |
|---|---|
| Whole instruction in 1 cycle | A dependent instruction can run in the very next cycle after its producer |
| Unlimited instructions per cycle | Every instruction whose inputs are ready runs at once |
| Obeys only true (RAW) dependencies | The longest RAW chain sets the cycle count |

Note: one source says the ideal processor "dispatches" an entire instruction in 1 cycle. The lecture model is that it completes (executes) the instruction in 1 cycle; dispatching alone would say nothing about when the result is available to a dependent instruction.

### A property of the program

ILP belongs to the program, not to any processor. The ideal processor is a fixed reference model, so the only input that varies is the code and its true dependencies. This is why a question such as "what is the ILP of this program on an Intel Core i7?" has no meaning. The meaningful question about a real processor is the program's IPC on it, which depends on that processor's issue width, functional units, branch prediction and in-order or out-of-order execution.

Real processors are not ideal, so the IPC they reach on a program generally differs from its ILP. What ILP gives is a measure of how much parallelism exists in the code for any processor to exploit. The method for computing it, and the comparison with real IPC, follow in the next topics.

## Computing ILP: method, example and quiz

ILP is the IPC that a program reaches on the ideal processor of the previous topic. Getting the number takes three steps:

1. Rename the registers, using the RAT, so that only true dependencies remain.
2. "Execute" the program on the ideal processor: give each instruction the earliest cycle that its true dependencies allow, and count the cycles.
3. Divide: ILP = (number of instructions) / (number of cycles).

### Worked example

The program below is already renamed to physical registers (P), so only true (RAW) dependencies are left.

```
I1: ADD P10, P2, P3
I2: XOR P6, P7, P8
I3: MUL P5, P8, P9
I4: ADD P4, P8, P9
I5: SUB P11, P10, P5
```

I5 reads P10, which I1 writes, and P5, which I3 writes. Nothing else reads a value produced inside the program. Step by step:

- I1, I2, I3 and I4 have no producers in the program, so all four run in cycle 1.
- I5 needs the results of I1 and I3, both from cycle 1, so it runs in cycle 2.
- The program takes 2 cycles, and ILP = 5 / 2 = 2.5.

The lecture slide shows the same thing as a schedule:

| instruction | depends on | cycle |
|---|---|---|
| I1 | none | 1 |
| I2 | none | 1 |
| I3 | none | 1 |
| I4 | none | 1 |
| I5 | I1 (P10), I3 (P5) | 2 |

The 2.5 belongs to the program. It does not change with the processor the program later runs on.

Note: one source says I5 waits for "I3 and I5"; the dependencies it lists itself are on I1 and I3, so the correct pair is I1 and I3.

### Shortcuts and traps

- Renaming is optional in practice. On the original program with architectural registers, mark only the true dependencies and ignore WAR (anti) and WAW (output) dependencies. Renaming would remove those anyway, so skipping it gives the same schedule with less writing.
- Count the cycles carefully. Each instruction goes one cycle after the latest of its producers, not one cycle after the instruction above it.
- Keep the ratio the right way up. ILP is instructions divided by cycles. Cycles divided by instructions is the CPI of the ideal processor, which is a different number.

### Quiz

**Quiz:** What is the ILP of this program?

```
I1: ADD R1, R1, R1
I2: ADD R2, R2, R1
I3: ADD R3, R2, R1
I4: ADD R6, R7, R8
I5: ADD R8, R3, R7
I6: ADD R1, R1, R1
I7: ADD R1, R7, R7
```

**Answer:** 1.75. Track only the true dependencies, using the latest earlier write of each source register:

| instruction | reads from | cycle |
|---|---|---|
| I1 | no producer in the program | 1 |
| I2 | R1 from I1 | 2 |
| I3 | R2 from I2, R1 from I1 | 3 |
| I4 | no producer (R7 and R8 are not yet written) | 1 |
| I5 | R3 from I3 | 4 |
| I6 | R1 from I1 | 2 |
| I7 | no producer (R7 is never written) | 1 |

Why each of the less obvious cases lands where it does:

- I3 depends on both I1 and I2. I2 is the later of the two (cycle 2), so I3 runs in cycle 3.
- I5 writes R8, which I4 reads. That is a WAR dependency, a false one, so I5 is placed only by its read of R3 and goes in cycle 4.
- I6 and I7 both write R1, which earlier instructions also use (I1, I2 and I3 for I6; I1, I2, I3 and I6 for I7). Those are WAR and WAW dependencies, so they do not count. I6 still reads R1 from I1 and goes in cycle 2. I7 reads only R7 and goes in cycle 1.

The longest chain is I1, I2, I3, I5, which is 4 cycles. ILP = 7 / 4 = 1.75.

## ILP ignores structural and control dependencies

ILP is computed from true dependencies only; false dependencies are ignored because renaming removes them. Two other kinds of dependency limit real processors: structural and control. ILP ignores both.

Note: one source calls structural and control dependencies "two other types of data dependencies." They are not data dependencies. A structural dependency is about hardware, and a control dependency is about which instructions run, not about values passed between registers.

### Structural dependencies

A structural dependency arises when the hardware cannot do everything that is ready in the same cycle, for example two additions ready but only one adder. This is a property of how the processor was built, not of the program. ILP assumes ideal hardware with unlimited units, so the rule is simple: any instruction whose true dependencies are satisfied executes in that cycle. Nothing waits for a free adder.

### Control dependencies

A control dependency exists because instructions after a branch should run only if the branch goes their way. ILP removes this by assuming perfect same-cycle branch prediction: each branch is predicted correctly in the same cycle it is fetched, before it executes. The ideal processor therefore sees the correct post-branch instructions immediately and never fetches or squashes wrong-path work. In the example below, the branch is fetched just before cycle 1, so the branch target is already known in cycle 1.

Note: one source says the branch is predicted "at the point of program load." The precise assumption is prediction in the cycle the branch is fetched; the target runs in cycle 1 here because, in this model, that fetch happens before cycle 1, not because of anything done at load time.

### Example

The program below has a branch (BNE, branch if not equal) that is taken to `Label`.

```
    ADD R1, R2, R3      # I1
    MUL R1, R1, R1      # I2
    BNE R5, R1, Label   # I3
    ADD R5, R1, R2      # I4, fall-through, not executed
    ...
Label:
    MUL R5, R7, R8      # IN
```

| Instruction | Waits on | Cycle |
|---|---|---|
| I1 `ADD R1, R2, R3` | nothing | 1 |
| I2 `MUL R1, R1, R1` | I1, true dependency on R1 | 2 |
| I3 `BNE R5, R1, Label` | I2, true dependency on R1 | 3 |
| IN `MUL R5, R7, R8` | nothing | 1 |

Step by step:

1. I1 has no producers, so it runs in cycle 1.
2. I2 reads R1, which I1 writes, so it runs in cycle 2. I2 also writes R1 after I1 does, a WAW (output) dependency, but that is false and does not count.
3. I3 reads R1 from I2, so it runs in cycle 3. That is when the branch actually executes.
4. IN reads R7 and R8, which nothing before it writes. Because the branch was predicted taken when it was fetched, IN is known to be on the correct path and runs in cycle 1. IN writes R5, which I3 reads; that is a WAR dependency, also false, so it does not delay IN.
5. The branch behaves like an instruction that produces no result. It still has to execute, but no later instruction waits for it. Instructions that depend on `IN` can also run before the branch executes.

The branch resolves in cycle 3, but the code at `Label` started two cycles earlier with no penalty. With perfect prediction, control dependencies add no delay, so they can be left out of ILP calculations along with structural ones. Real processors get neither assumption for free, which is why their IPC is at most the ILP and usually lower, the subject of the next topic.

## ILP versus IPC on a real processor, with quiz

ILP is the IPC of an ideal processor: perfect branch prediction, unlimited hardware, constrained only by true data dependencies. A real processor's IPC can match a program's ILP, but generally does not; they are equal by construction only on a perfect out-of-order processor. For a real machine, IPC is worked out from its own properties: issue width, functional units, and whether it executes in order.

Because ILP is computed with no processor limitations at all, it is an upper bound:

ILP >= IPC

### Worked example: one program, several answers

The program is the lesson's running example, renamed in `Register renaming and the RAT`:

```
I1: ADD R1, R2, R3
I2: SUB R4, R1, R5
I3: XOR R6, R7, R8
I4: MUL R5, R8, R9
I5: ADD R4, R8, R9
```

The processor is 2-issue (it can start two instructions per cycle), out-of-order superscalar (it can start more than one instruction per cycle, and need not run them in program order), with one MUL unit and a set of units that each do one ADD, SUB or XOR per cycle.

**ILP.** The only true dependency is I1 to I2 through R1. The WAR dependency on R5 (I2 reads it, I4 writes it) and the WAW dependency on R4 (I2 and I5) are name dependencies, which renaming removes. I1, I3, I4 and I5 all run in cycle 1, I2 in cycle 2. ILP = 5 / 2 = 2.5. This is the two-cycle schedule from `Why forwarding cannot help in the same cycle`, where the same result appeared as CPI = 2 / 5.

**IPC with two ADD/SUB/XOR units.** Lecture answer: IPC = 5 / 2 = 2.5, equal to the ILP. The lecture schedules I1 and I3 on the two ADD/SUB/XOR units and I4 on the MUL unit in cycle 1, then I2 and I5 in cycle 2. Cycle 1 therefore holds three instructions, so the lecture does not apply the 2-issue limit. If the 2-issue limit is enforced, five instructions need at least three cycles, for example I1 and I3 in cycle 1, I2 and I4 in cycle 2, I5 in cycle 3, and IPC = 5 / 3, about 1.67.

**IPC with one ADD/SUB/XOR unit.** Now every ADD, SUB and XOR is serialized on the single unit, and only I4 can share a cycle with one of them:

| Cycle | ADD/SUB/XOR unit | MUL unit |
|---|---|---|
| 1 | I1 | I4 |
| 2 | I2 | |
| 3 | I3 | |
| 4 | I5 | |

I2 still goes before I3 and I5 because it is the oldest ready instruction in cycle 2. IPC = 5 / 4 = 1.25, half the ILP. In the one-unit case the issue width never binds (at most two instructions per cycle), so 1.25 stands.

Note: one source describes the processor as having one ADD/SUB/XOR unit and computes IPC "ignoring, then including" the structural limits; another describes two units, then a modified processor with one. The schedules agree either way: with two ADD/SUB/XOR units the lecture's 2.5 holds only if the 2-issue limit is ignored, and the 2-issue IPC is 5 / 3; with one unit the IPC is 1.25.

### Quiz

**Quiz:** The processor is 3-issue, in-order, with 3 general-purpose arithmetic logic units (ALUs) that can run any instruction. What are the ILP and the IPC of this program?

```
I1: ADD R1, R2, R3
I2: ADD R2, R3, R4
I3: ADD R3, R1, R2
I4: ADD R7, R8, R9
I5: ADD R1, R7, R7
I6: ADD R1, R4, R5
```

**Answer:** ILP = 3, IPC = 2.

The true dependencies are I1 to I3 (R1), I2 to I3 (R2) and I4 to I5 (R7). Everything else, such as the WAW on R1 among I1, I5 and I6, is a name dependency.

For ILP, I1, I2, I4 and I6 run in cycle 1, and I3 and I5 in cycle 2. ILP = 6 / 2 = 3.

For IPC, an in-order processor cannot start an instruction before an older one that is still waiting:

| Cycle | Instructions | Why not more |
|---|---|---|
| 1 | I1, I2 | I3 needs R1 and R2 from I1 and I2; in order, I4 cannot pass I3 |
| 2 | I3, I4 | I5 needs R7 from I4 |
| 3 | I5, I6 | |

IPC = 6 / 3 = 2. The 3-issue width is never used in full.

Note: one source says I3 is delayed to cycle 2 because the in-order processor must wait for I2. That misattributes the delay. I3 waits for cycle 2 because of its true dependencies on I1 and I2, which it would also do on the ideal processor. The in-order rule is what holds I4 back to cycle 2, and that delay is what pushes I5 to cycle 3.

A 2-issue in-order version of the same processor also gives IPC 2 (the same three cycles of two). On the 3-issue machine, then, the binding limit is in-order execution combined with the dependencies, not the issue width; at 2-issue the width alone would also force three cycles (6 / 2). Real IPC usually comes from several such limits acting together.

## Issue width, in-order versus out-of-order, and lesson outro

ILP depends only on the program; IPC depends on the program and on the processor's issue width, functional units and execution order, and ILP >= IPC. The question for a real processor is which of those limits matters most.

### Which limit binds

The lecture's summary slide crosses issue width with execution order. Its content:

| Processor | Issue width | What mostly limits IPC |
|---|---|---|
| Narrow-issue, in-order | 1 to 3 instructions per cycle | The narrow issue width |
| Wide-issue, in-order | about 4 or more instructions per cycle | In-order execution |
| Wide-issue, out-of-order | about 4 or more instructions per cycle | Best case; no single limit dominates. IPC gets closest to ILP if the processor meets the three requirements below, and what remains are the true data dependencies, finite resources and imperfect branch prediction |

The reasoning behind the first two rows:

- A narrow-issue in-order processor can start only one, two or maybe three instructions per cycle. When a program has more independent instructions ready than the processor can start, the width is the ceiling. Being in-order costs comparatively little, because the processor could use only a small part of any extra parallelism that out-of-order execution would expose.
- A wide-issue in-order processor has slots to spare. What wastes them is the in-order rule: when the next instruction in program order waits on a dependency, everything behind it waits too, even independent instructions. The width is no longer the problem; the ordering is.

The lecture says narrow issue means "one, two, maybe three" instructions per cycle and wide issue means 4 "maybe or more". The boundary is approximate, and the 3-issue in-order quiz shows a case where in-order execution, not the width, is the limit.

### What a wide-issue out-of-order processor needs

For IPC to approach ILP, a wide-issue out-of-order processor must do three things:

1. Fetch, decode and execute many more than one instruction per cycle, in practice about 4 or more, not just 2. This is the wide-issue part.
2. Eliminate false dependencies, that is WAR and WAW name dependencies. Register renaming does this.
3. Execute instructions out of program order, so an instruction stalled on a true dependency does not block independent instructions behind it. This is the out-of-order part.

Each requirement narrows one of the gaps between the real processor and the ideal one. Width raises the per-cycle cap, renaming removes the dependencies that exist only because registers were reused, and reordering removes the in-order stall. A finite issue width, finite functional units and imperfect branch prediction still remain, so IPC approaches ILP and reaches it only when none of those limits binds for the program at hand.

### Lesson outro

The lesson ends on an optimistic note. A program can have many data dependencies and still have high ILP, so excellent performance is achievable in principle. The ideal processor used to measure it is not buildable as described: unlimited width, unlimited resources and perfect same-cycle branch prediction are not on offer. The following lessons show how a real processor gets close to this ideal using hardware structures of limited size and complexity.
