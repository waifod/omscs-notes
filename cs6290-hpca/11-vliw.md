# Lesson 11 - VLIW

## VLIW overview

This lesson covers very long instruction word (VLIW) processors and the related family of explicitly parallel processors, of which Intel's Itanium is an example. The name describes the instruction format: each instruction is one wide word that bundles several operations meant to execute together.

The defining trait of these processors is what they leave out. An out-of-order (OoO) processor spends a good deal of hardware finding instruction-level parallelism (ILP) at run time: it scans ahead in the instruction stream, checks dependencies, and picks independent instructions to issue together. A VLIW processor does none of this. It does not look for ILP on its own; it executes the operations in the order and grouping the compiler chose. The compiler finds the independent operations, packs them into each long instruction, and the hardware trusts that packing.

The job of discovering parallelism therefore moves from hardware to software. The hardware gets simpler, and the compiler gets a responsibility it cannot skip. The rest of the lesson follows from this choice:

- how VLIW compares with in-order and OoO superscalar processors on hardware cost and compiler reliance (next section),
- what happens to program size when the compiler cannot fill every slot,
- where static scheduling works well and where it breaks down,
- why old VLIW code cannot simply run on a wider VLIW machine,
- which instruction set features help the compiler,
- how VLIW has fared in practice: Itanium as a general-purpose processor, which did not succeed, and digital signal processors (DSPs), where it does, and
- to close, which kinds of program suit a VLIW processor.

## Superscalar vs. VLIW

A superscalar processor executes more than one instruction per cycle (see Lesson 8). A VLIW processor aims for the same amount of work per cycle by a different route: it issues one long instruction per cycle, and that instruction bundles N operations, each roughly equal to one ordinary instruction on a comparable superscalar machine.

Throughout this comparison, N is the issue width. An N-issue superscalar can start up to N instructions per cycle; the matching VLIW machine starts one instruction holding N operations.

### The comparison table

The lecture compares three designs of the same width on instructions per cycle (IPC), on how each finds independent work, on hardware cost, and on how much it leans on the compiler:

| | OoO superscalar | In-order superscalar | VLIW |
|---|---|---|---|
| Work per cycle | IPC of at most N | IPC of at most N | 1 long instruction per cycle, doing the work of N ordinary instructions |
| Finding independent instructions | Looks far ahead, at many more than N instructions in its instruction window | Looks at exactly the next N instructions in program order | No look-ahead; simply executes the next long instruction, like a plain in-order scalar pipeline |
| Hardware cost | Highest ($$$), because of the long look-ahead and the logic behind it | Moderate ($$), since it only examines N instructions | Lowest ($) for the same work per cycle, assuming the work exists and was found |
| Role of the compiler | Can help, but is not required | Needs help: the compiler must reorder code so that each group of N in program order is independent, or IPC drops well below an OoO core's | Required: performance depends entirely on the compiler's schedule |

### Reading the table

Each row tells the same story. The OoO superscalar finds parallelism at run time with expensive hardware, so it tolerates naive code. The in-order superscalar drops the deep search and examines only the next N instructions, so it is cheaper but relies on the compiler to place independent instructions next to each other. The VLIW machine drops the search entirely. Whatever independence exists has to be packed into each wide instruction by the compiler before the program runs; the hardware does no checking.

Moving left to right across the table, the designs trade hardware effort for compiler effort while targeting the same ILP. The cost does not disappear; it moves from the chip to the toolchain. VLIW is the cheapest design per unit of work only when the compiler can actually find that work, which is the condition the rest of the lesson keeps returning to.

## VLIW program size quiz

The lecture quiz slide poses one question: how large does a program get when it moves from a conventional superscalar to a VLIW machine?

**Quiz:** A superscalar processor uses 32-bit instructions and runs a program of 4000 bytes. A VLIW processor uses 128-bit instructions, each holding 4 operations, where one operation does the work of one superscalar instruction. How large is the same program on the VLIW processor?

**Answer:** Between 4000 and 16000 bytes, that is, 1x to 4x the superscalar size. The work step by step:

