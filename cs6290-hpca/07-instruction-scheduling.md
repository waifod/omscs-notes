# Lesson 07 - Instruction Scheduling

## Lesson introduction and improving IPC

This lesson is about instruction scheduling: deciding which instruction runs when, so that a program runs faster even though its instructions depend on each other's results, and so that the processor can dispatch and execute more than one instruction per cycle. Two goals, one mechanism.

### Where the IPC goes

Instructions per cycle (IPC) is what the processor achieves. Instruction-level parallelism (ILP) is what the program allows: the number of instructions per cycle an ideal machine could run, given only the true data dependencies. The previous lesson showed that ILP can be well above 1, typically larger than about 4. One source says only that ILP is much greater than 1, with no number; another does not discuss its size.

A real processor falls short of ILP for four reasons, one per kind of dependency. Getting IPC close to ILP means dealing with all four. The lesson's opening figure pairs each kind with its remedy:

| Dependency | What it is | Remedy |
|---|---|---|
| Control | The next instruction depends on a branch outcome | Branch prediction |
| False (name): write-after-read (WAR), write-after-write (WAW) | Two instructions reuse the same register name without passing a value between them | Register renaming |
| True: read-after-write (RAW) | An instruction needs a value another instruction produces | Out-of-order execution |
| Structural | Not enough hardware in a given cycle | Wider issue |

Taking them in turn:

- **Control dependencies.** Branch prediction lets the processor fetch past a branch before it resolves; when the prediction is correct, no cycles are wasted on the wrong path. On modern machines prediction is usually good, so as far as control dependencies go, IPC can approach ILP.
- **False dependencies.** WAR and WAW exist only because the program reuses register names. Register renaming gives each new result its own storage, so these dependencies disappear from the program entirely and stop costing IPC.
- **True dependencies.** RAW cannot be removed: the consumer has to wait for the value. Out-of-order execution softens the cost by running, in each cycle, any instruction whose inputs are ready, rather than waiting for older instructions to go first. Independent work fills the gap while the dependent instruction waits for its value to be forwarded.
- **Structural dependencies.** These happen when an instruction is ready but no resource is free to run it that cycle. A wider-issue processor, one that handles more instructions per cycle with more resources, reduces them.

### What the lesson builds

The remedies above are easy to apply on paper. This lesson is about building two of them, register renaming and out-of-order execution, in hardware that a processor can implement. Branch prediction was covered in earlier lessons. The vehicle for the hardware version is Tomasulo's algorithm, introduced in the next section.

## Tomasulo's algorithm and the big picture

Tomasulo's algorithm is an out-of-order execution technique from the 1960s, first used in the floating-point unit of the IBM System/360 Model 91, one high-end model of the 360 family. It does two jobs. It tracks which instructions have their inputs ready for the next cycle and which are still waiting on a value some earlier instruction has not produced yet. It also performs a form of register renaming. Its structure is close to what modern out-of-order processors still use, which is why the lesson studies it in detail instead of treating it as history.

### Original versus modern

| Characteristic | Original Tomasulo | Modern processors |
|---|---|---|
| Instructions handled | Floating-point (FP) only | All instruction types |
| Instruction window (upcoming instructions examined) | A few | Hundreds |
| Exceptions | Rudimentary, imprecise handling | Extensive, explicit hardware support (a later lesson) |

The original could get away with weak exception handling because FP-heavy programs were a niche and machines ran one program at a time, so exceptions could be dealt with case by case.

Note: one source says the original had "no exception handling". That overstates it: the original did handle exceptions, just crudely and without precise ordering.

### The datapath

The figures build the hardware up one block at a time. In order:

1. **Fetch and instruction queue (IQ).** Fetch delivers instructions in program order into the IQ, a first-in, first-out queue. In the original these are FP instructions only.
2. **Reservation stations (RS).** The instruction at the head of the IQ goes into a free RS, where it waits until its operands are ready. Each execution unit has its own RSes: adder stations for ADD and SUB, multiplier stations for MUL and DIV. The RSes are what let the scheduler find ready instructions.
3. **FP register file (REGS).** When an instruction enters an RS, any operand whose value is already in REGS is copied into the RS at that moment.
4. **Execution units.** A ready instruction leaves its RS for its unit (ADD or MUL in the figures).
5. **Common data bus (CDB).** A unit's result is broadcast on the CDB back to REGS, so the register file stays current.
6. **CDB to the RSes.** The same broadcast also feeds every RS. Each RS has two bus inputs, one per operand, because an instruction has two inputs and a single value may be needed by either or both. One broadcast can latch into several RSes in the same cycle, so dependents get their operands and dispatch as early as possible.
7. **Loads and stores.** A memory instruction goes to the address generation unit (ADDR), then into the load buffer (LB) or store buffer (SB), then to memory (MEM). The LB holds the address; the SB holds both the address and the data to write.
8. **Memory results.** Data returned by MEM is broadcast on the CDB to its target register in REGS.
9. **CDB to the SB.** Broadcasts also feed the SB, so a store waiting for its data picks it up and writes MEM once the value exists.

A compact view of the picture:

```
Fetch -> IQ --issue--> RS (ADD) --dispatch--> ADD --+
              |        RS (MUL) --dispatch--> MUL --+
              |                                     |
              +-issue-> ADDR -> LB / SB -> MEM -----+
                                                    |
        CDB (write result) <------------------------+
        CDB feeds: REGS, every RS operand slot, SB
```

Note: one source says the original Tomasulo "did not handle loads and stores this way". The other two place the ADDR unit and the load and store buffers inside Tomasulo's datapath, and they are right: the original had load and store buffers. What it did not do was reorder memory operations.

Note: one source says the LB "provides only the requested data". The LB is where a load's address waits; the data comes back from MEM over the CDB.

### Caveat: memory operations stay in order

Arithmetic instructions in Tomasulo execute out of order. Loads and stores do not: they go through the buffers in program order. Modern processors do reorder loads and stores; how they detect memory dependencies comes later, and the in-order rule is covered with load and store dependencies in this lesson.

### The three stages

The last figure labels the parts of the datapath with the names used for the rest of the lesson:

| Stage | What happens |
|---|---|
| Issue | The next instruction moves from the IQ to an RS (arithmetic) or to ADDR (load or store) |
| Dispatch | An instruction whose operands are ready moves from its RS to an execution unit |
| Write result (broadcast) | The finished result goes on the CDB to REGS and to the waiting RSes |

An instruction is considered complete when it writes its result.

Issue relies on a table that maps each register to the RS that will produce it. The sources call it the register allocation table (RAT); one also gives the more common name, register alias table. Both refer to the same structure. Its use in issue is the subject of the next section.

## Issue

Issue is the first step of Tomasulo's algorithm: it moves one instruction from the IQ into an RS. It does five things, in order.

