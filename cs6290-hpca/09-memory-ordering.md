# Lesson 09 - Memory Ordering

## Memory access ordering

An out-of-order processor already tracks when one instruction reads a register that an earlier instruction writes. Loads and stores add a second channel for dependencies: two of them can touch the same memory location while naming completely different registers. Register tracking cannot see that. This lesson is about ordering such memory accesses correctly without giving up out-of-order execution.

### What is handled so far

The reorder buffer (ROB) and Tomasulo's algorithm enforce dependencies between instructions on registers. The earlier lessons dealt with three kinds of dependency, and the lecture summarizes them in one figure, reproduced here as a table:

| Dependency | Technique | Effect |
|---|---|---|
| Control | Branch prediction | Speculated past: fetch continues beyond branches, mispredictions are recovered |
| False register dependencies (write-after-read (WAR), write-after-write (WAW)) | Register renaming | Removed |
| True register dependencies (read-after-write (RAW)) | Tomasulo-like scheduling | Obeyed |
| Memory dependencies | ? | Still open |

Under Tomasulo-like scheduling, an instruction waits in a reservation station (RS) until its operands are ready, then executes, possibly out of program order. Renaming and RS scheduling both work on register names. A register dependency means one instruction produces a register value that another instruction consumes. Nothing in that machinery compares memory addresses.

Note: one source glosses false dependencies as "dependencies via registers", which is too broad. False dependencies are the WAR and WAW name dependencies; RAW register dependencies are true dependencies and are not removed, only obeyed. The same source says a register value is "used by another register"; it means used by another instruction.

### Why memory needs its own mechanism

Take a store word (SW) followed by a load word (LW):

```
SW R1, 0(R3)
LW R2, 0(R4)
```

The store writes the value of R1 to address R3+0; the load reads address R4+0 into R2. The registers involved share no names, so the register machinery sees two independent instructions.

| Case | Relation | Ordering |
|---|---|---|
| R3 and R4 hold the same address | LW must read the value SW wrote (a RAW dependency through memory) | Must stay in program order |
| R3 and R4 hold different addresses | No dependency | May be reordered freely |

The awkward part is that which case applies is only known once both addresses are computed, and that may happen late. The question for the rest of the lesson is whether loads and stores must execute strictly in program order, or whether they can be reordered like other instructions, and what hardware makes the second option safe.

## When memory writes happen

### Stores write memory at commit

A store does not write memory when it executes. It writes memory when it commits, meaning when it reaches the head of the ROB and retires.

The reason is that any instruction that has not yet committed may still be cancelled. The lecture gives two examples:

- a branch misprediction, where the store sits on the wrong path and must be squashed;
- an exception, raised by the store itself or by an earlier instruction, after which the store must not take effect.

If the store had already written memory, cancelling it would require putting back the old value at that address. The processor would have to remember the overwritten data and restore it, which is hard to do. Registers avoid this through renaming and the ROB, but memory has no equivalent cheap undo. Delaying the write until commit avoids the problem: by then the store is certain to happen, so memory only ever holds values from committed instructions.

### The problem this creates for loads

Loads face the opposite pressure. A load usually feeds other instructions, so it should get its value as early as possible. Waiting until commit, or until every earlier store has committed and written memory, would stall all of the load's dependents and give back much of the benefit of out-of-order execution.

This leaves an awkward gap. A load that executes before an earlier store to the same address has committed cannot find that store's value in memory, because the store has not written it yet. If the load reads memory anyway, it gets the old value.

The question is where a load gets its data when the most recent store to its address is still in flight.

### The answer: the load-store queue

The fix is a new structure, the load-store queue (LSQ). It holds every load and every store in program order, alongside their addresses and values. Because uncommitted stores sit in the LSQ with their data, a load can look there first and take the value from a matching earlier store instead of going to memory. Stores still write memory only at commit; the LSQ supplies their values to loads in the meantime.

### Figure: write timing

The lecture figure for this part shows that stores write memory at commit and that loads need a source for data before then. The table below summarizes the section; it is not a transcription of the figure.

