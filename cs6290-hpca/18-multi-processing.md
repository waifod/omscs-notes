# Lesson 18 - Multi-Processing

## Multi-processing and Flynn's taxonomy

Multi-processing means executing more than one thread or process at the same time. It used to matter only for supercomputers and high-end servers. That is no longer the case: nearly every current computer has several cores, often with several threads per core, so practically all processing today is multi-processing.

### Flynn's taxonomy

Flynn's taxonomy sorts parallel machines by two counts: how many instruction streams the machine runs, and how many data streams those instructions operate on. Each count is either one or more than one, which gives a two-by-two grid with four classes: single instruction, single data (SISD); single instruction, multiple data (SIMD); multiple instruction, single data (MISD); and multiple instruction, multiple data (MIMD). The lecture figure shows this grid of instruction streams against data streams.

| | One data stream | More than one data stream |
|---|---|---|
| **One instruction stream** | SISD | SIMD |
| **More than one instruction stream** | MISD | MIMD |

The four classes:

| Class | Instruction streams | Data streams | What it is |
|---|---|---|---|
| Single instruction, single data (SISD) | 1 | 1 | The conventional uni-processor, a single-core machine of the kind covered earlier in the course |
| Single instruction, multiple data (SIMD) | 1 | >1 | One program counter drives one instruction stream, but each instruction works on many data values. Examples: vector processors (one vector add sums whole vectors) and the multimedia extensions in ordinary processors, such as MMX (Intel's first multimedia instruction set; the name has no official expansion) and SSE (Streaming SIMD Extensions). Multimedia extensions are limited SIMD: one instruction works on about four or eight items, where a vector instruction works on whole vectors |
| Multiple instruction, single data (MISD) | >1 | 1 | Several programs run at once on the same data stream. Rare. The lecture's example is a stream processor, where the data passes through a sequence of processing stages |
| Multiple instruction, multiple data (MIMD) | >1 | >1 | A true multi-processor: each processor has its own program counter and works on its own data stream |

Most processors today are MIMD, in the form of multi-core processors. They are what the rest of the lesson is about.

Note: one source marks the MISD example as "stream processor?", with a question mark; the other states it plainly. The lecture's example is the stream processor, and the lecture itself calls it only the closest case, since each stage's output is not the original data. It says MISD is not used much.

## Why multi-processors

The lesson's motivating figure sets up the question: why add cores rather than build a wider or faster single core, a uni-processor? The answer has three parts. Widening has stopped paying, raising the clock has stopped being affordable, and the transistor budget keeps growing anyway.

### Wider cores give diminishing returns

A modern uni-processor already issues about 4 instructions per cycle, and some designs reach 6. Going from 2-wide to 4-wide gave a large gain. Going further, to 6- to 8-wide, that is, issuing 6 to 8 instructions per cycle, gives much less: the instructions actually completed per cycle (IPC) rise far less than the width.

This follows from Amdahl's law: the speedup from an improvement is limited by the fraction of execution that can use it. Extra issue width helps only code with enough independent instructions to fill the slots. Code with long dependency chains runs effectively serially however wide the core is, so it gains nothing, and it caps the overall speedup.

### Faster cores cost too much power

The other way to speed up one core is to raise its frequency f. A higher frequency needs a higher supply voltage V to switch transistors fast enough. Dynamic power is

```
P ~ f x V^2
```

If V has to rise in proportion to f, then V ~ f and

```
P ~ f x f^2 = f^3
```

As a chain: frequency up, so voltage up, so power up cubed, so the chip overheats. Power grows with the cube of frequency, so a small gain in clock speed costs a lot of power. For example, a 10% higher clock costs 1.1^3 = 1.331, about 33% more power. Past some point the chip cannot be cooled and the faster uni-processor is not practical. The multi-core vs. single-core quiz below works through a numeric case of this.

### Moore's law still delivers transistors

Moore's law still holds: the number of transistors at the same cost and chip area doubles about every 18 months. Since those transistors no longer buy much as extra width or clock speed, they go into more cores instead. The core count doubles every 18 months while each core stays about as wide and as fast as before. In principle that doubles chip performance every 18 months.

The caveat is that this holds only if all the cores are used. A single-threaded program runs on one core and gets nothing from the others. To gain from the doubling, software must be written to run in parallel. The section on parallel programs below covers what that costs.

### Feasibility, not superiority

Multi-processors did not win because two cores beat one core that is twice as fast. A single core that is twice as fast is always preferable to two cores of the old speed. Multi-processors are used because there is nothing left to do with uni-processors: physics no longer allows that faster core at a tolerable power, and more cores are the practical way left to turn more transistors into more performance.

## Multi-core vs. single-core quiz

This quiz puts numbers on the argument of the previous topic: with a fixed power budget, is it better to spend a process generation on one better core or on two of the shrunk cores?

### Setup

A new process generation shrinks the existing core. The shrunk core keeps the same IPC and halves both area and power:

| Generation | Area (cm^2) | IPC | Power at 2 GHz (W) |
|---|---|---|---|
| Old | 2 | 2.5 | 100 |
| New | 1 | 2.5 | 50 |

The chip budget stays at the old core's 2 cm^2 and 100 W. Two designs fill it:

| Design | Area (cm^2) | IPC | Power at 2 GHz (W) |
|---|---|---|---|
| Alternative 1: one better core | 2 | 3.5 | 75 |
| Alternative 2: two new cores | 2 (1 each) | 2.5 per core | 100 (50 each) |

The quiz figure shows these two tables with the answers filled in.

### Alternative 1: frequency at 100 W

**Quiz:** The better single core draws 75 W at 2 GHz. What frequency can it reach at 100 W?

**Answer:** 2.2 GHz. From the cube law in the previous topic, P ~ f^3. Frequency therefore scales with the cube root of power:

```
f_new = (P_new / P_old)^(1/3) x f_old
      = (100 W / 75 W)^(1/3) x 2 GHz
      = (1.333)^(1/3) x 2 GHz
      = 1.1006 x 2 GHz
      = 2.2 GHz
```

The source rounds 1.1006 to 1.1. The unrounded result is 2.201 GHz, which changes nothing below.

The cube law is the reason a third more power buys only 10% more clock.

### Alternative 1: speedup

**Quiz:** What is the speedup of the better single core over the old core?

**Answer:** 1.54. Execution time is instructions x cycles per instruction / frequency, so speedup is the product of the frequency ratio, the IPC ratio and the instruction-count ratio (old over new). The program is the same, so the instruction counts are equal:

```
speedup = (2.2 GHz / 2.0 GHz) x (3.5 IPC / 2.5 IPC) x (1 / 1)
        = 1.1 x 1.4 x 1
        = 1.54
```

### Alternative 2: speedup

**Quiz:** The chip holds two new cores, each at 2 GHz, 2.5 IPC and 50 W, for 100 W in total. If the old work splits evenly across both cores, what is the speedup over the old core?

**Answer:** 2. The power budget is already spent at 2 GHz, so frequency does not rise. The two cores together retire 2.5 + 2.5 = 5 instructions per cycle:

```
speedup = (2.0 GHz / 2.0 GHz) x ((2.5 + 2.5) IPC / 2.5 IPC) x (1 / 1)
        = 1.0 x 2.0 x 1
        = 2.0
```

Two plain cores beat one improved core, 2.0 against 1.54, in the same area and power.

### Caveat

The 2.0 holds only if the program parallelizes, so the work actually divides between the two cores. A single-threaded program uses one of them and runs at the old core's speed, a speedup of 1.0, which is worse than Alternative 1. The next topic covers what it takes to write programs that use both.

## Multi-processors need parallel programs

The multi-core versus single-core quiz showed that two modest cores can beat one improved core with today's technology. The win has a condition attached: the program must use both cores.

### The costs of going multi-core

Moving from one core to many shifts work from the hardware designer to the programmer, and the programmer pays in three ways.

- **Writing the code.** Sequential code, also called single-threaded code, is far easier to write and reason about than parallel code. Converting an existing single-threaded application into a multi-threaded one takes considerable developer time.
- **Debugging.** Parallel programs are much harder to debug than their sequential equivalents. Several threads interleave in ways that change from run to run, so a bug may appear in one run and vanish in the next.
- **Getting it to scale.** Even a parallel program that works correctly rarely gets faster in proportion to the hardware; both sources single this out as very hard to achieve. This is the subject of the next subsection.

### Performance scaling

**Performance scaling** is the property that a program's performance rises as the number of cores rises. In **ideal** scaling, the relationship is linear: double the cores and performance doubles.

Real programs do not behave this way. Performance rises at first, then flattens out and reaches a ceiling. Past that point, adding cores buys nothing, however many cores there are. Further work on the program can raise the curve. Each round of work extends scaling to somewhat more cores, at a high cost in effort, and the curve still flattens at some new level. Very few programs keep high performance on a huge number of cores, and those that do usually took years to develop.

The lecture figure plots performance against core count and has two kinds of curve:

| Curve in the figure | Shape | Meaning |
|---|---|---|
| Blue line | Straight line through the origin | Ideal linear scaling: performance proportional to core count |
| Purple curves | Rise, then flatten to a plateau | Real programs: each improved version sits a little higher, but every one levels off |

This gap is why the doubling of cores described under Moore's law does not double performance automatically. The transistors arrive on schedule; the speedup depends on the software.

## Centralized shared memory (UMA, SMP) and its limits

The first multi-processor organization is centralized shared memory. Several cores each have a private cache, and all the caches attach to a single shared bus. Main memory and the input/output (I/O) devices sit on that same bus, so every core reaches the same memory and the same devices.

The figure shows four cores, each paired with its own cache, all hanging off one bus that leads to a common main memory and common I/O:

| Core | Private cache | Shared path | Shared resources |
|---|---|---|---|
| Core 0 | Cache 0 | one bus | main memory, I/O |
| Core 1 | Cache 1 | one bus | main memory, I/O |
| Core 2 | Cache 2 | one bus | main memory, I/O |
| Core 3 | Cache 3 | one bus | main memory, I/O |

Cores communicate through memory. One core writes a value to a memory location and another core reads it. Main memory is the meeting point, provided the reads and writes pass through the caches correctly; how that is guaranteed is the subject of the following lessons. I/O devices are shared the same way.

Two names attach to this organization:

- **Uniform memory access (UMA):** main memory is connected the same way to every core, so it is about equally far from all of them and the access time is the same for each. That time is uniform, but it is also long. Modern multi-core chips look like this.
- **Symmetric multi-processor (SMP):** every core-cache pair is built and connected identically, so any one is interchangeable with any other. A two-core design with its caches can be copied to make a four-core design.

### Quiz: many cores on centralized shared memory

**Quiz:** We want *many* cores sharing one centralized memory. Which problems will we hit? (Select all that apply.)

1. Main memory must be very large, and therefore slow.
2. Main memory receives too many accesses per unit time.
3. Many small memory modules are needed, in proportion to the number of cores.
4. Caches will have a very small block size.
5. Virtual memory pages become too small to be practical.

**Answer:** 1 and 2 apply; 3, 4 and 5 do not.

- 1 applies. More cores usually means programs that touch more data, so the shared memory has to hold more, and larger memories are slower.
- 2 applies. Every core's cache misses fall through to the one main memory, and at some point the combined request rate exceeds what that memory can serve.
- 3 does not apply. What matters is total capacity and enough bandwidth to keep up with the cores, not how many modules the memory is built from.
- 4 does not apply. Block size is chosen per cache, per core. It is not divided among the cores and does not depend on the shared memory.
- 5 does not apply. Page size is independent of both the memory size and the number of cores.

### Centralized main memory problems

The lecture figure for this part illustrates two problems: memory size and memory bandwidth. The two quiz answers that apply are the two real limits of the design.

- **Memory size.** One memory serves all cores, so it must be large. Large memory is slow, and it is far from every core.
- **Memory bandwidth.** Misses from all cores compete for the single memory. This is memory bandwidth contention, and the slowness of a large memory makes it worse. The requests end up served roughly one after another, so memory access becomes serialized. Each added core then contributes little or nothing to overall performance.

The result is that centralized shared memory works well only for small machines: 2, 4, 8, or at most about 16 cores. Past that point memory bandwidth is saturated, and supporting more cores would also demand an even larger and slower memory. The next topic, distributed memory, is the response to this ceiling.

## Distributed memory and NUMA allocation

### The organization

In a distributed-memory multi-processor, memory is no longer shared. Each core (C) has its own cache and its own slice of main memory (M), and only that core can read or write its slice. Each core also has a network interface card (NIC) that links it to a common interconnection network.

| Per node | Role |
|---|---|
| Core (C) | Runs one node's program |
| Cache | Private to the core |
| Memory slice (M) | Local main memory, reachable only by this core |
| NIC | Connects the node to the shared network |

The figure shows several such nodes, each a core with its cache, memory slice and NIC, all hanging off one central network. Each node is effectively a complete single-core computer.

### How data moves

A cache miss falls through to the core's own memory slice, as in a single-core machine. Data that lives in another core's slice cannot be reached by a miss at all. The core must build a network message, usually through operating system (OS) send and receive primitives or an equivalent library, and the owning core replies with the data. Communication is therefore explicit.

This changes how programs are written. Centralized (symmetric) shared memory, and the distributed shared memory described under NUMA below, both exchange data with ordinary loads and stores to a common address space. Distributed memory uses message passing: the program is written as if each core were an independent machine on a network that happens to be fast. Distributed-memory supercomputers work this way; their NICs and links are much faster than consumer networking hardware, but the model is the same.

Because each node has its own processor, memory and I/O, the system is also called a multi-computer. Because it is a set of complete computers clustered on one network, it is also called a cluster computer.

### Why it scales

These machines scale to far larger processor counts than centralized shared memory. The reason is not that their network is better than a shared bus or memory. It is that the programmer cannot ignore communication: every remote access is a visible send or receive in the code. That pressure pushes programs toward keeping data in the local slice and sending as few messages as possible. A shared-memory programmer can lean on one large, slow central memory without noticing; a message-passing programmer gets no such option.

### NUMA memory allocation

Non-uniform memory access (NUMA) means access time depends on where the data sits: the local slice is fast, a remote slice is slow because the request crosses the network. The lecture lists NUMA with UMA as hardware where all cores share one physical address space, so NUMA here means distributed shared memory: memory is split into per-core slices, and any core can reach any slice with an ordinary load or store. The hardware turns a remote access into a network request; the program sends no explicit message. That shared address space is what lets the OS choose which slice holds each page, which is what the quiz asks about.

**Quiz:** How should the OS allocate memory in a NUMA system? Select all that apply.
1. Place the stack pages of core N in memory slice N.
2. Place all data pages ever touched by core N in memory slice N.
3. Place all data pages mostly accessed by core N in memory slice N.

**Answer:** Options 1 and 3 apply; option 2 does not. The general rule is to place each page near the core that uses it, so most accesses stay local and network traffic stays low. A stack is the cleanest case: it belongs to one thread on one core, and the OS knows which, so its pages go in that core's slice. Pages mostly accessed by core N follow the same rule with a majority test. "Ever touched" fails because one access is enough to qualify.

The failure is easiest to see with one core that initializes all the data. Under the "ever touched" rule every page would go to that core's slice. That slice then becomes the bottleneck, because every other core must reach it over the network, and the data might not fit in it. Placing a page by who accesses it most mostly avoids this. A further reason: a page touched once each by cores 1, 2 and 3 cannot sit in three slices, since a page lives in exactly one slice.

Pages that several cores access are harder than the stack. The OS places them either in the slice of the core that accesses them most, or in a slice that is close to all the cores that use them. The stack is the easy case because only one core ever uses it.

## A message-passing program

The lecture uses one small task to compare the two programming models: add up an array of `ASIZE = 1024` doubles on `NUMPROC = 4` cores. This section gives the message-passing version, written for a distributed-memory machine where no core can read another core's memory. The shared-memory version of the same task comes in the next topic.

### The code

The code below follows the lecture slide as transcribed in the notes, with two bugs in those transcriptions fixed (see the caveats further down):

```c
#define ASIZE 1024
#define NUMPROC 4

double myArray[ASIZE/NUMPROC];   // this core's quarter: 1024/4 = 256 elements
double mySum = 0;

// each core adds up its own local elements
for (int i = 0; i < ASIZE/NUMPROC; i++)
  mySum += myArray[i];

// combine the partial sums on core 0
if (myPID == 0) {
  for (int p = 1; p < NUMPROC; p++) {
    double pSum;
    recv(p, pSum);               // wait for core p's partial sum
    mySum += pSum;
  }
  printf("Sum: %lf\n", mySum);
} else {
  send(0, mySum);                // ship this core's partial sum to core 0
}
```

`myPID` is the process ID (PID) of the core running the code, 0 to 3. Every core runs the same program; the `if` on `myPID` decides which role it plays.

### How it works

1. Each core holds only its own slice of the array. `ASIZE/NUMPROC = 1024/4 = 256`, so each core allocates 256 doubles. The code assumes the elements have already been distributed to the cores somehow. That distribution is itself message-passing work, and it is not shown.
2. Each core loops over its 256 local elements and builds a partial sum in `mySum`. This step needs no communication, since every access hits the core's own memory slice.
3. Core 0 acts as the summing agent. It calls `recv()` once for each of cores 1, 2 and 3, which is `NUMPROC - 1 = 3` receives, and adds each partial sum to its own. It then prints the total.
4. Cores 1 to 3 each make one `send()` to core 0 and are done.

Total traffic is three messages, each carrying one double. All additions are local: 256 per core in parallel (1024 in total), then 3 more on core 0 to combine the partial sums.

### What the example shows

The four quarters of the array are private. No core can touch another core's data, so the only way to combine results is an explicit `send()`/`recv()` pair. The programmer must also match every send with a receive. A send that is never received is a problem, and a receive with no matching send blocks forever. This is why core 0 must know it waits for exactly `NUMPROC - 1` partial sums, and why each other core sends exactly one. This is more work for the programmer, but every network access is visible in the source. Network bottlenecks are easy to find because they are exactly the `send()` and `recv()` calls. This is the property that leads programmers of distributed-memory machines to keep communication small.

The `recv()` calls also handle synchronization. Core 0 cannot print until it has received all three partial sums, so it never prints an incomplete total. The shared-memory version has to add this ordering by hand.

### Caveats in the source code

- **Missing index.** One set of notes writes the loop body as `mySum += myArray;`; the other has `mySum += myArray[i];`. The first tries to add the array itself, not element `i`, and in C it does not compile, since a `double` cannot be incremented by an array. The correct body is `mySum += myArray[i];`.
- **Wrong type for the partial sum.** Both sets of notes declare `int pSum;` to receive a partial sum that is a `double`. Depending on how `recv()` is defined, this either truncates the value or writes 8 bytes into a 4-byte variable. The variable should be `double pSum;`, as in the code above.

## A shared-memory program

The lecture slide repeats the array sum from the message-passing version: add up `ASIZE = 1024` doubles on `NUMPROC = 4` cores. The difference is that the array now lives in shared memory. Every core can address all 1024 elements, so nobody has to distribute pieces of the array before the work starts. Each core still sums only its own quarter. What changes is how the partial sums are combined.

### The code

Below is the program from the slide, with the two defects in one transcription fixed (see the caveats further down). `myPID` is again the PID of the running core, from 0 to 3. Variables marked `shared` exist once for all cores; `mySum` is private, one copy per core.

```c
#define ASIZE 1024
#define NUMPROC 4

shared double myArray[ASIZE];   // the whole array, in shared memory
shared double allSum = 0;       // the total, in shared memory
shared mutex sumLock;           // mutual-exclusion lock (mutex) protecting allSum
double mySum = 0;               // private partial sum

for (int i = myPID*ASIZE/NUMPROC; i < (myPID+1)*ASIZE/NUMPROC; i++)
  mySum += myArray[i];

lock(sumLock);                  // start of critical section
allSum += mySum;
unlock(sumLock);                // end of critical section

barrier();                      // wait until all cores have added their sums

if (myPID == 0)
  printf("Sum: %lf\n", allSum);
```

### Which elements each core sums

`ASIZE/NUMPROC = 1024/4 = 256`, so core `myPID` starts at `myPID*256` and stops before `(myPID+1)*256`. The upper bound in the loop is exclusive:

| myPID | start = myPID*256 | loop stops before | last index summed |
|---|---|---|---|
| 0 | 0 | 256 | 255 |
| 1 | 256 | 512 | 511 |
| 2 | 512 | 768 | 767 |
| 3 | 768 | 1024 | 1023 |

The four ranges cover 0 to 1023 with no overlap. Writing the range as "`myPID*256` to `(myPID+1)*256`" (exclusive end) or as "`myPID*ASIZE/NUMPROC` to `(myPID+1)*ASIZE/NUMPROC - 1`" (inclusive end) describes the same elements.

Note: one source's prose gives each core's part as "`myPID` through `myPID + (ASIZE/NUMPROC - 1)`", which drops the multiplication by 256. For core 1 that would be indices 1 to 256 instead of 256 to 511. The code itself is correct.

### The critical section

Every core does `allSum += mySum`, which is a read, an add and a write to one shared location. If two cores interleave those steps, one update can be lost. The mutex `sumLock` turns the update into a critical section: only one core at a time can be between `lock` and `unlock`.

The order in which cores enter the critical section is not fixed. Core 2 might add its sum first on one run and last on the next. This nondeterminism does not affect correctness, because the final total is the same in any order. (Strictly, floating-point addition is not associative, so the last bits could differ between runs. The lecture does not raise this.)

The array itself needs no lock. Each core only reads it, and only its own quarter.

### Caveats in the slide code

The code as transcribed in one set of notes has two bugs; the other set prints `allSum` and marks the missing barrier with a comment.

1. **It prints the wrong variable.** Core 0 prints `mySum`, which is only its own partial sum of elements 0 to 255. It should print `allSum`.
2. **It has no barrier.** That transcription comments the `unlock` as "end critical section (barrier)", and one set of notes repeats that the exit from the critical section guarantees the summation finishes before the print. It does not. Unlocking only releases the mutex. Core 0 can finish its own quarter, add it, unlock, and reach `printf` while cores 1 to 3 are still in their loops. It then prints a partial total. A barrier, which blocks each core until all `NUMPROC` cores have arrived, is needed between the critical section and the print.

The lock gives mutual exclusion. The barrier gives ordering. The program needs both.

One set of notes also calls this "unlike the previous shared-memory version (cf. Section 12)". The previous version was the message-passing program; this topic is the first shared-memory one.

### What the comparison shows

Against the message-passing version, this program has no `send`/`recv` and no step to hand out quarters of the array, since the data is already where every core can reach it. The cores also all run the same steps. Only the final print is restricted to core 0, where the message-passing version needs a different role for core 0 and for the others. The coordination between cores is visible in the control flow as a lock and a barrier rather than as network calls. The price is that synchronization, which message passing got for free from its receives, now has to be written explicitly, and the barrier bug shows how easy it is to leave out.

## Message passing vs. shared memory

This lesson covers two ways to write a parallel program: message passing, where each core owns private memory and data moves only through explicit `send()` and `recv()` calls, and shared memory, where all cores load and store to one address space. The two array-sum programs in the previous topics are the worked examples; this topic compares the approaches.

### Comparison table

The lecture slide sets the two side by side, feature by feature:

| Feature | Message passing | Shared memory |
|---|---|---|
| Communication | Programmer: the code says what is sent, to whom, and when | Automatic: cores read and write shared variables |
| Data distribution | Manual: explicit sends and receives move data to the cores that need it | Automatic: hardware and system software bring data to wherever it is used |
| Hardware support | Simple: a NIC per node and a network | Extensive: shared or distributed memory, caching, and keeping caches consistent (the subject of the following lessons) |
| Programming: correctness | Difficult: the logic must be orchestrated by hand, which invites deadlock and wrong data distribution | Less difficult |
| Programming: performance | Difficult | Very difficult |

The two correctness and performance rows carry the main trade-off. Message passing is harder to get right, but once a message-passing program is correct, much of the performance work is already done: the programmer has had to decide every transfer, so communication is already visible and usually minimized. Shared memory is easier to get right, but a correct shared-memory program can still be slow, because the communication happens implicitly through loads, stores and cache misses that the code does not show.

### Quiz: initialize once, read everywhere

**Quiz:** One core initializes an array; every other core then reads the whole array.
1. For data distribution, does the message-passing version need MORE, FEWER, or EQUAL lines of code compared with the shared-memory version?
2. Once distribution is correct, how many lines does synchronization add (making sure the readers wait until initialization is finished)? Answer 0 or more than 0, separately for message passing and for shared memory.

**Answer:**
1. MORE. In shared memory the initialized array is already visible to every core, so distribution costs no code. In message passing the initializing core must explicitly send the array and each reader must receive it, in the right order.
2. Message passing: 0 extra lines. A core cannot receive the data before it has been sent, so the sends and receives already enforce the ordering and no extra code is needed. Shared memory: more than 0 lines. Nothing stops a reader from loading the array before the writer finishes, so the program needs explicit synchronization, such as a mutex, a flag, or a barrier.

The result generalizes. Message passing spends code on distributing data and gets synchronization for free as a side effect. Shared memory gets distribution for free and spends code on synchronization. The shared-memory sum program in the previous topic shows the same pattern: it needed a lock around the update of the shared total and, as written, was still missing a barrier.

## Shared-memory hardware and multi-threading types

A shared-memory program needs hardware on which all threads see one memory. There are three ways to get it, summarized in the lecture's overview figure.

| Type | What is shared | Threads truly run in parallel? | Examples |
|---|---|---|---|
| 1. Several cores, one physical address space | Memory, across cores | Yes, one thread per core | UMA, NUMA |
| 2. Time-sharing one core | The whole core, one thread at a time | No | Ordinary OS multitasking on a single core |
| 3. Hardware multi-threading in a core | The core's pipeline, with per-thread state in hardware | Coarse- and fine-grain: no, one thread issues per cycle. SMT: yes, several threads issue in the same cycle, sharing the core's issue slots | Coarse-grain, fine-grain, simultaneous multi-threading (SMT) |

### Type 1: multiple cores sharing an address space

Each core is an ordinary single-threaded core, and any core can issue a load or store to any memory address. The centralized organization (UMA) belongs here, and so does distributed shared memory (NUMA), where each core has a local memory slice but every core can still load or store any address. The message-passing distributed memory (cluster) of the earlier topic does not: its cores share no address space.

### Type 2: time-sharing a single core

The other extreme is one core that runs several threads by switching between them in software. Because every thread runs on the same core, they see the same physical memory without any extra effort, so shared memory comes for free. The cost is that only one thread runs at any moment. There is no real parallel execution, and little benefit from having several threads.

### Type 3: hardware multi-threading

Between the two extremes, the core itself holds state for several threads. It comes in three variants:

- **Coarse-grain multi-threading:** the core switches to another thread every few cycles. Each thread has its own copy of state such as the registers, so a switch does not have to save and restore that state to memory.
- **Fine-grain multi-threading:** the core switches thread every cycle. Switching that often needs more per-thread hardware than coarse-grain, so that the core can switch quickly enough to do it every cycle.
- **Simultaneous multi-threading (SMT):** in a single cycle, the core can issue instructions from several threads at once. Some vendors sell this as hyper-threading.

The hardware support needed grows in that order: coarse-grain needs the least, fine-grain more, and SMT the most. Whether that extra hardware pays for itself, and what each variant does to issue-slot use, is the subject of the next topic.

## Multi-threading performance and cost

The question here is what a core gains by being shared among threads, and what that sharing costs in hardware. The lecture answers it with issue-slot diagrams: each column is one cycle, each row is one of the 4 issue slots of a 4-wide out-of-order superscalar core, and a coloured box is an instruction from some thread issuing in that slot. Two threads, green and blue, have the same amount of work in every configuration below.

### No multi-threading support

Green runs first. Its slot usage is uneven:

| Cycle | Green instructions issued | Why the other slots are empty |
|---|---|---|
| 1 | 2 | No other instructions are ready |
| 2 | 1 | A data dependency holds the second one back |
| 3 | 3 | |
| 4 | 0 | Everything is waiting on dependencies or nothing was dispatched |
| 5 | 0 | Same |
| 6 | 4 | All slots used |
| 7 | some | Mix of issued and idle slots |

Over cycles 1 to 6 that is 2 + 1 + 3 + 0 + 0 + 4 = 10 of 6 x 4 = 24 slots, about 42% utilization. A single thread almost never fills the pipeline.

After cycle 7 an interrupt arrives. The OS code, drawn in red, now occupies the pipeline for several cycles while it decides which thread to run next. It picks blue, which then runs with a slot pattern much like green's.

This is time-sharing one core without hardware help. The context-switch overhead (the red cycles, plus saving and restoring thread state) is larger than any benefit, so the result is a slower version of running the two threads' work back to back as one thread. It still has a use: it lets several applications run at once, such as a game and a music player, with neither visibly stalling. Each thread's activity stays as sparse as before.

### Chip multi-processor (CMP)

A chip multi-processor (CMP) puts green and blue on two separate cores at the same time. The work finishes sooner because the two threads overlap in time, but each core still has the same sparse, mostly idle slot pattern. The price is a second physical core, so cost doubles.

### Fine-grain multi-threading

Fine-grain multi-threading keeps one core but gives each thread its own registers and adds scheduling logic that can switch threads every cycle. When green has nothing ready in a cycle, blue issues instead, so the idle cycles of one thread are filled by the other. In the diagram each cycle still holds instructions from only one thread, but far fewer cycles are wasted, and the combined work finishes faster than with no multi-threading.

Fine-grain multi-threading helps most when one thread idles for a long time, for example on a cache miss. The core can keep issuing instructions from the other thread meanwhile.

### Simultaneous multi-threading (SMT)

SMT removes the one-thread-per-cycle restriction: instructions from different threads share the slots of the same cycle. In the diagram green is the high-priority thread and blue fills whatever slots green leaves empty, so even fewer slots go idle than with fine-grain switching. Adding a third thread (magenta) fills more of the remaining gaps.

The main gain of SMT is using the issue slots an out-of-order superscalar core would otherwise leave idle. Two SMT threads on one core can make almost as much progress as two threads on two cores, at a small fraction of the cost.

### Hardware cost

Costs relative to one core with no multi-threading support:

| Configuration | Relative cost | Where the extra cost goes |
|---|---|---|
| No multi-threading | 1x | Baseline |
| CMP (two cores) | 2x | A whole second core |
| Fine-grain multi-threading | about 1.05x | A slightly more complex fetch stage that selects among per-thread program counters (PCs), and a register file holding one architectural register set per thread |
| SMT | about 1.1x | The fine-grain additions, plus logic to select instructions from several threads into the scheduling window each cycle and to track which thread an instruction belongs to at commit |

The lecture itself says only that the fetch and register-file additions cost about 5%, that SMT costs slightly more than fine-grain because of the logic that tracks which thread an instruction belongs to at commit, and that SMT performs "very, very close to a CMP" at a very small fraction of its cost. The 1.1x figure is not spoken in the lecture; it comes from the course materials. Why the extra cost is a few percent rather than another core is worked through stage by stage in SMT hardware changes below. The trade is plain: SMT gets close to CMP throughput for a small fraction of the extra hardware, provided there are idle slots to fill.

## SMT vs. dual-core quiz

This quiz compares SMT, where one core issues instructions from several threads in the same cycle, with a dual-core CMP, where each thread gets its own core. The question is which gives better performance per unit of hardware cost.

### Setup

The quiz figure shows two threads and the core they run on:

| Item | Description |
|---|---|
| Thread 1 | Mostly floating-point (FP) instructions |
| Thread 2 | Integer-only, no FP instructions |
| Core | 4-issue: up to 2 FP and 2 integer instructions per cycle |
| Option 1 | One such core with SMT, running both threads |
| Option 2 | Two such cores (dual-core), one thread per core |

**Quiz:** With one FP-heavy thread and one integer-only thread on a 4-issue core (2 FP + 2 integer slots per cycle), which configuration gives better performance per hardware cost: SMT or dual-core?

**Answer:** SMT. On the dual-core, each core is effectively 2-issue: the FP thread uses its core's FP slots and leaves the integer slots mostly idle, and the integer thread leaves its core's FP slots idle. With SMT, the two threads draw on different execution resources, so the single core can fill all 4 slots in the best case. That approaches dual-core throughput for much less hardware.

### Putting rough numbers on it

The lecture says only that SMT gives similar performance for almost half the cost of two cores. The relative costs from the previous topic (no multi-threading 1x, CMP 2x, SMT 1.1x) turn that into an illustration. Using the best-case effective issue rate per cycle as the performance measure:

| Configuration | Effective issue per cycle (best case) | Cost | Issue per unit cost |
|---|---|---|---|
| Dual-core, FP + integer threads | 2 + 2 = 4 | 2 | 4 / 2 = 2.0 |
| SMT, FP + integer threads | 2 FP + 2 integer = 4 | 1.1 | 4 / 1.1 ≈ 3.6 |

This is a best-case model; real threads do not fill every slot every cycle. It still shows why the answer is not close.

### When dual-core wins

The result depends on the workload. Replace the FP thread with a second integer-only thread:

| Configuration | Effective issue per cycle (best case) | Cost | Issue per unit cost |
|---|---|---|---|
| Dual-core, two integer threads | 2 + 2 = 4 | 2 | 4 / 2 = 2.0 |
| SMT, two integer threads | 2 (both threads share the same 2 integer slots) | 1.1 | 2 / 1.1 ≈ 1.8 |

Each dual-core core still delivers 2 integer issues per cycle. On the SMT core both threads compete for the same 2 integer slots, so the pair gets roughly single-core performance at a slightly higher cost than a plain core. Dual-core is slightly more cost-effective here.

SMT is therefore not always the better buy. It wins when the threads need different resources, as in the FP-plus-integer case, and loses its edge when they fight over the same ones. The quiz picked the extreme case where the answer is clear-cut.

## SMT hardware changes

SMT costs about 1.1x a plain core, not 2x. The reason is visible stage by stage: most of an out-of-order superscalar core does not care which thread an instruction came from, so only a few structures need a per-thread copy.

### The single-thread baseline

A single-thread superscalar core has these parts, in pipeline order:

- A program counter (PC).
- An instruction cache that fetches several instructions per cycle starting at the PC.
- A decoder that decodes several instructions per cycle.
- A renamer that reads and updates the register alias table (RAT), which maps each architectural register to the physical register or reorder buffer entry that will produce its value. Some notes expand RAT as "register allocation table"; it is the same structure.
- Reservation stations (RSes), which hold renamed instructions until their operands are ready and then dispatch them to the execution units.
- A reorder buffer (ROB), which keeps instructions in program order and marks the next one to commit.
- An architectural register file (ARF), written when an instruction commits; results are also broadcast back to the RSes.

### What SMT adds

The lecture figure shows this baseline in light blue with the SMT additions in dark blue. The table gives the same information in text, for a core running two threads.

| Stage | Change for SMT | Duplicated per thread? |
|---|---|---|
| Fetch | Extra PC, plus logic to choose which PC to fetch from | PC: yes |
| Decode | None; the decoder does not care which thread an instruction belongs to | No |
| Rename | Renamer logic unchanged; one RAT per thread | RAT: yes |
| RSes, dispatch, execute | None; after renaming, instructions name distinct physical registers, so RSes and execution units are shared | No |
| ROB | Either one ROB per thread or one shared, interleaved ROB | Usually no |
| Commit | One ARF per thread, with its own write path at commit and its own read ports, because operand values that come from the ARF travel with the instruction and zero in thread 0 is not zero in thread 1 | ARF: yes |

**Fetch.** With two PCs there are two ways to fill a fetch cycle: fetch half the width from each PC every cycle, or fetch the full width from one PC per cycle, choosing a PC each cycle. The second is fine-grain switching at the front end of an SMT core, and real processors typically do it this way. Mixing of threads still happens later, in the RSes.

**Rename.** Each thread has its own architectural registers, so each needs its own RAT. The renaming logic itself works as it does for one thread. Once renamed, an instruction from thread 0 and one from thread 1 refer to different physical registers, which is why everything downstream can be shared without confusion.

**ROB.** There are two options:

- A separate ROB per thread, each with its own commit point, so each thread commits in its own program order. The ROB is large and complex, so duplicating it is rare.
- One shared ROB with instructions from all threads interleaved in the order they entered. Commit is in that combined order, so a finished instruction of one thread can wait behind an older, unfinished instruction of another thread. This costs a little performance but is much simpler to build, and it is the common choice in practice.

**Commit.** Each thread needs its own ARF, because committed state is per-thread architectural state.

### Why the cost is modest

Most of the added complexity sits in the extra PCs with their fetch-select logic and in the stages just before the RSes, where the per-thread RATs live; the per-thread ARFs at commit are the other copy. The expensive parts of the core (the instruction and data caches, the RSes, the wakeup and result broadcast, the execution units, and usually the ROB) are not duplicated. Adding a thread therefore adds an increment of cost rather than doubling it for two threads or tripling it for three. This is what puts SMT at roughly 1.1x against 2x for a second core.

Note: one source writes "registration stations" for reservation stations; it is a typo, and the structure is the reservation station.

## SMT, data cache, and TLB

SMT lets several threads issue loads and stores in the same cycle, all into one shared data cache (D$). That works only if the cache and the translation look-aside buffer (TLB), which maps virtual page numbers to physical frame numbers, can tell whose address they are looking at. Two threads in different processes can use the same virtual address for different physical data. The three common cache organizations handle this differently.

### VIVT: the cache cannot tell threads apart

A virtually indexed, virtually tagged (VIVT) cache uses the virtual address for both the set index and the tag. The figure shows the virtual address going straight into the D$ and data coming out; the TLB is not on the hit path.

With SMT, thread 0 and thread 1 may send the same virtual address in the same window of cycles, meaning different physical locations. The cache has no notion of which thread sent the address, so a tag match from one thread's line can satisfy the other thread's access. The result is a hit that returns the wrong data. For example, both threads keep a stack at the same virtual address. One thread pushes a value and the other pops from what it believes is its own stack, and gets the first thread's value.

A coarse-grain multi-threaded core with a VIVT cache can get away with this by flushing the cache on each thread switch, so only one address space is ever resident. Under SMT there is no switch point: instructions from several threads are in flight in the same cycle, and flushing would discard the live state of every other thread. Flushing is not an option, so VIVT and SMT do not mix without extra tagging.

### VIPT and PIPT: make the TLB thread-aware

In a virtually indexed, physically tagged (VIPT) cache, the index bits come from the virtual address (in practice from the page offset, which is the same in virtual and physical addresses). The cache reads out the physical tag stored in the indexed set, and in parallel the TLB translates the virtual page number. The access hits only if the stored physical tag equals the TLB's physical frame number.

Since the final check is on physical addresses, the cache itself needs no thread information. The burden moves to the TLB: it must return the translation for the right thread. The fix is to add a thread ID (TID) field, one bit for two threads, to each TLB entry, and to pass the requesting thread's TID into every lookup. An entry matches only if both the virtual page number and the TID match. The figure shows two threads' addresses entering a TLB whose entries carry a TID column, with the resulting physical frame number feeding the tag comparison in the D$:

| TLB entry field | Purpose |
|---|---|
| TID | which thread (address space) owns the translation |
| virtual page number | matched against the request's page number |
| physical frame number | compared with the cache's physical tag |

This holds for VIPT only if the cache has no aliasing, that is, the index bits lie entirely within the page offset. If some index bits came from the virtual page number, two virtual addresses for the same physical line could land in different sets, a problem that exists with or without SMT.

A physically indexed, physically tagged (PIPT) cache translates first and uses the physical address for everything, so aliasing does not arise; it is correct under SMT as long as the TLB that feeds it is thread-aware in the same way.

| Cache type | Works with SMT? | Requirement |
|---|---|---|
| VIVT | no | would need per-thread tags; flushing is not feasible |
| VIPT (no aliasing) | yes | thread-aware TLB (TID per entry, TID in lookup) |
| PIPT | yes | thread-aware TLB |

Note: one source says the VIPT cache is accessed with "the input physical address" and calls the TLB a "thread look-aside buffer". The cache is indexed with the virtual address; only the tag is physical, and the TLB is the translation look-aside buffer.

## SMT and cache performance

With SMT, all threads active on a core share that core's cache. The figure shows two threads feeding one data cache. This sharing helps in one way and hurts in another.

### The benefit: fast data sharing

When one thread writes data that another thread reads, the data is already in the shared cache:

```
Thread 0: SW A    (store word to address A)
Thread 1: LW A    (load word from A: hits in the shared cache)
```

Thread 1 gets a cache hit and does not have to go to memory.

### The cost: shared capacity and associativity

The threads also share the cache's capacity and its associativity (the ways in each set). Let WS(T) be the working set of thread T, the data it touches repeatedly, and WS(T0, T1) the part both threads share. The cache thrashes, with sustained misses as each thread evicts the other's data, when

```
WS(T0) + WS(T1) - WS(T0, T1) > size(cache)
```

The subtraction counts shared data once, so the left side is the combined footprint. Threads that share most of their data have a small combined footprint and suffer less.

The bad case is when each thread fits alone, WS(T0) < size(cache), but the pair does not. Run one at a time, each thread hits in the cache. Run together under SMT, both thrash, and SMT is then usually significantly worse than running the threads one after the other. The source describes this case as "under-utilization" of the cache; the actual problem is the combined working sets overflowing a cache that each would fit alone.

SMT pays off only when the gain from overlapping the threads' execution is larger than the cost of the extra cache misses.

### Quiz: scheduling by working set

The figure for this quiz lists three programs and their working sets.

| Program | Working set (kilobytes, KB) |
|---|---|
| A | 10 KB |
| B | 4 KB |
| C | 1 KB |

The core supports 4 simultaneous threads and has an 8 KB level 1 (L1) data cache.

**Quiz:** In what order should the programs run? (a) A, B and C together; (b) A and B together, then C; (c) A alone, then B and C together; (d) A and C together, then B; (e) A, then B, then C, one at a time.

**Answer:** (c). Check each combined footprint against the 8 KB cache, treating the programs as sharing no data:

| Option | Combined working set | Fits in 8 KB? |
|---|---|---|
| A + B + C | 10 + 4 + 1 = 15 KB | no |
| A + B | 10 + 4 = 14 KB | no |
| A + C | 10 + 1 = 11 KB | no |
| B + C | 4 + 1 = 5 KB | yes |

A alone needs 10 KB, which exceeds 8 KB, so A misses no matter what runs beside it. A misses no matter what, so it should take that cost alone. Pairing A with B or C would make B or C miss as well, since the pair no longer fits in 8 KB. Running A alone confines the damage to A. B and C together need 5 KB, which fits, so they gain from SMT overlap without thrashing. Option (e) avoids thrashing too, but it gives up that overlap for B and C. The source's explanation says the cache capacity "exceeds" what all three programs need; it is the reverse, since 15 KB of working sets exceed the 8 KB cache.