1. Take the next instruction from the IQ in program order. Order matters here because register renaming only works if each instruction sees the renames made by the instructions before it.
2. Find where each input comes from. The RAT has one entry per register. A blank entry means the value is in REGS and can be read now. An entry holding an RS name means the value is still being produced by the instruction in that RS, and the new instruction must wait for it.
3. Get a free RS of the right type: an adder RS for add and subtract, a multiplier RS for multiply and divide. If every RS of that type is busy, nothing issues this cycle. Issue stalls, and since it is in order, the instructions behind it stall too.
4. Put the instruction in that RS. Inputs that are ready go in as values; inputs that are pending go in as the name of the producing RS.
5. Tag the destination register: write this RS's name into the destination's RAT entry, so later instructions that read the register wait on this RS instead of reading REGS.

Tomasulo's algorithm issues at most one instruction per cycle.

### Worked example

The IQ holds four instructions in program order. The RAT starts blank, so every register is read from REGS. The adder has RS1, RS2 and RS3; the multiplier has RS4 and RS5. Instructions are written compactly, so `F2 = F4 + F1` stands for `ADD F2, F4, F1`.

| Instr | Operation | Inputs found via RAT | RS used | RAT update |
|---|---|---|---|---|
| I1 | `F2 = F4 + F1` | F4 and F1 blank: both values read from REGS | RS1 (adder) | F2 = RS1 |
| I2 | `F1 = F2 / F3` | F2 waits on RS1; F3 from REGS | RS4 (multiplier) | F1 = RS4 |
| I3 | `F4 = F1 - F2` | F1 waits on RS4; F2 waits on RS1 | RS2 (adder) | F4 = RS2 |
| I4 | `F1 = F2 + F3` | F2 waits on RS1; F3 from REGS | RS3 (adder) | F1 = RS3 (overwrites RS4) |

Each issued instruction leaves the IQ and the rest move up. There were enough free RSes that no instruction had to wait.

I4 is the interesting one. I2 and I4 both write F1, so the RAT entry for F1 goes from RS4 to RS3. The newer producer wins: any instruction issued after I4 that reads F1 should get I4's result, not I2's. I3 already recorded "wait on RS4" in its own RS, so it still gets I2's value. That is renaming doing its job; the WAW and WAR hazards on F1 disappear without anyone stalling.

After the four issues the state is:

| RS | Unit | Op | Operand 1 | Operand 2 |
|---|---|---|---|---|
| RS1 | adder | + | value of F4 | value of F1 |
| RS2 | adder | - | wait RS4 | wait RS1 |
| RS3 | adder | + | wait RS1 | value of F3 |
| RS4 | multiplier | / | wait RS1 | value of F3 |
| RS5 | multiplier | free | | |

RAT: F1 = RS3, F2 = RS1, F4 = RS2, F3 blank.

If RS3 did not exist, the adder's RSes would be full after I3. I4 would stay in the IQ until I1 or I3 finished and freed its RS.

The example issues all four instructions back to back and ignores execution. In hardware each issue takes a cycle, so by the time I4 issues, earlier instructions may already have produced results, and some of these "wait" entries would instead be values.

Note: one source states this more strongly, as if the dependent instructions will already have executed by the time the next instruction leaves the IQ. That is not guaranteed: each one still waits on its producers, which may take several cycles.

Note: one source says I4 reads F1 via RS4. I4's inputs are F2 and F3; F1 is its destination. F2 comes from RS1 and F3 from REGS.

Note: the same source writes I1 as `F2 = F4 + R1` in one place. R1 is a typo for F1; these are all floating-point registers. It also calls the IQ the "issue queue" in the example; it is the same structure as the instruction queue.

### Quiz

**Quiz:** Two instructions are already in RSes: the one in RS1 produces F2, and the one in RS4 produces F1, so the RAT has F1 = RS4 and F2 = RS1. RS5 is the only free multiplier RS. The next two IQ instructions are I1 `F4 = F1 / F2` and I2 `F4 = F3 × F4`. Issue them, or say why one cannot issue. Ignore any execution of instructions already in RSes.