| Operation | When it touches memory | Why |
|---|---|---|
| Store | At commit | Uncommitted stores may be cancelled; undoing a memory write is impractical |
| Load | As early as possible, before commit | Dependents are waiting on its value; it needs a source other than memory for data from uncommitted stores |

The LSQ's fields and the forwarding lookup are covered in the next topic.

## Load-store queue and store-to-load forwarding

The LSQ closes the gap between a store executing and that store committing. This topic gives its fields and the lookup a load does.

### Structure

The LSQ works like the ROB, with one restriction: it holds only loads and stores. Entries are allocated in program order, which is also the order in which they will commit, and an entry is removed when its instruction commits. Each entry has four fields:

| Field | Meaning |
|---|---|
| L/S | One bit: the entry is a load or a store |
| Addr | The memory address the instruction accesses |
| Val | The value the instruction stores, or the value it loaded |
| C | Set when the instruction has completed |

Note: one source calls the C bit "committed". It means "completed". The queue drops an entry at commit, so a committed bit would never be seen set. In the example below, a store has its C bit set while it still waits to commit.

### Store-to-load forwarding

When a load has computed its address, it searches the LSQ for an earlier store to the same address.

- No earlier store matches: the load reads memory (in practice, the data cache).
- An earlier store matches: the load takes that store's Val directly and skips the memory access. This is store-to-load forwarding. The store's value is the one the load would see in program order, and forwarding is needed because the store has not written memory yet, so memory still holds an older value.

If several earlier stores match, the load wants the youngest one that is still older than the load, since that is the value memory would hold at that point in a sequential run.

The search as described assumes every earlier store already knows its address when the load executes. If one does not, the load cannot tell whether it depends on that store.

### Example

The program fills the LSQ in program order:

```
LW R1, 0(R1)   # I1
SW R2, 0(R3)   # I2
LW R4, 0(R4)   # I3
SW R5, 0(R0)   # I4
LW R5, 0(R8)   # I5
```

The LSQ starts empty, with one row reserved for each instruction as it is issued. The first three instructions go as follows.

1. I1 computes address 104. No store precedes it in the LSQ, so nothing can match, and it reads its value from memory.
2. I2 computes address 204 and has value 15 (the contents of R2). It is marked complete in C. It does not write memory yet; its entry stays in the LSQ until it commits.
3. I3 computes address 204. The LSQ search finds the earlier store I2 at 204, so I3 gets 15 forwarded from I2's Val field. Memory is never accessed, which is fortunate, since I2 has not written 204 yet and memory still holds whatever was there before.

State of the LSQ after these steps:

| Inst | L/S | Addr | Val | C | Value came from |
|---|---|---|---|---|---|
| I1 | L | 104 | (loaded) | yes | memory |
| I2 | S | 204 | 15 | yes | R2, waiting for commit to write memory |
| I3 | L | 204 | 15 | yes | forwarded from I2 |
| I4 | S | | | | not yet executed |
| I5 | L | | | | not yet executed |

I4 and I5 are where the assumption above breaks: I5 can compute its address before I4 knows its own. The next topic picks up there.

## Loads past unresolved stores: three options and recovery

Store-to-load forwarding in the LSQ works cleanly only if every earlier store already knows its address when a load looks for a match. Stores often do not. A store's address register may still be waiting on a slow instruction, so the store sits in the LSQ with an empty `Addr` field. A load that searches the LSQ at that moment finds no match and could read memory, even though the unresolved store may turn out to write the same location. The load would then hold a stale value.

### The running case

Continue the five-instruction program from the LSQ walk-through: I1 `LW R1,0(R1)`, I2 `SW R2,0(R3)`, I3 `LW R4,0(R4)`, I4 `SW R5,0(R0)`, I5 `LW R5,0(R8)`. I5 computes its address, 174. The earlier store I4 has not yet computed its address. Nothing in the LSQ matches 174, but I4 is a blank.

| Entry | L/S | Addr | Val | C |
|---|---|---|---|---|
| I4 | S | ? | ? | no |
| I5 | L | 174 | ? | no |

### Three options