1. Count the operations. The superscalar program has 4000 bytes / 4 bytes per instruction = 1000 instructions, so the VLIW program must encode 1000 operations.
2. Best case. All operations are independent, so the compiler fills every slot. That takes 1000 / 4 = 250 VLIW instructions, and 250 x 16 bytes = 4000 bytes. The two programs are the same size: a 128-bit word holding four useful operations costs exactly as much as four 32-bit instructions.
3. Worst case. Every operation depends on the one before it, so no two may share a VLIW instruction. Each of the 1000 operations gets its own VLIW instruction, with the other 3 of its 4 slots filled with no-operations (NOPs). That takes 1000 VLIW instructions, and 1000 x 16 bytes = 16000 bytes, or 4000 x 4.

| Case | Useful ops per VLIW instruction | VLIW instructions | Size |
|---|---|---|---|
| Best (all independent) | 4 | 250 | 4000 bytes |
| Worst (all dependent) | 1 (3 NOPs) | 1000 | 16000 bytes |

Real programs land somewhere in this range, depending on how much independent work the compiler finds. The growth comes entirely from NOP padding. This is the code bloat that appears among VLIW's drawbacks in the next section, and the reason VLIW instruction sets add compaction, covered in the section "VLIW instruction features and compaction".

## VLIW: the good and the bad

The lecture slide lists VLIW's strengths and weaknesses in two columns. Both follow from handing ILP discovery to the compiler:

| Good | Bad |
|---|---|
| The compiler does the hard work, and has plenty of time for it | Latencies are not always the same (for example, a cache miss) |
| Simpler hardware | Many applications are irregular |
| Can be energy efficient | Code bloat |
| Works well on loops and "regular" code | |

### The good

**The compiler schedules once.** A program is compiled once and then run many times. The compiler can therefore spend as long as it likes searching for a good schedule, and that cost never shows up in the program's run time. An OoO superscalar processor has no such luxury: it schedules instructions while the program runs, so every bit of scheduling work is part of the execution time, and the hardware has to do it fast.

**Simpler hardware.** With the schedule fixed in the instruction stream, the processor does not need the machinery an OoO core uses to look ahead, detect dependencies and reorder.

**Energy efficiency.** All else equal, the hardware does less work per executed instruction, so it spends less energy per instruction than a comparable OoO core.

**Loops and regular code.** VLIW does well on code whose behavior the compiler can analyze ahead of time: loops, array traversals, matrix multiplication. These patterns have predictable control flow and memory access, which is what a static schedule needs.

### The bad

**Latencies are not uniform.** To build a schedule, the compiler must assume a latency for each operation. A load is typically scheduled as if it hits in the cache. When it misses, the real latency is far longer than planned and the schedule no longer matches reality. An OoO core adapts to these surprises at run time; a VLIW core is stuck with what the compiler assumed.

**Irregular applications.** Code that makes many decisions is hard for a compiler to analyze and schedule: decision-heavy programs such as artificial intelligence (AI) applications, and programs that work on pointers or pointer-intensive data structures. A lot of real software falls in this category.

**Code bloat.** When operations depend on each other, the compiler cannot place them in the same VLIW instruction. It puts them in separate instructions and fills the unused slots with NOPs. Programs full of dependencies can therefore become much larger than the equivalent code for an OoO processor; the program-size quiz in this lesson puts the worst case at four times larger for four-operation instructions. Instruction compaction with stop bits, covered in the section "VLIW instruction features and compaction", exists to claw some of this back.

The summary is unsurprising once stated: VLIW trades hardware complexity for compiler dependence, and it pays off exactly where the compiler can predict what the program will do.

## VLIW backward compatibility quiz

A VLIW processor relies on a contract with the compiler: every operation inside one instruction is independent of the others in that instruction. The compiler does not promise that one instruction is independent of the next; it only assumes they issue one per cycle, in order. This quiz asks what happens when a vendor tries to make a wider machine that still runs old binaries.

### The setup

| | Old processor | Proposed "better" processor |
|---|---|---|
| Instruction format | 64 bits, 2 operations | same 64-bit, 2-operation format (kept for compatibility) |
| Instructions per cycle | 1 | 2 |
| Operations per cycle | 2 | 4 |

The quiz figure shows two consecutive VLIW instructions from code compiled for the old processor. The first writes register R1 and the second reads R1. Because the two operations depend on each other, the compiler could not put them in the same instruction, so each one sits in its own instruction with the other slot filled by a NOP. The table below is an illustration of that shape, not a copy of the slide's exact operations.