**Answer:** I1 issues to RS5, with F1 waiting on RS4 and F2 waiting on RS1, and the RAT entry for F4 becomes RS5. I2 cannot issue: it needs a multiplier RS, and RS4 and RS5 are both busy. Issue stalls until a multiplier RS frees up. (The source's quiz text says "register stations"; it means reservation stations.)

## Dispatch and choosing among ready instructions

Dispatch moves an instruction from its RS to an execution unit, such as the adder (ADD) or the multiplier (MUL). An instruction can dispatch only once the RS holds actual values for both operands, not tags naming the RS that will produce them.

### Capture and dispatch

Each cycle, the dispatch logic does two things at once. It latches (captures) any result on the broadcast bus into the operands waiting for it, and it decides which RS entries have both operands and can go to a unit. Whether an entry that captures its last operand this cycle can also be picked this cycle depends on the design (see the worked example). A finished instruction broadcasts its result tagged with its own RS number. Every waiting operand that holds that tag takes the value; each instruction that now has all its operands becomes ready, and in turn dispatches, executes and broadcasts. Values flow through the RSes in data-dependency order, not program order.

Worked example. At the start of the cycle nothing is ready to dispatch. The instruction in RS1 has finished executing and broadcasts the value -0.29 with tag RS1; RS1 itself is now free for a new instruction. Three entries were waiting on RS1:

| RS | unit | waiting on before the broadcast | after capturing -0.29 | dispatches? |
|---|---|---|---|---|
| RS2 | ADD | RS1 and RS4 | still waiting on RS4 | no |
| RS3 | ADD | RS1 only | both operands present | yes, to ADD |
| RS4 | MUL | RS1 only | both operands present | yes, to MUL |

RS3 and RS4 use different units, so both can go. This example assumes the processor lets an instruction dispatch in the same cycle it captures its last operand; most designs do not, and then RS3 and RS4 dispatch one cycle later (see the Review section). When they finish, they broadcast and the cycle repeats.

### More than one instruction ready

A different configuration, with the same broadcast (-0.29 with tag RS1), ends differently: here RS2's other operand is already present, so the capture makes RS2 ready as well. After the capture, RS4 is the only candidate for MUL, so it dispatches without contest. RS2 and RS3 are both ready for ADD, and the ADD unit accepts one instruction per cycle. Something has to choose.

The ideal choice is the instruction whose completion lets future instructions start soonest. That requires knowing the future. Hardware can look at the current instruction and perhaps one or two more in the IQ, and most of what is queued still has unresolved dependencies. So designs use a heuristic:

| policy | rule | cost to build | performance |
|---|---|---|---|
| oldest first | pick the entry that has sat in the RS longest | easy | medium: between random and most dependencies first; the practical default |
| most dependencies first | pick the entry with the most dependent instructions waiting on it | hard: must search all RSes to count dependents, which costs power | best in principle |
| random | pick any ready entry, for example the lowest-numbered RS | easy | the weakest; every entry still dispatches eventually |

All three are correct. The RAT and the tags already guarantee that each instruction gets the right operand values whatever order the ready ones go in. The choice affects only speed.

Oldest first is the common choice and a reasonable compromise. The oldest instruction is a likely candidate for what others are blocked on. If it keeps losing to younger instructions, the pool of ready work shrinks as more and more instructions end up waiting on it. Oldest first trades some of the unblocking benefit of most-dependencies-first for not having to search, and it is fair: no instruction is starved.

By performance, most dependencies first is best, random is worst, and oldest first is the compromise: it is cheap to build and fair, because the longest-waiting entry goes first. All three are correct; only performance differs.

### Dispatch quiz

**Quiz:** The RSes are shown just before a dispatch. RS3, an ADD instruction, already has both operand values. Why has it not dispatched yet? Select all that apply.

1. RS3 was issued in the previous cycle.
2. Another instruction was dispatched to the ADD unit.
3. RS2 is older than RS3 (earlier in program order), so RS3 must wait for RS2.

**Answer:** 1 and 2.

- Option 1 applies. If RS3 entered its RS last cycle, the selection of instructions for that cycle had already been made, so it could not be picked then.
- Option 2 applies. If, say, RS1 went to the ADD unit last cycle, the unit was busy, since it takes one instruction per cycle.
- Option 3 does not apply. Tomasulo's algorithm dispatches an instruction as soon as its operands are ready, regardless of age. Holding RS3 back for an older instruction would turn it into an in-order processor, which is the thing the algorithm exists to avoid. Oldest first only breaks ties among instructions that are already ready; it never makes a ready instruction wait for one that is not.

Note: one source writes "R3" in this answer where it means RS3.

## Write result (broadcast)

Write result, also called broadcast, is the last of the three steps in Tomasulo's algorithm, after issue and dispatch. When an execution unit finishes, it sends its result to everything that might want it: the RSes, the register file, and the RAT.

### The four steps

1. **Tag and send.** The unit attaches the tag of the RS that held the instruction to the result and puts the pair on the CDB, the broadcast bus from the big picture.
2. **Write the register file.** The register to update is the one whose RAT entry holds that tag. The bus therefore carries only the RS tag, not a destination register name: the RAT already records which register is waiting on that RS.
3. **Clear the RAT entry.** The matching RAT entry is emptied, so the register now maps to the register file again. Later instructions that read it get the value straight from the file.
4. **Free the RS.** The RS entry that held the instruction is released for the next instruction coming out of the IQ.

At the same time, any RS operand still waiting on that tag latches the value off the bus. That capture side is what lets dependents become ready to dispatch, and it is covered with dispatch in the previous section.

### Worked example

Toward the end of a cycle, the ADD unit finishes the instruction from RS1, whose destination is F2, and the result is -0.29. Before the broadcast, the RAT entry for F2 holds RS1.

| Step | Structure | Before | After |
|---|---|---|---|
| 1 | Bus | idle | (RS1, -0.29) |
| 2 | Register file F2 | old value | -0.29 |
| 3 | RAT F2 | RS1 | empty (read F2 from the register file) |
| 4 | RS1 | busy with the ADD | free |

The walk-through is simple because the tag matches: RAT entry F2 names RS1, so the register file write goes to F2. When the tag matches no RAT entry, the register file and RAT are left alone; that case, and what happens when two units finish in the same cycle, are the subject of the next section.

The lecture slides show this as the same Tomasulo block diagram used throughout, with the bus lines from the ADD unit highlighted as they reach the RS entries, the register file and the RAT, followed by frames showing F2 updated, the RAT entry for F2 blanked, and RS1 emptied.

### Hardware caveats

- An "empty" RAT entry and a "freed" RS are drawn as erased boxes on the slides. Real hardware flips a valid bit or uses an equivalent flag rather than wiping the entry.
- One of the source notes calls RS1 a "register station" and later a "reservation table". Both mean reservation station.

## More than one broadcast, and stale results

The write-result section described a single write result: one execution unit puts its RS tag and value on the bus, and the RSes, the register file and the RAT react. Two cases remain: two units that want the bus in the same cycle, and a broadcast whose tag no RAT entry holds any more.

### Two units finish in the same cycle

The figure for this case shows the ADD unit and the MUL unit both completing in one cycle, with one shared broadcast bus between them. Only one tag and value can travel on that bus per cycle, so something has to give. There are two hardware answers.

**Option 1: one bus per execution unit.** Both results go out in the same cycle. The cost sits in the RSes. Every operand slot of every RS entry compares its waiting tag against each bus, so with two buses each operand needs two tag comparators instead of one, and each operand also needs a way to select which bus to latch the value from. The register file and RAT need a second write path as well. With k buses the comparator count is k per operand: it grows linearly with the number of buses.

Note: one source says the number of "structural dependencies" doubles for each added bus. Counting the comparators gives 1, 2, 3, ... per operand for 1, 2, 3, ... buses, which is linear growth, so "doubles for each bus" is wrong past the second bus. Going from one bus to two does double the comparators, which is probably where the phrase came from.

**Option 2: one bus, with a priority order between units.** This is the more common choice. When two units finish together, the higher-priority unit broadcasts this cycle and the other waits a cycle. A usual heuristic gives priority to the slower unit, for example MUL (or MUL/DIV) over ADD when multiplication takes more cycles. The reasoning: the instruction in the slower unit was dispatched earlier and has been in flight longer, so it is more likely that other instructions sitting in RSes are already waiting on its result. Letting it go first unblocks those dependents sooner. The figure for this option shows the two units competing for the bus with the slower one winning.

A finer policy would carry each instruction's age along with it and let the oldest result broadcast first. This is more accurate than "slower unit first", but it needs extra hardware to track and compare ages, and in practice it adds little over the simple heuristic.

Note: one source justifies slower-unit priority by saying the faster units are waiting on the slower unit's values. Execution units do not wait on each other; instructions in the RSes wait on results. The lecture's reason is the one above: the slower unit's instruction has been executing longest and is the likeliest to have dependents already waiting.

### Broadcast of a "stale" result

The second case starts with the MUL/DIV unit about to broadcast tag RS4 with value -0.11, while no RAT entry holds RS4. The state looks like this:

| Structure | Contents |
|---|---|
| MUL/DIV unit | finishing the instruction from RS4, result -0.11 |
| RAT entry F4 | RS2 |
| RS2 (ADD) | one operand still waiting on tag RS4 |
| any RAT entry holding RS4 | none |

This comes from renaming. It is a separate example from the lecture, not the four instructions from the Issue section, although it reuses the RS names:

```
DIV F4, ...      # issued to RS4; RAT F4 = RS4
ADD F4, F4, ...  # issued to RS2; reads F4, so its operand is tag RS4; RAT F4 = RS2
...              # later readers of F4 must see the ADD result
```

When DIV issued, the RAT pointed F4 at RS4. When ADD issued, it read F4 (getting tag RS4 as its operand) and then wrote its own tag into F4, so the RAT now says F4 comes from RS2. The DIV result is still needed, by ADD, but it is no longer the value F4 should end up holding.

On the broadcast, the RSes behave as usual. Every waiting operand compares its tag against RS4, and RS2's operand captures -0.11. That is the only consumer in this example, and once it has the value nobody else needs it.

The RAT and the register file are left alone. Writing -0.11 into F4 would be wrong: later instructions that read F4 must get the ADD result, and the RAT already sends them to RS2 for it. Clearing a RAT entry is also pointless, since none holds RS4.

The rule: on a broadcast, update the register file and clear the RAT entry only if some RAT entry holds the broadcast tag. If none does, the result is "stale" only in the sense that it has no register destination. Every instruction that depended on it is already sitting in an RS with that tag, so it receives the value from the bus, and every instruction issued later is routed to the newer producer by the RAT. Keep this rule in mind when updating state by hand in the quizzes and the long example.

## Review: issue, capture, dispatch, write result

With every step of Tomasulo's algorithm covered, the lecture puts them back together in one picture and asks which steps can share a cycle.

### The hardware

The review figure shows the full datapath with five parts:

- the IQ, holding fetched instructions in program order;
- the RAT, which maps each architectural register either to the register file or to the RS that will produce its value;
- REGS;
- the RSes, where instructions wait for operands;
- the execution units, for example an adder (ADD).

Each of the four per-instruction operations is drawn in its own colour:

| Operation | Colour in figure | Path in the datapath |
|---|---|---|
| Issue | blue | IQ to a free RS, with a RAT lookup for each operand |
| Capture | green | broadcast bus into a waiting RS operand slot |
| Dispatch | purple | RS to the execution unit |
| Write result (broadcast) | red | execution unit onto the bus, to the RSes, REGS and RAT |

### The four operations

1. **Issue.** The next instruction in program order leaves the IQ for a free RS of the right type. For each source operand, the RAT says whether the value is in REGS (copy it now) or still being produced by some RS (record that RS's name). The RAT entry for the destination register is then set to this instruction's RS. The instruction now waits for any missing operands.
2. **Capture.** While it waits, the RS watches the broadcast bus. When a result appears tagged with the RS name it is waiting for, it latches the value into that operand slot.
3. **Dispatch.** Once the last missing operand has been captured, the instruction is sent to an execution unit.
4. **Write result**, also called broadcast. When execution finishes, the result goes on the bus with its RS tag. Waiting RSes capture it. If the RAT entry for the destination register still names this RS at the start of the cycle, REGS is written and that RAT entry is cleared, so later instructions read the value straight from REGS instead of waiting on an RS.

For one instruction these happen strictly in this order. For the processor as a whole they all happen every cycle: in a given cycle one instruction is issuing, another capturing, another dispatching and another broadcasting. The broadcast of one instruction is exactly what feeds the capture of later ones. Because all four operations happen in every cycle, the questions below arise about which of them can act on the same instruction or the same table entry in one cycle.

### What can share a cycle

A second review slide poses these three questions.

**Issue and dispatch of the same instruction in one cycle.** Typically no. During issue the RS entry is still being written, so the dispatch logic, which inspects RS contents, sees that entry as empty for the rest of the cycle. The instruction becomes a dispatch candidate the following cycle, even if all its operands were already in REGS at issue. A processor can be designed to allow it.

Note: two sources answer a flat "no"; the third answers "typically no, but a design can allow it". The quizzes later in the lesson state the rule for each problem.

**Capture of the last operand and dispatch in one cycle.** Typically no. Capture is the moment the RS flips its status from "operands missing" to "operands available", and the dispatch logic only sees the new status in the next cycle. All three sources add that it can be done with additional hardware.

**Issue and write result updating the same RAT entry in one cycle.** Yes. This happens when the issuing instruction and the broadcasting instruction have the same destination register. The broadcaster wants to clear the entry so it points to REGS; the issuer wants to set it to its own RS. The issuer must win. It is later in program order, and every instruction that reads this RAT entry afterwards issues later still, so it needs the newest producer, which is the issuing instruction. There is no ambiguity: the hardware simply lets the issue write take precedence. The broadcast still writes REGS and still feeds the waiting RSes; it only loses the RAT update.

## One-cycle quizzes and the program-order quiz

The three one-cycle quizzes share one starting state and ask what a single clock cycle of Tomasulo's algorithm changes. The point is that issue, capture, dispatch and write result all happen in the same cycle for different instructions, and the effects have to be reconciled when two of them touch the same field.

### Hardware rules for the quizzes

The processor in these quizzes allows some same-cycle combinations and forbids one:

| Combination in one cycle | Allowed? |
|---|---|
| Issue and dispatch of the same instruction | No |
| Capture of the last operand and dispatch | Yes |
| Issue and broadcast both updating the RAT | Yes (the issue's write wins) |

These are per-problem settings. The Review section explains why real designs usually forbid capture plus dispatch; this quiz simply allows it.

### Starting state

The figure shows the state at the start of the cycle in blue, and the updates resolved during the cycle in purple. The start state is:

| Structure | Contents |
|---|---|
| IQ, head | `F1 = F0 + F1` |
| Arithmetic logic unit (ALU) | Broadcasting result tagged RS0, value 4.4 |
| RAT | F0 = RS0, F1 = RS1 |
| RSes | RS0 busy (its instruction is the one broadcasting), RS1 busy and waiting on RS0 for an operand, RS2 free |
| REGS | F0 and F1 hold older values |

Two events happen in this cycle: the IQ head issues, and RS0's result is broadcast. They can be analyzed in either order, as long as conflicting writes to the same field are resolved at the end.

### Part 1: RAT and REGS

**Quiz:** What do the RAT and REGS entries for F0 and F1 hold at the end of the cycle?

**Answer:** The issue reads the RAT for F0 (RS0) and F1 (RS1), puts `F1 = F0 + F1` into the free RS2, and sets the RAT entry for F1 to RS2. It does not touch REGS. The broadcast of RS0 = 4.4 writes 4.4 into REGS F0 and clears the RAT entry for F0, so later instructions read F0 from REGS. REGS F1 is unchanged, since neither event writes it. End state: RAT F0 empty (use REGS), RAT F1 = RS2; REGS F0 = 4.4, REGS F1 as before.

### Part 2: reservation station contents

**Quiz:** At the end of the same cycle, are RS0 and RS1 still busy, and is RS2 used?

**Answer:**
- RS2 becomes occupied by `F1 = F0 + F1`, with its operands named RS0 (for F0) and RS1 (for F1), as read from the RAT during issue.
- RS0 is freed, because its instruction is writing its result this cycle.
- RS1 stays busy. It captures 4.4 from the broadcast for its RS0 operand.
- RS2 also captures 4.4 for its RS0 operand in this same cycle. It has to: once RS0 is freed, the tag RS0 no longer refers to this result, and a later broadcast with that tag would belong to a different instruction. RS2's other operand still waits on RS1, which has not executed yet.

Note: one source writes "RS0 entry for RS1 is still pending"; from context it means RS2's operand that comes from RS1. The same source's internal cross-references to its quiz sections are off by one.

Note: another source says the entry is "freed from the reservation station upon dispatch". RS0 is freed because it is broadcasting its result; in this lesson an RS is released at write result, not at dispatch.

### Part 3: which instruction dispatches

**Quiz:** Which instruction, if any, dispatches to the ALU in this cycle? "None" is allowed.

**Answer:** RS1. It captures its last missing operand (4.4) this cycle, and the rules allow capture plus dispatch. RS0 is not a candidate, since it already executed and is now broadcasting. RS2 is not eligible because it was issued this cycle and issue plus dispatch is forbidden, regardless of whether its operands were ready.

Only one instruction is ready here, so there is no choice to make. With more than one ready instruction and a single ALU, the scheduler would need a selection policy such as oldest first (see the Dispatch section).

### Program-order quiz

**Quiz:** Which of these statements about Tomasulo's algorithm are not true? Select all that apply.
1. It issues instructions in program order.
2. It dispatches instructions in program order.
3. It writes results in program order.

**Answer:** Statements 2 and 3 are not true. Instructions dispatch when their operands are ready, which is the whole point of out-of-order execution, and results are written in the order they are produced. Statement 1 is true: the IQ hands instructions to issue in program order, and renaming through the RAT depends on that order.

## Load and store dependencies

Register renaming removes false dependencies through registers, and reservation stations make instructions wait for their true dependencies. Memory can carry dependencies too. This lesson assumes loads and stores are the only instructions that create dependencies through memory, so the cases below are loads and stores (written as load word, LW, and store word, SW) to the same address.

### The three memory dependencies

They mirror the register cases. Each one is defined by program order: the first instruction comes earlier in the program than the second.

| Dependency | Program order, same address | What goes wrong if the two are reordered |
|---|---|---|
| RAW, true | SW, then LW | The LW runs first and misses the value the SW was meant to give it. |
| WAR, false | LW, then SW | The SW runs first and the LW reads the new value written by the later SW, instead of the old value it should have read. |
| WAW, false | SW, then SW | The later SW finishes first, then the earlier SW overwrites it, leaving the older, stale value in memory. |

The lecture slide shows these three SW/LW pairs side by side, with the two ways of resolving them listed below.

Note: one source describes the WAR case as the load reading "a stale value". That is backwards. Without reordering, the load reads the old value, which is correct. The hazard is that the load sees the store's newer value too early.

The RAW case is a true dependency: the load needs the stored value, and no renaming trick removes that. The WAR and WAW cases are name conflicts over a memory location, the memory analogue of register WAR and WAW.

### How Tomasulo handles them

There are two options, and Tomasulo's algorithm takes the simpler one.

1. **Keep loads and stores in program order.** Loads and stores are not reordered among themselves. In Tomasulo's datapath they pass through the load and store buffers in program order. One source calls this a first-in, first-out load/store queue (LSQ), a structure covered in Lesson 9. A load whose address and operands are ready still waits if an earlier store is pending, even when that store is itself stalled waiting for a value. This is the choice in Tomasulo's algorithm.
2. **Detect the dependencies and reorder.** The hardware works out which loads and stores share an address and lets independent ones run out of order, like any other instruction. This is harder than for registers, because a register name is known at decode while a memory address is known only after it is computed. Tomasulo chose not to do it. Modern processors do it, and the course returns to it later.

The in-order rule costs performance whenever a ready load sits behind an unrelated store. It is correct for all three cases at once, which is the point.

## Long example: setup and cycles 1 to 6

This is a multi-cycle Tomasulo problem in the shape exam questions take. One source gives it only as lecture videos; the walkthrough below follows the written notes. The source shows the state after each step as a figure (a blank starting state, then one snapshot per cycle, two each for cycles 4 and 6, issue and then write result); the tables here carry the same content.

### Setup

| Unit | Latency (cycles) |
|---|---|
| Load (L) | 2 |
| ADD (also SUB) | 2 |
| MUL | 10 |
| DIV | 40 |

Initial REGS: R2 = 100, R3 = 200, F4 = 2.5.

The six instructions wait in the IQ in program order.

| Label | Instruction |
|---|---|
| I1 | `L.D F6, 34(R2)` |
| I2 | `L.D F2, 45(R3)` |
| I3 | `MUL.D F0, F2, F4` |
| I4 | `SUB.D F8, F2, F6` |
| I5 | `DIV.D F10, F0, F6` |
| I6 | `ADD.D F6, F8, F2` |

The timing table records, for each instruction, the cycle of issue, of execute (dispatch) and of write result. The RAT starts empty for F0, F2, F4, F6, F8 and F10; an empty entry means "read the value from REGS". The RSes are LD1 and LD2 (loads), AD1 to AD3 (add and subtract) and ML1 and ML2 (multiply and divide). Each RS row has a busy flag, the operation, operand values Vj and Vk, the tags Qj and Qk of the RSes producing missing operands, and a dispatched flag.

Rules this example uses:

- The load unit is not pipelined; the add unit is. LD2 cannot start while LD1 is executing; a pipelined unit would allow it. The example never has two multiplies or divides executing at once, so whether the multiply unit is pipelined does not matter.
- An instruction dispatched in cycle d on a unit of latency L broadcasts in cycle d + L (cycles are written C1, C2, ...). I1 dispatches in C2 and writes in C4; the window is written "C2 to C4", counting the write cycle. The unit takes its next dispatch in the cycle of that broadcast.
- An RS that captures an operand from a broadcast cannot dispatch in that same cycle.
- To apply these rules by hand, work each cycle in this order: dispatch first (using only the state at the start of the cycle), then issue, then broadcast. That way an instruction that issues or captures an operand this cycle is never considered for dispatch this cycle.
- A freed RS is shown as a blank row; hardware marks it with one valid bit (see the hardware caveats in the Write result section).

The source fills the busy column with the current cycle number (C1, C2, ...) and rewrites it every cycle instead of writing yes or no. Read any cycle number there as "busy".

### Cycles 1 to 6

| Cycle | Issue | Dispatch | Write result |
|---|---|---|---|
| C1 | I1 to LD1, address 100 + 34 = 134; RAT F6 = LD1 | none | none |
| C2 | I2 to LD2, address 200 + 45 = 245; RAT F2 = LD2 | I1 (LD1), executes C2 to C4 | none |
| C3 | I3 to ML1: Vk = 2.5 (F4 from REGS), Qj = LD2; RAT F0 = ML1 | none: LD2 waits for the load unit | none |
| C4 | I4 to AD1: Qj = LD2, Qk = LD1; RAT F8 = AD1 | I2 (LD2), executes C4 to C6 | I1 broadcasts 7.1 |
| C5 | I5 to ML2: Qj = ML1, Vk = 7.1 (F6 from REGS); RAT F10 = ML2 | none: LD2 still executing | none |
| C6 | I6 to AD2: Qj = AD1, Qk = LD2; RAT F6 = AD2 | none | I2 broadcasts -2.5 |

A load's address is computed by the address unit at issue, outside the ALUs, and stored in the load RS entry. A load has no pending register operand, so nothing waits on a broadcast. What delays it is the issue-plus-dispatch rule, a busy load unit, and an earlier store still pending (the in-order rule from the previous section).

The loaded values, 7.1 and -2.5, are the memory contents at addresses 134 and 245; the problem states them only as they appear on the bus.

In C4, the I1 broadcast tagged LD1 fills Vk of AD1 with 7.1, writes 7.1 into F6 in REGS, clears the RAT entry for F6 (it still held LD1) and frees LD1. That is why I5, issuing in C5, reads F6 directly from REGS as 7.1.

In C6, the I2 broadcast tagged LD2 reaches three waiting RSes. AD1 gets Vj = -2.5, AD2 gets Vk = -2.5, ML1 gets Vj = -2.5. REGS F2 becomes -2.5, the RAT entry for F2 is cleared, and LD2 is freed. (The source's C6 table still lists LD2 as busy after the broadcast; it is blank from C7.) AD1 and ML1 now hold both operands, but they captured them this cycle, so they dispatch in C7. That belongs to the next section.

State at the end of C6:

| RS | Op | Vj | Vk | Qj | Qk |
|---|---|---|---|---|---|
| AD1 | SUB.D (I4) | -2.5 | 7.1 | | |
| AD2 | ADD.D (I6) | | -2.5 | AD1 | |
| ML1 | MUL.D (I3) | -2.5 | 2.5 | | |
| ML2 | DIV.D (I5) | | 7.1 | ML1 | |

LD1, LD2 and AD3 are free. RAT: F0 = ML1, F6 = AD2, F8 = AD1, F10 = ML2; F2 and F4 read from REGS.

### Errors in the source text

Note: when it adds the destination register to the RAT (F6 in C1, then F2, F0, F8, F10, F6), the source calls it "the other operand" or "the remaining operand". It is the destination, not an operand.

Note: the C2 text says there is "nothing to dispatch", yet the same cycle's tables show I1 dispatching in C2.

Note: the C4 recap says "I1 is dispatched and written back". I1 dispatched in C2 and writes back in C4; the instruction that dispatches in C4 is I2.

Note: the C6 remark says the hardware cannot broadcast and dispatch in the same cycle. C4 contradicts that, since LD2 dispatched while LD1 broadcast. The rule applies only to an RS that captured an operand in that cycle's broadcast.

## Long example: cycles 7 to 58

This continues the six-instruction example from cycle 7. All instructions have issued by the end of cycle 6, so from here on only dispatch and write result happen.

Cycle 7 starts from the end-of-C6 state at the close of the previous section.

The source shows the full state (timing table, RS table with each station's dispatch window such as "Yes (C7-C17)", and RAT) after cycles 7, 9, 10, 12, 17, 18 and 58; the bullets below give the changes each of those snapshots records.

### Cycles 7 to 11

- **C7:** nothing left to issue. AD1 and ML1 captured their last operands in the C6 broadcast, so they are now free to dispatch, and both do: SUB on the add unit (C7 to C9) and MUL on the multiply unit (C7 to C17). Nothing broadcasts, because neither has finished.
- **C8:** no issue, dispatch or broadcast; both units are busy.
- **C9:** I4 finishes and broadcasts its tag AD1 with the value -2.5 - 7.1 = -9.6. AD2 was waiting on AD1, so it captures Vj = -9.6. AD1 is freed, the RAT entry for F8 is cleared, and REGS F8 becomes -9.6. Only one instruction broadcasts this cycle, so there is no bus conflict to resolve.
- **C10:** AD2 now has both operands and dispatches I6 on the add unit (C10 to C12). It captured in C9 and dispatches one cycle later, as the rule requires.
- **C11:** AD2 and ML1 keep executing; nothing else happens.

Note: the source's C7 text says the results are not broadcast "since nothing is currently executing". The opposite is true: both just-dispatched instructions are executing, and that is exactly why nothing broadcasts yet.

### Cycles 12 to 17

- **C12:** I6 broadcasts -9.6 + (-2.5) = -12.1 with tag AD2. No RS is waiting on AD2, so nothing captures it. The RAT still maps F6 to AD2, so the entry is cleared and REGS F6 changes from 7.1 to -12.1. AD2 is freed.
- **C13 to C16:** only ML1 executes.
- **C17:** I3 broadcasts -2.5 × 2.5 = -6.25 with tag ML1. ML2 captures Vj = -6.25. ML1 is freed, the RAT entry for F0 is cleared, and REGS F0 becomes -6.25.

The C12 write is the point of renaming. I5 reads F6, and I6 later overwrites F6. I5 took the value 7.1 at issue in C5, so I6's write of -12.1 does not disturb it. The WAR hazard on F6 never shows up.

### Cycles 18 to 58

- **C18:** ML2 has both operands and dispatches I5 (DIV) for 40 cycles, C18 to C58.
- **C19 to C57:** only ML2 executes.
- **C58:** I5 broadcasts its result with tag ML2. The RAT entry for F10 is cleared and the value goes to REGS F10. Every RS and every RAT entry is now empty, and the program is done.

The correct I5 result is F0 / F6 as seen by I5: -6.25 / 7.1 = -0.880 (to three places).

Note: the source gives 0.5165. That number is -6.25 / -12.1, which divides by the F6 value I6 wrote in C12 instead of the 7.1 that I5 captured at issue. Using the later F6 is the mistake that register renaming is there to prevent; I5 holds 7.1 in its Vk field.

### Final timing

| Instr. | Instruction | Issue | Execute (dispatch) | Write result |
|---|---|---|---|---|
| I1 | L.D F6,34(R2) | C1 | C2 | C4 |
| I2 | L.D F2,45(R3) | C2 | C4 | C6 |
| I3 | MUL.D F0,F2,F4 | C3 | C7 | C17 |
| I4 | SUB.D F8,F2,F6 | C4 | C7 | C9 |
| I5 | DIV.D F10,F0,F6 | C5 | C18 | C58 |
| I6 | ADD.D F6,F8,F2 | C6 | C10 | C12 |

Every row satisfies write = dispatch + latency: 2 + 2 = 4, 4 + 2 = 6, 7 + 10 = 17, 7 + 2 = 9, 18 + 40 = 58, 10 + 2 = 12. Results come back out of program order: I6 writes in C12, well before I3 (C17) and I5 (C58). Total run time is 58 cycles, of which the divide alone accounts for 40, and the divide could not start before C18 because it needed the multiply's result.

## Timing example

For exam questions on Tomasulo's algorithm, the timing of events usually matters more than the full contents of every RS: the cycle in which each instruction issues, starts executing (dispatches), and writes its result (broadcasts). This section redoes the long example in the two previous sections in that condensed form. The cycle numbers are the same; the bookkeeping is lighter.

### Setup

The processor and program are the ones from the long example. The figure for this example shows the same machine and the same six instructions. Execution latencies come from the long example's setup:

| Unit | Latency (cycles) | RS names |
|---|---|---|
| Load | 2 | LD1, LD2 |
| ADD / SUB | 2 | AD1, AD2, AD3 |
| MUL | 10 | ML1, ML2 |
| DIV | 40 | ML1, ML2 (shared with MUL) |

The table starts empty, one row per instruction, with columns Issue, Execute, Write Result and Comment (labelled "Depends on" in the finished table below), for the six instructions I1 to I6 of the long example.

### The two rules the table follows

The finished table obeys two simple rules, which make it fast to fill in:

- Write result = execute start + latency. A load starting in C2 writes in C4; a MUL starting in C7 writes in C17.
- An instruction waiting on an operand starts executing the cycle after the producer writes it. Its execute start is one cycle after the latest write among the producers it waits on, and never before the cycle after its own issue, and never while its unit is still busy with an earlier instruction (the load unit here is not pipelined, which is why I2 starts in C4). Examples: C6 to C7, C9 to C10, C17 to C18.

One instruction issues per cycle in program order, so I1 to I6 issue in C1 to C6, provided an RS of the right kind is free. In this example one always is.

### Filling in the rows

1. I1 issues in C1 into a load RS. Its base register R2 is already in the register file, so it executes in C2. Latency 2 gives a write result in C4 (2 + 2).
2. I2 issues in C2. The loads cannot overlap: I1 holds the load unit for C2 and C3, so I2 starts in C4 and writes in C6 (4 + 2).
3. I3 issues in C3 into ML1. It needs F2 from I2, written in C6, so it executes in C7. MUL takes 10 cycles: write result C17 (7 + 10). F4 is already in the register file.
4. I4 issues in C4 into AD1. It needs F6 from I1 (written C4) and F2 from I2 (written C6). The later one decides: execute C7, write result C9 (7 + 2).
5. I5 issues in C5 into ML2. It needs F0 from I3 (written C17) and F6 from I1; F6 was written in C4, so I5 reads it from the register file at issue. Execute C18, and DIV takes 40 cycles: write result C58 (18 + 40).
6. I6 issues in C6 into AD2. It needs F8 from I4 (written C9) and F2 from I2 (written C6). Execute C10, write result C12 (10 + 2).

I3 and I4 both start executing in C7. That is not a conflict, because they go to different units (MUL and ADD).

### The finished table

| Label | Instruction | Issue | Execute | Write result | Depends on |
|---|---|---|---|---|---|
| I1 | `L.D F6, 34(R2)` | C1 | C2 | C4 | none |
| I2 | `L.D F2, 45(R3)` | C2 | C4 | C6 | load unit busy with I1 |
| I3 | `MUL.D F0, F2, F4` | C3 | C7 | C17 | F2 (I2) |
| I4 | `SUB.D F8, F2, F6` | C4 | C7 | C9 | F2 (I2), F6 (I1) |
| I5 | `DIV.D F10, F0, F6` | C5 | C18 | C58 | F0 (I3); F6 (I1) already in registers at issue |
| I6 | `ADD.D F6, F8, F2` | C6 | C10 | C12 | F8 (I4), F2 (I2) |

This is the same table that ends the second half of the long example.

### Sanity check

Treat every value as tentative until the Write Result column has been checked for collisions. With one broadcast bus, two instructions cannot broadcast in the same cycle. Here the writes fall in C4, C6, C9, C12, C17 and C58, all distinct, so the tentative values stand. Had two writes landed in the same cycle, one of them would be postponed (the section on more than one broadcast covers which one wins), and every instruction waiting on the delayed result would shift later too. The table would have to be recomputed from that point.

Note: the source's Comment column lists only one dependency for I4, I5 and I6, while its prose gives two for each. Both are real dependencies, and the table above lists both; for I5 the F6 value is already in the register file when I5 issues, so only F0 is outstanding. In all three cases the column names the producer that writes last, which is the one that sets the execute cycle, so the numbers are unaffected.

## Timing quizzes

The lesson's last problem is a two-part timing quiz: given a small Tomasulo machine and a six-instruction program, fill in the cycle in which each instruction issues, executes (dispatches) and writes its result. The source has three figures: the first shows the machine, the program and an empty Issue/Execute/Write result table; the second is the Part 1 answer table for I1 to I4; the third is the completed table for I1 to I6. The Part 1 prompt gives the issue cycles of I1 to I4 as a starting point.

### The machine

| Operation | Latency | RSes |
|---|---|---|
| Load (LD) | 1 cycle | 1 |
| Add (ADD) | 1 cycle | 2 |
| Multiply (MUL) | 5 cycles | 2 |

Three restrictions apply:

- An instruction cannot issue and dispatch in the same cycle.
- An instruction cannot capture an operand from a broadcast and dispatch in the same cycle.
- An RS freed in a cycle cannot be given to a new instruction in that same cycle; it becomes available for issue in the next cycle.

The RS is freed when its instruction writes its result, not when it dispatches. The "Execute" column holds the dispatch cycle; a unit with latency L that dispatches in cycle d writes in cycle d + L.

### The program

```
I1: LD  F6, 0(R2)
I2: MUL F2, F0, F1
I3: ADD F6, F2, F6
I4: ADD F6, F2, F6
I5: ADD F1, F1, F1
I6: ADD F1, F3, F4
```

Note: one source writes the second operand of I2 as R1. It is F1: the lecture reads I2's operands as F0 and F1, and every other register in the program is floating-point. The timing is the same either way.

### Part 1: I1 to I4

**Quiz:** The issue cycles are given: I1 in C1, I2 in C2, I3 in C3, I4 in C4. Find the execute and write-result cycles of I1 to I4.

**Answer:**

| Instruction | Issue | Execute | Write result |
|---|---|---|---|
| I1 LD F6, 0(R2) | C1 | C2 | C3 |
| I2 MUL F2, F0, F1 | C2 | C3 | C8 |
| I3 ADD F6, F2, F6 | C3 | C9 | C10 |
| I4 ADD F6, F2, F6 | C4 | C11 | C12 |

Step by step:

- I1 has no pending inputs. It cannot dispatch in its issue cycle C1, so it dispatches in C2 and writes in 2 + 1 = C3.
- I2 has no pending inputs. Issue C2, dispatch C3, write 3 + 5 = C8.
- I3 needs F2 from I2 and F6 from I1. F6 arrives in C3, F2 in C8; the later one decides. I3 captures F2 in C8, cannot dispatch in the capture cycle, so it dispatches in C9 and writes in 9 + 1 = C10.
- I4 needs F2 from I2 (C8) and F6 from I3 (C10). The RAT renamed F6 to I3's RS when I3 issued, so I4 waits for I3, not I1. It captures in C10, dispatches in C11, writes in C12. The adder is free in C11 because I3 used it only in C9.

Note: one source's prose says I2's result "can occur in cycle C3"; that is the dispatch cycle, and the write is C8 as its own table shows. The same prose gives I4's issue as C3 and calls its C11 dispatch "for I3"; both are copy slips from the I3 paragraph (I4 issues in C4).

### Part 2: I5 and I6

**Quiz:** With I1 to I4 as above, find the issue, execute and write-result cycles of I5 and I6.

**Answer:**

| Instruction | Issue | Execute | Write result |
|---|---|---|---|
| I5 ADD F1, F1, F1 | C11 | C12 | C13 |
| I6 ADD F1, F3, F4 | C13 | C14 | C15 |

Step by step:

- I5 wants to issue in C5, but both ADD RSes are held by I3 and I4, which are waiting for operands. Issue is in program order, so nothing behind I5 issues either.
- I3 frees its RS when it writes in C10. The RS can be reused only from the next cycle, so I5 issues in C11.
- I5 reads only F1, which no earlier instruction writes, so its operands are ready at issue. It cannot dispatch in its issue cycle, so it dispatches in C12 (the adder is free, since I4 used it in C11) and writes in 12 + 1 = C13.
- I6 is next. In C12 the ADD RSes are held by I4 and I5. I4 frees its RS when it writes in C12, so I6 issues in C13, dispatches in C14 and writes in C15.

I6 has a WAW dependency on I5: both write F1. Renaming removes it. In C13, I5's broadcast clears the RAT entry for F1 while I6's issue writes it; the issue goes last, so F1 ends up pointing to I6's RS, which is correct. F6 has the same kind of WAW chain (I1, I3, I4). In C3, I1's broadcast and I3's issue both touch the RAT entry for F6, and the issue again goes last. When I3 writes in C10, the entry already names I4's RS, so I3's broadcast leaves both the entry and register F6 alone.

Note: one source says I5 "cannot dispatch until cycle 11" because I3 and I4 hold the RSes. RS occupancy delays issue, not dispatch; by the table, C11 is I5's issue cycle and C12 its dispatch. The other source's Part 2 prose also says I3 and I4 are "executing" in C5 (they are waiting for operands) and ties RS reuse to dispatch (the timing frees the RS at write result).

## Additional resources (stall conditions, pseudocode, worksheet) and lesson outro

One set of notes closes the lesson with three study aids attributed to Nolan, a course teaching assistant: a list of what can stall an instruction, a pseudocode summary of Tomasulo's algorithm, and a worksheet of the settings to pin down before solving a scheduling problem. They are collected here, after the timing quizzes.

All three mention the reorder buffer (ROB) and a commit stage. The original Tomasulo algorithm covered in this lesson has neither; both belong to a later lesson. When working the problems in this lesson, ignore the ROB and commit lines.

### What can stop an instruction from moving forward

| Stage | Conditions that block progress |
|---|---|
| Issue | Instructions issue in program order; only a fixed number may issue per cycle; a free RS of the right type must exist; a free ROB entry must exist (later lesson) |
| Dispatch | The RS must hold actual values for every operand, not tags; an ALU or other processing unit must be free; only a fixed number of instructions may dispatch from each RS per cycle |
| Execution | Nothing blocks it once dispatched |
| Broadcast | Only a fixed number of results may be broadcast per cycle |
| Commit (later lesson) | Instructions commit in program order; only a fixed number may commit per cycle |

### Pseudocode

The summary is three loops, run every cycle:

```
Issue: while there is an instruction to issue
    if an empty RS entry of the right type exists
        write the opcode into the RS entry
        for each source operand
            if the RAT holds an RS number for it
                write that RS number into the RS as the operand
            else
                write the register value into the RS as the operand
        write this RS number into the RAT entry of the destination register
        remove the instruction from the IQ

Dispatch: for each RS
    if it holds actual values for all operands
        and the matching ALU or processing unit is free
            dispatch the instruction with its operands and RS number

Completion: for each ALU
    if its instruction is complete
        if the destination's RAT entry still holds this RS number
            write the value into the register
            clear the RAT entry
        put the result into every RS waiting for this RS number
        free the ALU
        free the RS
```

The source writes the completion test as "If a RAT entry has #", which is ambiguous. The reading above, that the RAT entry still holds this instruction's RS number, is the one consistent with the stale-broadcast rule: if a later instruction has renamed the register, the register file and RAT are left alone, but waiting RSes still capture the value. The pseudocode also frees the RS at completion, not at dispatch, which matches the timing quizzes.

### Problem worksheet

Before solving a problem, fill in each setting. The Default column gives the worksheet's defaults; "blank" means the worksheet leaves the value to the problem.

| Setting | Default |
|---|---|
| Free an RS and reuse it in the same cycle | blank |
| Issue and dispatch in the same cycle | no |
| Capture and dispatch in the same cycle | no |
| Execute and broadcast in the same cycle | no |
| Reuse a ROB entry in the same cycle | no (later lesson) |
| Instructions issued per cycle | 1 |
| Results broadcast per cycle | 1 |
| Dispatch priority among ready instructions | oldest first, or random |
| Broadcast priority when units finish together | the slower ALU |
| Number of universal reservation stations (shared by all operation types), if any | blank |
| Per operation: number of RSes, number of ALUs, pipelined or not | blank |
| Per operation: execution cycles | blank |
| Number of ROB entries | blank |

The timing quiz uses the same convention: a 1-cycle ADD that dispatches in cycle 9 writes its result in cycle 10, not cycle 9.

These are per-problem settings, not facts about the algorithm, and the lesson's own problems set them differently:

| Setting | Worksheet default | One-cycle quizzes | Timing quiz |
|---|---|---|---|
| Free and reuse an RS in one cycle | blank | not used | forbidden: a freed RS can be reallocated from the next cycle |
| Capture and dispatch in one cycle | no | allowed | forbidden |
| Issue and dispatch in one cycle | no | forbidden | forbidden |

Read the rules each problem states and use those. The worksheet is a checklist of questions to ask, and its defaults are only a starting guess.

### Lesson outro

The lesson showed how a processor renames registers and reorders instructions to work around data dependencies. The next lesson deals with what happens when something unexpected occurs, such as a divide by zero or a memory protection exception.