1. **In-order loads and stores.** A load does not execute until all earlier instructions have completed. Every store address and value is then known, so the load always picks the right source. The cost is that one slow instruction holds up everything behind it: if I1 misses in the cache, I2 through I5 wait for the miss to resolve. This is safe and gives up most of the point of out-of-order execution.
2. **Wait for all earlier store addresses.** The load waits only until every earlier store has computed its address, not until those stores have finished. It then compares its own address against them:
   - no match: read memory;
   - match, and that store's value is ready: take the value by forwarding;
   - match, value not ready: wait for the store to produce it.

   This waits less than option 1, but a load can still sit idle behind a store whose address depends on a cache miss.
3. **Go anyway.** The most aggressive choice: the load proceeds as soon as its own address is known. It checks the earlier stores whose addresses are already known. If one matches, it waits for or forwards from that store, since reading memory would plainly be wrong. If none matches, it ignores the unresolved stores and reads memory.

Note: one source says option 2 waits until all previous stores have executed. The lecture's option 2 waits only for the store addresses; the third case above (address matches, value not ready) would be impossible if the stores had already executed.

### What happens under "go anyway"

In the running case I5 reads address 174 from memory. Later, I4 computes its address. There are two outcomes:

| I4 resolves to | Meaning for I5 | Action |
|---|---|---|
| 74 | different location; the memory read was correct | none, I5 stands |
| 174 | same location; I5 read the value from before I4's store | recover |

Recovery is driven by the store. When a store computes its address, it scans the later loads in the LSQ. Any later load with the same address that has already completed may have read a stale value, so it is treated as wrong. That load is marked incomplete and executed again, and the lecture has the load and all the instructions after it redone, since some of them may have used the wrong value. A narrower scheme could redo only the instructions that consumed the value, but the lecture does not describe one. In the example, I4 resolving to 174 sends I5 back to execute, this time receiving I4's value.

Note: one source describes recovery only as the store marking the matching completed loads incomplete. That step is correct but partial; the instructions after the load, which may already have used the stale value, must also re-execute.

### Why processors go anyway

Most modern processors use option 3. In practice an unresolved earlier store rarely writes the location a later load reads, so the speculative load is usually right. The cycles saved by not waiting outweigh the occasional cost of recovery. Some designs go further and predict which loads are likely to conflict with an earlier store: those loads wait, and the rest go ahead.

## Out-of-order load-store execution example

This example shows what the aggressive "go anyway" policy does when a load runs ahead of a store whose address is still unknown, both when the guess holds and when it does not. Loads go to memory as soon as their own address is known, provided no earlier store in the LSQ has already computed a matching address. Stores whose addresses are still unknown are ignored.

### The program

Assume all five instructions are already fetched and decoded, and that loads and stores sit in the LSQ in program order.

```
I1  LOAD  R3 = 0(R6)
I2  ADD   R7 = R3 + R9
I3  STORE R4 -> 0(R7)
I4  SUB   R1 = R1 - R2
I5  LOAD  R8 = 0(R1)
```

This program uses the lecture's arrow notation: `LOAD R3 = 0(R6)` loads from address R6+0 into R3, and `STORE R4 -> 0(R7)` writes the value of R4 to address R7+0.

The dependency structure matters more than the arithmetic:

| # | Instruction | Depends on | What happens |
|---|---|---|---|
| I1 | `LOAD R3 = 0(R6)` | nothing pending (R6 is ready) | dispatches at once, misses in the cache |
| I2 | `ADD R7 = R3 + R9` | I1 (R3) | waits for the miss |
| I3 | `STORE R4 -> 0(R7)` | I2 (R7) | waits; its address is unknown |
| I4 | `SUB R1 = R1 - R2` | nothing pending | dispatches at once, produces R1 quickly |
| I5 | `LOAD R8 = 0(R1)` | I4 (R1) | dispatches, hits in the cache, produces R8 quickly |

### Step by step

The lecture figures show the LSQ and instruction states at each step and for the conflict case. In text:

1. I1 has no unresolved inputs, so it dispatches and sends its address to memory. The access misses. I1 cannot complete until the miss is serviced, which holds up I2 (needs R3) and, through I2, I3 (needs R7 for its address).
2. I4 does not depend on anything in flight. It executes right away and produces R1.
3. With R1 known, I5 computes its address, call it X. The only earlier store, I3, has no address yet, so under "go anyway" I5 does not wait. It reads X from the cache, hits, and supplies R8 to any instructions that need it.
4. Snapshot: I4 and I5 have completed and are waiting to commit. I1, I2 and I3 are still waiting on I1's miss. Commit is in order, so I4 and I5 cannot retire ahead of I1.
5. The miss returns. I1 completes and writes R3; I2 computes R7; I3 now has its address and its value R4.

### The two outcomes

The outcome depends on whether I3's address equals I5's, that is, whether R7 (from I2) equals R1 (from I4). One source says "I3 computes address X"; another says "R1 and R7 are equal." Both describe the same condition.

| I3's address | Effect on I5 |
|---|---|
| not X | No conflict. I3 writes an unrelated location, I5's value stands, and executing I5 early was a pure gain. |
| X | Conflict. In program order, I5 should have read the value I3 stores, the contents of R4. Instead R8 holds the old value of X that was in memory before the store. I5 and anything that consumed R8 used a stale value. |

The second case is the risk the policy accepts. Nobody could have known the addresses matched when I5 ran, because R7 did not exist yet. When I3 resolves its address, it finds that a later, already completed load matches. That load, and the instructions after it, must be redone; the section on loads past unresolved stores gives the mechanism.

Corrections to one source's wording:

- It says I1 "cannot be dispatched" after the miss. I1 has already dispatched; the miss means it cannot complete until the data returns.
- It says the address "from instruction X is not X." It means the address from instruction I3.
- It says I5 should use R4's value "in operand R1." R1 is I5's address register. The stored value belongs in I5's destination, R8.

The recovery mechanism is covered with the three load options in the previous topic; the in-order alternative, which avoids the conflict by delaying I5, is the next topic.

## In-order load-store execution

The simplest fix for a load that reads memory before an earlier store to the same address is to stop reordering memory operations at all. In **in-order load-store execution**, loads and stores execute in program order relative to each other. Every other instruction (additions, subtractions and so on) can still be dispatched out of order as soon as its operands are ready. Only the memory operations are held to program order.

This is a relaxed form of option 1 from the section on loads past unresolved stores; option 1 waits for every earlier instruction.

### The example, replayed in order

The program is the same five instructions used in the out-of-order example:

| # | Instruction | What happens under in-order load-store execution |
|---|---|---|
| I1 | `LOAD R3 = 0(R6)` | Dispatched at once, misses in the cache, waits for memory |
| I2 | `ADD R7 = R3 + R9` | Needs R3 from I1, waits |
| I3 | `STORE R4 -> 0(R7)` | Needs its address R7 from I2, waits |
| I4 | `SUB R1 = R1 - R2` | No dependencies, executes early and produces R1 |
| I5 | `LOAD R8 = 0(R1)` | Has its address once I4 finishes, but may not access memory until I3 is done |

The lecture opens with an overview slide of the strategy, then shows an LSQ timeline for this program over several slides. Step by step:

1. I1 misses. I2 and I3 stall behind it, because I2 needs R3 and I3 needs R7.
2. I4 runs out of order and supplies R1, so I5 knows its address.
3. I5 still does not go to memory. An earlier store, I3, has not resolved its address, so the LSQ cannot tell whether I3 writes the location I5 reads.
4. The miss in I1 returns. I2 computes R7, which gives I3 its address; I3 already has its value R4, which no earlier instruction in the program writes. I3 is now done for ordering purposes. I4, which executed back in step 2, still commits only after I1, I2 and I3.
5. Only now may I5 check the LSQ (and take I3's value by forwarding if the addresses match) or read the cache.

The chain is I5 after I3, I3 after I2, and I2 after I1's cache miss. If R1 and R7 differ, a load whose address was ready early waits for the whole length of a memory miss it has nothing to do with.

One source labels R4 in I3 as the "target address"; in `STORE R4 -> 0(R7)` R7 supplies the address and R4 is the value being stored.

### When does a store count as done?

A store does not have to commit before a later load can go. It only has to reach the point where the later load can be checked against it. That needs the store's address, to decide whether the two operations touch the same location. If the addresses match, the load also needs the store's value, which it receives by store-to-load forwarding. In this example the value R4 is already available, so the store is done as soon as I2 produces the address R7.

Note: one source says a store is done once its address is known; that is enough to rule out a conflict, but a load that matches the store also needs the value, so another source's "address and value known" is the complete condition. A third source's claim that all earlier stores must commit before the load is stricter than the lecture.

### The tradeoff

In-order load-store execution is always correct and never needs recovery, because no load ever reads a value that an earlier store was about to overwrite. The cost is performance. When the load and the store use different addresses, the load is delayed for no reason. If the delayed load then misses in the cache too, its own miss latency is added on top of the earlier one instead of overlapping with it. Of the approaches in this lesson, only option 1, which also waits for non-memory instructions, is slower; the timing quiz that follows puts a number on the cost.

## Memory ordering quiz: in-order vs out-of-order cycles

This quiz puts a number on what in-order load-store execution costs. The lecture slide shows a short program of LW and SW instructions next to a timing table to fill in.

### The program

```
LW R1, 0(R2)   # I1
SW R1, 4(R2)   # I2
LW R1, 0(R3)   # I3
SW R1, 4(R3)   # I4
LW R1, 0(R4)   # I5
SW R1, 4(R4)   # I6
```

Each load misses in the cache, and a miss takes 40 cycles. For this quiz, every load goes to memory and misses, as in the lecture; the answer does not use store-to-load forwarding. Under in-order load-store execution a load therefore waits for the store before it and then misses. Each store copies the word just loaded to the next word. The addresses might chain: if R2 + 4 equals R3 + 0, then I3 reads the word that I2 writes, and likewise I5 and I4 if R3 + 4 equals R4 + 0. Whether they are equal is not known when the loads are sent. Register renaming does nothing for this, because the dependency lives in memory.

### The out-of-order schedule

If loads run as soon as their addresses are known, all three miss requests go out back to back, and each store runs one cycle after its load's data returns (Cn below means cycle n):

| Instruction | Memory request | Memory response | Store executes |
|---|---|---|---|
| I1 (LW) | C1 | C41 (1 + 40) | n/a |
| I2 (SW) | n/a | n/a | C42 |
| I3 (LW) | C2 | C42 (2 + 40) | n/a |
| I4 (SW) | n/a | n/a | C43 |
| I5 (LW) | C3 | C43 (3 + 40) | n/a |
| I6 (SW) | n/a | n/a | C44 |

Total: 44 cycles. This is safe only if the addresses differ. If R2 + 4 equals R3 + 0, I3 was sent forty cycles before I2 stores in C42, so it would read a stale value (and the same for I5 and I4). The lecture accepts that risk and assumes a recovery mechanism will repair it.

### The in-order schedule

**Quiz:** Under in-order load-store execution, in which cycle does each load send its memory request and get its response, and in which cycle does each store execute? How many cycles does the program take?

**Answer:**

| Instruction | Memory request | Memory response | Store executes |
|---|---|---|---|
| I1 (LW) | C1 | C41 | n/a |
| I2 (SW) | n/a | n/a | C42 |
| I3 (LW) | C43 | C83 | n/a |
| I4 (SW) | n/a | n/a | C84 |
| I5 (LW) | C85 | C125 | n/a |
| I6 (SW) | n/a | n/a | C126 |

The program takes 126 cycles. Step by step:

1. I1 requests in C1; the miss returns in C1 + 40 = C41.
2. I2 needs R1 from I1, so it stores in C42.
3. I3 may not touch memory until the store before it is done, so it requests in C43; the response comes in C43 + 40 = C83.
4. I4 stores in C84.
5. I5 requests in C85; the response comes in C85 + 40 = C125.
6. I6 stores in C126.

Every miss now waits for the previous miss and store to finish, so the three 40-cycle latencies run one after another instead of overlapping.

Note: one source's prose puts I5's memory response in C126, but 85 + 40 = 125, and the answer table, where I6 stores in C126, agrees. The prose is off by one.

Another source poses the same question (how many cycles to run the program in order when every load misses for 40 cycles) but gives the answer only in an image, so the table above is the only written answer.

### What the comparison shows

In-order takes 126 cycles against 44 for out-of-order. 126 / 44 is about 2.86, so the lecture's "nearly 3x" holds. The gap comes almost entirely from serializing the cache misses: each extra iteration of request, 40-cycle miss and store costs 42 cycles, so the two extra iterations add 84; the out-of-order schedule already spends 2 cycles staggering its requests, which leaves 82. Reordering loads and stores is worth a lot, but the out-of-order schedule can read wrong values and needs recovery. In-order execution needs no recovery and costs 126 cycles whatever the addresses are. Outside the quiz, an LSQ with forwarding would let a load whose matching store has its address and value ready take the value without a miss. The next two topics go back to store-to-load forwarding and work it through on a larger LSQ example.

## Store-to-load forwarding questions

The earlier topics answered two questions about forwarding without stating them side by side. The lecture states them here, one from each side, as a lead-in to the worked example.

| Side | Question | What can complicate it |
|---|---|---|
| Load | Which earlier store supplies my value? | Several earlier stores may write the same address; none may match |
| Store | Which later loads get my value? | Several later loads may already have this address and be waiting |

### The load's question

When a load knows its address, it looks back through older instructions for stores to the same address.

- More than one earlier store can match. They all write the location the load reads, but only one of them holds the value the load would see in program order. The load has to pick that one, the youngest store that is still older than the load.
- If no earlier store matches, the load must know that, and then read the value from the cache or memory.

### The store's question

A store has its own job once both its address and its value are resolved. Some later loads may already have computed their addresses. If one of them uses the store's address, the store passes its value to that load.

- There can be several such loads, not just one. All of them, as long as no younger store to the same address sits between the store and the load, should receive the value.
- This side matters because a store may resolve after a younger load has already resolved its address. The store then has to find the loads that depend on it.

### Who answers them

The LSQ answers both. It keeps loads and stores in program order with their addresses and values, so "earlier" and "later" are a matter of position in the queue, and a match is an address comparison. The next topic, the load-store queue worked example, walks through a full LSQ example. That example shows a load choosing the youngest of several matching stores and a load that finds no match reading from the cache.

## Load-store queue worked example

This example runs ten memory instructions through an LSQ and a small data cache, first through execution and then through commit. It shows which store each load forwards from, and why the cache changes only at commit.

### Queue layout and initial state

The LSQ holds loads and stores in program order, oldest at the top. Compared with the basic layout in the earlier topic on the load-store queue and store-to-load forwarding (L/S, Addr, Val, C), the lecture slide adds two bookkeeping columns, PC and Seq, and does not show the C bit. Its fields are:

- `L/S`: load or store.
- `PC`: the program counter (PC) value the instruction was fetched from.
- `Seq`: a sequence number that increments with every instruction. The example names instructions by `Seq`.
- `Addr`: the resolved address.
- `Value`: the same field as `Val` in the basic layout; the value loaded, or the value the store will write.

An oldest pointer marks the entry that commits next. The data cache starts with these contents:

| Address | Value |
|---|---|
| 0x3290 | 42 |
| 0x3410 | 38 |
| 0x3418 | 1234 |
| 0x3300 | 1 |

### Execution

A load searches the earlier entries for stores to its address. If several match, it takes the youngest one, as in the earlier topic. If none match, it reads the cache. A store computes its address and value at execute, but leaves the cache alone.

| Seq | L/S | Addr | Value | Source of value |
|---|---|---|---|---|
| 41773 | L | 0x3290 | 42 | cache (no earlier store) |
| 41774 | S | 0x3410 | 25 | computed; cache untouched |
| 41775 | S | 0x3290 | -17 | computed; cache untouched |
| 41776 | L | 0x3418 | 1234 | cache (no earlier store to 0x3418) |
| 41777 | L | 0x3290 | -17 | forwarded from 41775 |
| 41778 | L | 0x3300 | 1 | cache (no earlier store to 0x3300) |
| 41779 | S | 0x3290 | 0 | computed; cache untouched |
| 41780 | L | 0x3410 | 25 | forwarded from 41774 |
| 41781 | L | 0x3290 | 0 | forwarded from 41779 |
| 41782 | L | 0x3300 | 1 | cache (no earlier store to 0x3300) |

The step-by-step reasoning for the interesting rows:

1. Load 41777 at 0x3290 finds one earlier store to that address, 41775, and takes -17 without touching the cache.
2. Load 41780 at 0x3410 finds store 41774 and takes 25. The cache still holds 38 there.
3. Load 41781 at 0x3290 finds two earlier stores to that address, 41775 (-17) and 41779 (0). The youngest is 41779, so the load gets 0. The cache entry for 0x3290 still reads 42, since none of the stores has committed.
4. Load 41782 at 0x3300 sees load 41778 at the same address, but loads do not forward, so it ignores 41778 and reads 1 from the cache.

### Commit

Entries commit in order from the oldest pointer, which advances one entry per commit. A load's commit copies its value to the architectural register; a store's commit writes the cache.

| Committing | Action | Cache after |
|---|---|---|
| 41773 (L) | value 42 to its register | 0x3290=42, 0x3410=38 |
| 41774 (S) | writes 25 to 0x3410, replacing 38 | 0x3290=42, 0x3410=25 |
| 41775 (S) | writes -17 to 0x3290, replacing 42 | 0x3290=-17, 0x3410=25 |
| 41776, 41777, 41778 (L) | values to registers | unchanged |
| 41779 (S) | writes 0 to 0x3290, replacing -17 | 0x3290=0, 0x3410=25 |
| 41780, 41781, 41782 (L) | values to registers | unchanged |

Final cache: 0x3290=0, 0x3410=25, 0x3418=1234, 0x3300=1.

Note: one source shows the lecture writing 17 into the cache at 41775's commit and then says 41779 replaces 17. The store's value is -17 (load 41777 received -17 by forwarding from it), so the cache holds -17 after 41775 commits and 41779 replaces -17. The 17 is a dropped sign in the lecture. The lecture also says -16 once, when store 41775 gets its value; every later use, including the forwarded load 41777, is -17.

### Why stores write at commit

Suppose an exception hits when the oldest pointer reaches 41776, after 41773 to 41775 have committed. The processor flushes 41776 and everything after it from the LSQ. The cache then holds exactly the values as of the last committed instruction (0x3290=-17, 0x3410=25), with nothing from the flushed stores leaking in. The same argument covers a mispredicted branch: no uncommitted store ever reaches memory, so execution can stop at any commit boundary with a consistent memory state. This is the memory counterpart of the architectural register file from Lesson 8, which also changes only at commit.

Two smaller slips in the source that shows 17, for anyone reading it alongside: the 41782 paragraph says "41778 loads value 1" where it means 41782, and the exception scenario calls 41776 a store when it is a load (it read 1234).

The source figures are the LSQ table, the initial cache contents, and one snapshot per step of execution and commit; the tables above carry the same information.

## LSQ, ROB and reservation stations

This part of the lecture relates three bookkeeping structures of an out-of-order processor: the ROB, the RSes, and the LSQ. The lecture shows a diagram of how they fit together; the table below sets out what each instruction class needs at each stage. The short version: the LSQ does for loads and stores what an RS does for every other instruction, and the ROB tracks everything.

| Stage | Load | Store | Non-memory instruction |
|---|---|---|---|
| Issue | ROB entry and LSQ entry | ROB entry and LSQ entry | ROB entry and an RS of the matching type |
| Execute | Compute address, then get the value | Compute address and get the data register value, in either order | Compute the result |
| Write result | Yes: broadcast the loaded value | None | Yes: broadcast the result |
| Commit | Advance ROB head and LSQ head | Advance ROB head and LSQ head, and send the write to memory | Advance ROB head |

### Issue

Every instruction needs a ROB entry. A load or store also needs an LSQ entry, which takes the place of the RS that an add or a multiply would need. A non-memory instruction needs a free RS of its own type instead. Issue stalls if either resource is missing: a load with a free ROB entry but a full LSQ waits, and so does an add with a free RS but a full ROB.

### Execute

Executing a memory instruction has two steps: compute the address, and produce the value.

- A load must compute its address first. It cannot fetch a value from a location it has not named yet. With the address known, it gets the value from a matching earlier store in the LSQ (store-to-load forwarding) or from the cache.
- A store has two independent inputs: the base register for the address and the data register for the value. Whichever arrives first can be handled first, or both at once.

One source phrases the store case as obtaining "the value of the register to target for storage of this computed-address value". What it means is the value held in the store's data register, the thing that will be written to the computed address.

Note: one source says address and value "can happen simultaneously" for loads and stores alike. That holds only for stores; a load's value depends on its address, so for a load the two steps are strictly in sequence.

### Write result

Of the two memory instructions, only loads write a result. Once a load has its value, whether forwarded from a store or read from the cache, it broadcasts it on the result bus, and every RS waiting on the load's destination register captures it. In this role the LSQ entry stands in for the RS: it holds the load until its value is ready, and the value is then broadcast just as a functional unit's result would be.

A store writes no register, so it broadcasts nothing. Its address and value stay in its LSQ entry, where later loads can find them and where commit will eventually pick them up.

### Commit

Committing a load or store advances the ROB head and the LSQ head, freeing one entry in each. A store does one more thing: it sends its write to memory. This is the first moment its address and value reach the cache.

### Abbreviations used in this lesson

One source ends its notes with a glossary. The rows below keep the terms this lesson uses.

| Abbreviation | Meaning |
|---|---|
| C | Completed (LSQ bit) |
| L/S | Load or store (LSQ bit) |
| LSQ | Load-store queue |
| LW | Load word |
| PC | Program counter |
| RAW | Read-after-write |
| ROB | Reorder buffer |
| RS | Reservation station |
| SW | Store word |
| WAR | Write-after-read |
| WAW | Write-after-write |

## Memory ordering quizzes 1 and 2, and wrap-up

The lecture closes with two short quizzes on one pair of instructions, then a summary of why the LSQ exists.

### Quiz 1: does the load touch the cache?

The quiz figure shows two consecutive instructions:

```
SW R1 -> 0(R2)
LW R2 <- 0(R2)
```

The store writes the value of `R1` to the address `0 + R2`. The load reads from `0 + R2` and puts the result into `R2`. Both address computations use the same, old value of `R2`: the load overwrites `R2` only when it writes its result, after its address is already computed. The two instructions therefore access the same memory location, and the store comes first in program order.

**Quiz:** Does the `LW` access the cache or memory? (Yes or No)

**Answer:** No. The load's address matches the address of the immediately preceding store, which has not committed yet and so has not written memory. The correct value is the one the store is about to write, the contents of `R1`. The LSQ supplies it through store-to-load forwarding, and the load never goes to the cache.

### Quiz 2: where does the value come from?

The follow-up figure lists four candidate sources for the value the `LW` receives.

**Quiz:** Given that the `LW` gets its value from the store and not from the cache or memory, where exactly does that value come from? Select all that apply: (a) a result broadcast, (b) an RS, (c) a ROB entry, (d) an LSQ entry.

**Answer:** Only (d), the LSQ entry. The reasons for rejecting the others:

| Candidate | Applies? | Why |
|---|---|---|
| Result broadcast | No | Only instructions that produce a register result broadcast it. A store produces no register result. |
| RS | No | A store has no RS; its LSQ entry plays that role. An RS only captures operands for its own instruction and never hands values to later instructions. |
| ROB entry | No | A ROB entry holds a register result between broadcast and commit. A store has no register result, so it puts nothing there. |
| LSQ entry | Yes | The store keeps its address and value in its LSQ entry. A later load searches earlier LSQ entries for a matching address and takes the value from the match. |

The trap in this quiz is that the first three options are where register values travel in an out-of-order core with a ROB. A store produces no register result, so it never uses them. It keeps its own copy of the data, along with the address, in its LSQ entry until commit, and that is where the load finds it.

### Wrap-up

Register renaming and reservation stations handle dependencies through registers, but they cannot see dependencies through memory. The LSQ fills that gap: it tracks loads and stores in program order, forwards store values to matching loads, and detects when a load ran too early, so memory instructions execute correctly in an otherwise out-of-order processor. Modern processors build elaborate LSQs that permit extensive reordering, memory instructions included.