| Instruction | Slot 1 | Slot 2 |
|---|---|---|
| 1 | op that writes R1 | NOP |
| 2 | op that reads R1 | NOP |

On the old processor this runs at 1 instruction per cycle, which here means 1 useful operation per cycle.

Note: one source describes the new processor as having "64-bit instructions comprising 4 operations" and doing "4 operations per 2 cycles". Neither fits the rest of the quiz. Two 2-operation instructions per cycle is 2 x 2 = 4 operations per cycle, and the format must stay 2 operations per instruction for old code to run at all. Read both phrases as typos.

**Quiz:** The new processor fetches and executes two of the old 64-bit, 2-operation instructions per cycle so that old programs keep working. Is it still a VLIW processor?

**Answer:** No. The old compiler only guaranteed independence within a single instruction. If the new core blindly issues instructions 1 and 2 above in the same cycle, instruction 2 reads R1 before instruction 1 has written it, and the program computes the wrong result. To stay correct on old code, the new core has to compare the two instructions it issues together and detect dependencies between them. That inter-instruction dependency check is exactly the hardware a superscalar processor carries and a VLIW processor exists to avoid, so the design is no longer VLIW. It also buys little: on dependent code like the example, the check forces the two instructions into separate cycles, and throughput drops back to 1 effective instruction per cycle, the same as the old machine.

### The other way out

The VLIW-style alternative is to recompile the program for the wider machine, so the compiler can reschedule the operations and resolve dependencies itself. That keeps the hardware simple, but it gives up the point of the exercise: old binaries no longer run unchanged. VLIW gets its simple hardware by baking the machine's issue width into the program, and a wider machine needs a new program. This is the backward-compatibility weakness in one sentence.

Note: one source gives the same independence argument but concludes that the code "must be recompiled". That is the VLIW remedy; it skips the option of running the old code correctly by checking dependencies in hardware, and that hardware check is the reason the proposed processor is not VLIW. The same source also writes "the new compiler is not a VLIW processor"; it means the new processor.

## VLIW instruction features and compaction

The lecture slide on VLIW instructions lists the instruction set architecture (ISA) features that follow from bundling ordinary operations into one wide instruction. Most of them exist to help the compiler, which in a VLIW machine does all the scheduling.

### What a VLIW ISA provides

| Feature | What it is | Why VLIW wants it |
|---|---|---|
| Normal opcodes | The operations inside a VLIW instruction are the usual arithmetic, load/store and branch opcodes of a conventional ISA | A VLIW instruction is a packaging of ordinary work, so the ordinary operations must all be available |
| Full or extensive predication | An operation carries a predicate (a condition register); it takes effect only when the predicate is true | The compiler exposes parallelism by scheduling, and predication lets it convert branches into straight-line code that it can schedule freely |
| Many architectural registers | A large register file visible to the compiler | Scheduling optimizations such as reordering and renaming in software consume extra registers, as Lesson 10 showed |
| Branch hints | The compiler records which way it expects a branch to go | The hardware branch predictor can use the compiler's expectation |
| Instruction compaction | Stop bits mark where a group of independent operations ends, so groups can share an instruction word | Reduces the NOP filler that causes code bloat |

Predication, many registers and branch hints help the compiler find and schedule work. Normal opcodes supply the operations themselves. Compaction addresses a cost VLIW creates for itself.

### Compaction with stop bits

Without compaction, dependent operations end up in separate words padded with NOPs, as in the program-size quiz. The lecture's figure uses 4-slot words. The figure's layout implies that OP2 and OP3 depend on OP1 but not on each other:

| Word | Slot 1 | Slot 2 | Slot 3 | Slot 4 |
|---|---|---|---|---|
| 1 | OP1 | NOP | NOP | NOP |
| 2 | OP2 | OP3 | NOP | NOP |

That is 8 slots holding 3 useful operations and 5 NOPs.

With compaction, the operations are packed in order and a stop bit is placed after each group of independent operations:

```
OP1 [stop] OP2 OP3 [stop] (next operation)
```

The hardware reads operations up to a stop bit and issues them together, then starts the next group. OP1 still issues alone, and OP2 and OP3 still issue together one group later, so the schedule is unchanged. The encoding is what shrinks: step by step,

1. Useful operations: OP1, OP2, OP3, which is 3 slots.
2. The one remaining slot in the 4-slot word can hold the first operation of the next group, so no NOP is needed there.
3. Before: 8 slots with 5 NOPs. After: 3 operations in 3 slots plus stop bits, with the fourth slot free for later work. Ignoring the few bits the stop markers cost, the same schedule takes about half the space; the point is that NOPs, and so code bloat, go down.

This is how VLIW ISAs reduce the code bloat discussed under "The bad" in the section "VLIW: the good and the bad"; the program-size quiz's 4x worst case assumes no such compaction.

## VLIW examples: Itanium and DSP

The lecture names two real-world uses of VLIW processors, Itanium and DSPs, and they come out at opposite ends. The table below summarizes the two:

| | Itanium | DSPs |
|---|---|---|
| Role | General-purpose processor | Specialized processor |
| Notable trait | A large number of ISA features, highly complicated hardware | Runs regular loops with many iterations |
| Outcome | Still weak on irregular code | Excellent performance, high energy efficiency |

### Itanium

Intel's Itanium line is probably the best-known example of how not to build a VLIW machine. Its ISA piled on features meant to let the compiler schedule instructions well. The VLIW premise should have made the hardware simple: the processor no longer had to check for dependencies between instructions. In practice, the extra features needed to make the compiler's job work produced hardware that is probably the most complicated Intel has ever built. It saved on one kind of hardware and spent the savings, with interest, on another.

None of that changed the underlying limit. Itanium was still a VLIW processor, so it still depended on the compiler, and it still did poorly on irregular code: branch-heavy, decision-making, pointer-chasing programs that a compiler struggles to analyze and schedule well.

### DSPs

DSP workloads are full of floating-point arithmetic, typically in small, regular, predictable loops. Each iteration does little work, but there are many iterations. This is the kind of code a compiler schedules well, so VLIW fits it closely and delivers:

- Excellent performance, since regular loops let the compiler fill the instruction slots.
- High energy efficiency, because the hardware spends little power on finding dependencies and similar bookkeeping.

### The lesson from the two cases

As a general-purpose processor that has to run everything (Itanium), VLIW failed. As a specialized processor for code the compiler can schedule (DSP), it succeeds. VLIW is a good choice when the target application is one the compiler can analyze and schedule well. It is a poor choice when it is not, and no number of ISA features fixes that.

## VLIW target market quiz

The lecture closes the VLIW discussion with a quiz that asks which kind of program a VLIW processor handles well. The slide lists three applications and asks for a ranking.

**Quiz:** Rank these applications by how well they suit a VLIW processor, from 1 (best) to 3 (worst).

| Application | Rank to fill in |
|---|---|
| Add many numbers together | ? |
| Determine the best path in a maze | ? |
| Count the elements of a linked list | ? |

**Answer:**

| Rank | Application | Why |
|---|---|---|
| 1 | Add many numbers together | A small loop with a fixed, predictable pattern and well-controlled dependencies, all known at compile time. The only chain is the running sum, so the compiler can unroll the loop, split the sum into several partial sums, and fill most operation slots. |
| 2 | Determine the best path in a maze | The work is mostly decisions. To schedule across them the compiler has to if-convert the branches, turning them into predicated operations (see the ISA features table). Many of those operations end up predicated out, so many slots in each VLIW instruction do no useful work. The compiler can still produce a schedule, but it is inefficient, so this ranks above the linked list, where cache misses break the schedule itself. |
| 3 | Count the elements of a linked list | Nearly every step is a load through a pointer. Some loads hit and some miss, and the compiler cannot tell which. Its schedule assumes one latency, so cache misses greatly disturb it. This is the worst fit because the problem is run-time timing the compiler cannot see, not just wasted slots. |

The ranking follows from the earlier list of VLIW strengths and weaknesses. VLIW does best on code the compiler can analyze and reorder ahead of time: loops, array traversal, regular arithmetic. Decision-heavy code, such as the maze search, loses efficiency because predicated-out operations waste slots. Pointer-chasing code, such as the linked list, does worst because cache hits and misses cannot be known at compile time.
