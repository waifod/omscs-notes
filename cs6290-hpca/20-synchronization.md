# Lesson 20 - Synchronization

## Why synchronization: the letter-counting race

This lesson is about how cores and threads working on the same program coordinate, and how to make that coordination cheap. The motivating example shows what goes wrong without it.

### The setup

Two threads count how often each letter appears in a document. Thread A takes the first half, thread B the second half, and their counts are combined at the end. In the code below both threads update the per-letter counts in one shared array `Count`, which is where the trouble comes from. Both threads run the same four MIPS (Microprocessor without Interlocked Pipeline Stages) instructions for each letter (`LW` is load word, `ADD` is add, `SW` is store word):

```mips
LW  L, 0(R1)      # load the next letter from the document into L
LW  R1, Count[L]  # load the current count for that letter from memory into R1
ADD R1, R1, 1     # increment the count
SW  R1, Count[L]  # store the new count back to memory
```

Each thread has its own registers, so thread A's `R1` and thread B's `R1` are different registers. The lecture figure for this example shows the two threads side by side, each running this code on its half of the document, with both pointing at the same `Count[L]` entry.

A few caveats about the source code, none of which change the argument:

- The original figure writes `R` instead of `R1` in the later instructions; the accompanying text uses `R1` throughout.
- The original comments say the count load loads "into memory" and the store "loads" the new count back. The second instruction loads from memory into `R1`; the fourth is a store.
- `R1` does double duty: it is the base register for the letter pointer in `0(R1)` and also holds the count. The count load overwrites the pointer, so as written the loop cannot find the next letter. The source of this code does not mention it. Real code would use a separate register for the count.
- One source writes `ADD R1, R1, 1`; with an immediate operand the MIPS instruction is `ADDI`, as the other source writes it.

### The race

As long as the two threads are working on different letters, they touch different `Count` entries and nothing goes wrong. The trouble starts when both meet the same letter at about the same time, say `'A'`, whose count is currently 15:

| Step | Thread A | Thread B | `Count['A']` in memory |
|---|---|---|---|
| 1 | load count: R1 = 15 | load count: R1 = 15 | 15 |
| 2 | increment: R1 = 16 | increment: R1 = 16 | 15 |
| 3 | store 16 | store 16 | 16 |

Two occurrences of `'A'` were seen, so the count should be 15 + 2 = 17. Memory holds 16: one increment was lost, and the counter went up by 1 instead of 2.

### The fix in principle

The load, increment and store (instructions 2 to 4) on the same entry must run one thread at a time. If thread A finishes its store of 16 first, cache coherence makes thread B's load return 16, and B stores 17. The order is irrelevant: if B goes first, A reads 16 and stores 17, and the final value is the same.

A stretch of code that threads must execute one at a time is called an atomic section, or critical section. Synchronization is the extra code that enforces this. Coherence alone is not enough: it guarantees that a thread sees the latest stored value, but here both threads loaded before either stored, so there was no newer value to see yet.

## Mutual exclusion locks and the lock variable

The letter-counting race from the previous topic has a fix: the load, increment and store of `Count[L]` must form a critical section, and only one thread may be inside it at a time. The synchronization type that enforces this is called mutual exclusion, or simply a lock.

### Lock and unlock around the critical section

The first lecture figure marks the critical section in the counting code: the three instructions that load the count for letter `L`, increment it and store it back. The second figure wraps that section in an explicit `lock` before it and an explicit `unlock` after it. The lock is named `CountLock[L]`, so each letter has its own lock and threads counting different letters do not block each other.

```mips
LW     L, 0(R1)        # load word: the next letter
lock   CountLock[L]    # enter the critical section
LW     R2, Count[L]    # load word: the count for L
ADDI   R2, R2, 1       # increment it
SW     R2, Count[L]    # store word: the new count
unlock CountLock[L]    # leave the critical section
```

The code uses `ADDI` and a separate count register `R2`, for the reasons given in the caveats under the letter-counting example.

At any moment `CountLock[L]` is either open or closed:

| Lock state | What an arriving thread does |
|---|---|
| Open | Acquires the lock, which closes it to everyone else, and enters the critical section |
| Closed | Spins (keeps checking) until the lock opens again |

The thread that holds the lock runs the critical section and calls `unlock` on the way out. The lock is then open, and another waiting thread can acquire it.

A lock guarantees one thing: no two threads execute the protected code at the same time. It does not impose any order. Whichever thread manages to acquire the lock first goes first, and the next holder is whoever wins the next race. For counting this is fine, since the final total is the same in either order. Code that needs a particular order needs a different mechanism.

### What the lock variable is

**Quiz** (lecture quiz slide, shown with its answers): In the fragment

```c
lock(CountLock[L]);
count[L]++;
unlock(CountLock[L]);
```

what is `CountLock[L]`?
- (a) Just another location in shared memory
- (b) A location in a special synchronization memory
- (c) A special variable without a memory address

**Answer:** (a). A lock is an ordinary variable. It has a memory address, and it can be loaded, stored and modified like any other value in shared memory. There is no separate synchronization memory and nothing exotic about its storage. What makes it a lock is how `lock()` and `unlock()` use it, which is where the difficulty lies.

That difficulty is the subject of the next topic: because the lock is an ordinary memory location, a straightforward `lock()` that reads it and then writes it can be raced by two threads exactly the way the counter was.

## The naive lock and the options for implementing lock()

### A first attempt in C++

The obvious way to write a lock uses an ordinary integer as the lock variable. The integer stands in for a location in shared memory, which is all a lock variable is. Two values matter: 0 means unlocked and 1 means locked.

```cpp
typedef int mutex_type;

void lock_init(mutex_type &lock_var) {
  lock_var = 0;
}

void lock(mutex_type &lock_var) {
  while (lock_var == 1);   // spin while the lock is held
  lock_var = 1;            // take the lock
}

void unlock(mutex_type &lock_var) {
  lock_var = 0;
}
```

- `lock_init()` starts the lock in the unlocked state (0).
- `lock()` spins in the `while` loop as long as the lock reads 1. When it reads 0, the loop exits and the thread writes 1, which claims the lock before it enters the critical section.
- `unlock()` writes 0 when the thread leaves the critical section.

Cache coherence does the signaling. When the holder's `unlock()` writes 0, the threads spinning in `lock()` eventually see the new value in their own caches, and one of them can go on to acquire the lock.

### Why it fails

The check and the set are two separate steps, and nothing stops two threads from interleaving them. Take two threads that both reach the `while` test while `lock_var` is 0:

| Step | Thread 1 | Thread 2 | `lock_var` |
|---|---|---|---|
| 1 | reads 0, leaves the loop | | 0 |
| 2 | | reads 0, leaves the loop | 0 |
| 3 | writes 1 | | 1 |
| 4 | | writes 1 | 1 |
| 5 | in critical section | in critical section | 1 |

Both threads believe they own the lock, and both are inside the critical section at once. This is the counting race from the start of the lesson, moved into the lock itself.

For `lock()` to be correct, testing `lock_var` and setting it to 1 must happen as one atomic operation. No other thread may write the variable between the test and the set. That produces an awkward circularity: the lock exists to protect a critical section, and the lock needs a critical section of its own. Locks seem to need locks.

### The "magic" lock

Assume, for a moment, a pair of primitives `lock_magic()` and `unlock_magic()` that somehow make whatever runs between them atomic. With them, `lock()` becomes a retry loop:

```cpp
void lock(mutex_type &lock_var) {
Wait:
  lock_magic();
  if (lock_var == 0) {     // lock is free
    lock_var = 1;          // take it
    unlock_magic();
    goto Exit;
  }
  unlock_magic();          // lock was busy: release the magic and retry
  goto Wait;
Exit:
  ;
}
```

Each pass takes the magic, tests the lock, and either claims it and leaves, or gives up the magic and tries again. Because the test and the set happen inside the magic region, the interleaving in the table above cannot occur. The magic must be released on both paths; leaving it held after a successful acquire would block every other thread from even testing the lock.

One source writes `Exit:` immediately before the closing brace. Before C23 and C++23, a label had to be followed by a statement, so that does not compile under older compilers; the version above adds an empty statement (`;`) after the label, which is valid under every standard.

Note: one source drops the `unlock_magic()` call on the success path, so the thread jumps to `Exit` while still holding the magic. That is a bug for the reason given above; the other source releases it before `goto Exit`, which is correct.

### The real options

There is no magic, so the hardware or the software has to supply the atomicity some other way. Two options exist:

1. **Lamport's bakery algorithm**, or a similar algorithm, builds a correct lock from normal loads and stores only. It works, but it is complicated and costs tens of instructions per acquisition, which makes the lock slow.
2. **Special atomic instructions** that read and write memory in a single indivisible step. The read and the write happen in one instruction, so no other thread can write the lock between them; the test may be done by the instruction itself or in software on the value it read.

The rest of the lesson takes the second route. The next topic covers the first such instruction, atomic exchange.

## Atomic read-write instructions and atomic exchange

The naive lock failed because its test (`lock_var == 0`) and its set (`lock_var = 1`) were two separate steps, and another thread could slip in between them. The hardware fix is an instruction that does both steps as one indivisible operation.

**Quiz:** To implement locks easily, without resorting to a complicated algorithm, which property must an atomic instruction have?
1. A load instruction (reads memory)
2. A store instruction (writes memory)
3. An instruction that both reads and writes memory
4. An instruction that does not access memory at all

**Answer:** Option 3. The lock step `if (lock_var == 0) lock_var = 1;` needs a read (the test) and a write (the set). A load alone cannot claim the lock, a store alone cannot check whether it is free, and an instruction that never touches memory cannot see the lock at all.

### Types of atomic instruction

The lecture slide on atomic instructions lists two kinds: atomic exchange and test-and-write. The lecture and the text both count three main types, the third being load linked / store conditional (LL/SC); the lecturer introduces it in the video after test-and-write. These do not disagree; the slide shows the first two, and LL/SC gets its own topic later. Test-and-write is covered in the next topic.

### Atomic exchange

The exchange instruction (EXCH) swaps the contents of a register and a memory location in one atomic step:

```mips
EXCH R1, 78(R2)    # R1 <-> Mem[78 + R2]
```

It is addressed like `LW` or `SW`, with a base register plus offset, but it performs the load and the store together.

Note: one source describes EXCH as swapping "the contents of the two registers". The operand `78(R2)` is a memory address, so the swap is between register R1 and memory, as the other source says.

A lock built on exchange:

```c
R1 = 1;
while (R1 == 1)
  EXCH R1, lock_var;
```

The thread keeps offering a 1 to `lock_var` and looks at what comes back.

| Case | Before EXCH | After EXCH | Loop |
|---|---|---|---|
| Lock free | R1 = 1, lock_var = 0 | R1 = 0, lock_var = 1 | exits; lock acquired |
| Lock held | R1 = 1, lock_var = 1 | R1 = 1, lock_var = 1 | repeats |

When the lock is free, the same instruction that reads the 0 also writes the 1, so no other thread can see the 0 in between. If two threads exchange at nearly the same moment, the exchanges are serialized: the first gets the 0, and the second gets the 1 the first one left behind, so it keeps spinning. When the lock is held, the swap replaces a 1 with a 1, which changes nothing in value.

### Drawback

Changing nothing in value still counts as a write. EXCH writes the lock location on every attempt, including every iteration in which another thread holds the lock. With several threads spinning, each EXCH needs the block in exclusive state, so the block moves from cache to cache and every write invalidates the other copies. Waiting threads generate this traffic for no useful purpose. The next topic's test-and-write instructions avoid the writes while the lock is busy. The topic on locks and coherence traffic then traces the cost through the coherence states, and the test-and-atomic-op lock after it removes it by waiting on ordinary loads.

## Test-and-write and test-and-set

Atomic exchange writes the lock on every attempt, even while another thread holds it. Test-and-write is the second family of atomic instructions and targets that drawback. Each instruction in the family reads (tests) a memory location and writes to it only if the value meets some condition. If the condition fails, the instruction leaves memory alone.

### Test-and-store word (TSTSW)

The representative instruction is test-and-store word (TSTSW). The memory operand is a register plus an offset, as in a normal load or store:

```mips
TSTSW R1, 78(R2)
```

It behaves as follows:

```c
if (Mem[78 + R2] == 0) {   // lock is free
  Mem[78 + R2] = R1;       // write R1 into the lock
  R1 = 1;                  // report success
} else {
  R1 = 0;                  // lock busy: no write, report failure
}
```

The test is "is the lock free", meaning equal to 0. On success the instruction writes the old contents of R1 into the lock and then sets R1 to 1. On failure it only sets R1 to 0.

Note: one source describes TSTSW as writing "a value 1" to the lock. The code writes whatever R1 holds. The two agree only when R1 is set to 1 before the instruction, which is what the lock loop below does.

A lock built on TSTSW sets R1 each time through the loop:

```c
do {
  R1 = 1;                  // value to store if the lock is free
  TSTSW R1, lock_var;
} while (R1 == 0);         // R1 == 0 means the lock was busy; retry
```

When the loop exits, R1 is 1 and `lock_var` is 1, so this thread owns the lock. One source spells the instruction "TESTSW" once; it is the same instruction.

The lecture slide for this part shows this spin loop together with its coherence behavior, described next.

### Why this helps coherence traffic

While the lock is busy, TSTSW's test fails every time, so the waiting threads only read `lock_var`. Reads do not invalidate anything. Each waiter keeps a shared cached copy and spins on it locally, and no invalidation broadcasts cross the bus. When the holder calls `unlock()`, its write to `lock_var` invalidates the shared copies; the waiters miss, reread, and one of them passes the test and writes. Coherence traffic for the lock therefore happens only when the lock is released and acquired, not on every failed attempt. That is the improvement over atomic exchange, which writes, and so invalidates, on each try.

This analysis treats a failed TSTSW as a plain read. Whether a real cache handles it that way depends on the design; the lecture assumes it does.

### Test-and-set (TSET) quiz

Test-and-set (TSET) is defined similarly, except that it writes the constant 1. It takes a register and a general address `Addr` (again usually a register plus an offset):

```c
// TSET R1, Addr
if (Mem[Addr] == 0) {
  Mem[Addr] = 1;     // always writes the constant 1
  R1 = 1;
} else {
  R1 = 0;
}
```

Unlike TSTSW, which writes whatever R1 holds, TSET always writes 1, so the lock loop does not need to set R1 to 1 before each attempt.

The quiz slide shows a `lock()` skeleton with one blank line inside the loop, with the answer filled in.

**Quiz:** What instruction completes this `lock()`?

```cpp
lock(mutex_type &lock_var) {
  R1 = 0;
  while (R1 == 0) {
    // ?
  }
}
```

**Answer:** `TSET R1, lock_var`. TSET writes only when `lock_var` is 0. If it reads 1, the lock is held, so it writes nothing, R1 becomes 0, and the loop retries. When it finds 0, R1 becomes 1 and the loop exits.

R1 is 0 on entry and stays 0 after each failed TSET, so the loop keeps retrying. A successful TSET writes 1 into `lock_var` and sets R1 to 1, which ends the loop. Because TSET writes the constant 1, starting with R1 = 0 is safe.

### The remaining problem

TSTSW fixes the constant writes, but it is an odd instruction: it is neither a pure load nor a pure store. It has to read, decide, and maybe write within a single instruction, which is awkward to fit into a processor pipeline. A designer would rather have operations that behave like an ordinary load and an ordinary store and still give atomicity. That is the motivation for the third type, LL/SC, covered next.

## Load linked / store conditional

### Why split the atomic instruction

Exchange and test-and-write both read and write memory in one instruction. That is awkward for a pipeline. In the classic five-stage pipeline, a load goes through fetch (F), decode and register read (D/R), address computation (A), memory access (M) and register write-back (W). Stage M does one memory access per cycle, so an instruction that must read, check and then write cannot finish there. The fix would be to stretch M into two, three or more stages by adding stages after it (one source, which names the stages Fetch, Decode, ALU, Mem and Write, calls the extra ones Mem2 and Mem3). The lecture figure shows the five stages with the atomic instruction needing more than one access in M. The longer pipeline would slow every instruction, not only the rare atomic.

LL/SC avoids this by splitting the atomic operation into two instructions, each of which looks like an ordinary load or store to the pipeline:

- **Load linked (LL):** a normal load (like `LW`) that also saves the address it loaded from in a special *link register*.
- **Store conditional (SC):** checks whether its computed address matches the link register. If it does, SC performs a normal store (like `SW`) and puts 1 in its register. If not, SC stores nothing and puts 0 in its register.

Together the pair behaves as one atomic read-modify-write, with the link register tying them together.

### Where the atomicity comes from

The processor snoops writes to the linked address, using the same cache coherence machinery as Lesson 19. If another core writes that address between this core's LL and SC, the link register is cleared to 0. The SC's address then no longer matches, so the SC fails and reports 0. The lecture figure shows exactly this sequence: core A does LL, core B writes the variable, coherence clears A's link register, and A's SC fails. The same slide also shows the `Try:` increment loop given below.

LL and SC are each atomic by themselves. No extra "sub-lock" is needed around either one, which is what breaks the "locks need locks" circularity from earlier in the lesson.

Note: one source says LL finds `lock_var` "in the appropriate state (i.e., `1`)". Everywhere else in the lesson a free lock is 0 and a held lock is 1, so the free state here should be 0.

### LL/SC without a lock

For a simple critical section, LL/SC can be applied to the shared variable directly. The sequence

```c
lock(...);
var++;
unlock(...);
```

becomes

```c
Try:
  LL R1, var;
  R1++;
  SC R1, var;
  if (R1 == 0)
    goto Try;
```

If several threads run this at once, the first one to reach its SC with an intact link succeeds and gets 1 back. Its store invalidates the others' links, so their SCs fail with 0 and they retry, now loading the updated value. The increment happens once per thread, with no lock variable at all.

Note: one source describes the threads as competing "for `R1`". R1 is a private register in each thread; what they compete for is a successful SC to `var`.

The caveat: this works for a read-modify-write of one variable. A critical section that updates several variables cannot be covered by one LL/SC pair, so it still needs a real lock. LL/SC can still be used to build that lock, without the complicated algorithms from earlier. The next quiz does exactly that.

### Quiz: lock() with LL/SC

**Quiz:** Complete this `lock()` so that on exit the caller holds `lock_var` exclusively (R1 is 1 on exit). `LINK` is the link register.

```mips
try_lock:
  MOV R1, 1
  LL  R2, lock_var
  SC  R1, lock_var
  # which branches go here?
```

`MOV R1, 1` puts 1 in R1. `BEQZ` and `BNEZ` branch to the label if the register is equal to zero or not equal to zero.

| Option | Instructions |
|---|---|
| 1 | `BEQZ R1, try_lock` |
| 2 | `BEQZ R2, try_lock` |
| 3 | `BNEZ R2, try_lock` then `BEQZ LINK, try_lock` |
| 4 | `BNEZ R2, try_lock` then `BEQZ R1, try_lock` |
| 5 | `BNEZ R2, try_lock` then `BNEZ LINK, try_lock` |

**Answer:** Option 4. Two things must both be true to leave. First, LL must have seen the lock free: R2 holds the old value of `lock_var`, so a non-zero R2 means someone holds it, and `BNEZ R2` retries. Second, the SC must have succeeded: SC returns 0 in R1 on failure, so `BEQZ R1` retries. The three outcomes:

| R2 (lock seen by LL) | R1 (SC result) | Result |
|---|---|---|
| non-zero (busy) | any | retry |
| 0 (free) | 0 (another thread wrote first) | retry |
| 0 (free) | 1 (store succeeded) | lock acquired, exit |

Option 1 checks only the SC; if the lock is held, SC still succeeds (it writes 1 over 1) and the thread leaves without owning the lock. Option 2 retries exactly when the lock was free, which is backwards. Options 3 and 5 branch on `LINK`, but the link register is hidden from the program; only LL and SC use it, implicitly.

Note: one source's quiz heading writes "Load Linked (LC)" for LL, and its explanation says "if `R1` fails to store `0` via SC". The correct reading is that SC returns 0 in R1 when the store fails.

## Locks and coherence traffic: spinning on exchange

With the three kinds of atomic instruction in hand, the next question is what spinning on them costs. Exchange is the simplest case. A lock is a shared variable, so every lock operation is also a cache coherence event. The coherence protocols from Lesson 19 decide where the block holding `lock_var` lives and what each access costs. The choice of lock implementation therefore determines bus traffic, power and, indirectly, how fast the program runs.

### The setup

The lecture figure shows three cores, numbered 0 to 2, each with a private cache, connected by a shared bus. Each core runs the EXCH spin lock from earlier in the lesson.

The cores take turns issuing `EXCH`, in this order:

| Step | Cache 0 | Cache 1 | Cache 2 |
|---|---|---|---|
| S1 | `EXCH R1, lock_var` | | |
| S2 | | `EXCH R1, lock_var` | |
| S3 | | | `EXCH R1, lock_var` |
| ... | ... | ... | ... |
| SN | `lock_var = 0` (unlock) | | |

### Step by step

- **S1.** `lock_var` is 0. Core 0's `EXCH` reads the 0 into `R1` and writes 1 into `lock_var`, so core 0 holds the lock and leaves its loop. Because `EXCH` writes, cache 0 must own the block: it is in the modified (M) state in cache 0 and invalid (I) in caches 1 and 2.
- **S2.** Core 1 wants the lock. Its `EXCH` swaps its `R1 = 1` with `lock_var = 1`; both values stay 1, so core 1 does not get the lock and keeps spinning. The swap is still a write, though, so cache 1 must take the block in M. Cache 0's copy is invalidated and the block moves over the bus from cache 0 to cache 1.
- **S3.** Core 2 does the same. Its `EXCH` writes 1 over 1, and the block moves in M from cache 1 to cache 2.
- **S4 to SN-1.** As long as core 0 is in its critical section, the waiting cores keep issuing `EXCH`. Each one is a write that pulls the block, in M, into the writer's cache. The block bounces among the caches many times, and not one of these transfers acquires anything, because the value being swapped in and out is always 1.
- **SN.** Core 0 leaves the critical section and stores `lock_var = 0`. It is a write, so the block comes back to cache 0 in M.
- **After SN.** The next waiter to issue `EXCH`, say core 1, now reads the 0 and acquires the lock. Its write moves the block to cache 1 in M, and the useless bouncing starts again with the remaining waiters.

Note: one source describes S2 as a "transfer of the lock to cache 1" in which "cache 0 writes to `lock_var`". The lock stays with core 0 throughout. What moves is the cache block, and the write that moves it is core 1's `EXCH`, not a write by cache 0.

### What it costs

Two costs follow, and they compound.

1. **Power.** Every block transfer is a bus transaction plus an invalidation, and each one costs energy. With every waiter spinning, the bus carries a stream of transfers for the whole time the lock is held, all of them wasted.
2. **Lost useful work.** The interconnect is shared. The one core doing useful work, the lock holder, still has its own cache misses inside the critical section, and those requests now queue behind the waiters' traffic. The holder runs slower, so it holds the lock longer, so the waiters spin longer. The waiting cores do nothing useful and slow down the core that is.

The root cause is that atomic exchange writes on every attempt, even when the lock is plainly busy. A write needs exclusive ownership of the block, and ownership of one block can only be in one cache at a time. A lock that waits by reading instead of writing avoids this. Test-and-write already waits by reading, but it is awkward to pipeline; the next topic gets the same effect from ordinary loads plus exchange or LL/SC.

## Test-and-atomic-op lock, its LL/SC form, and unlock()

The plain exchange spin lock from the previous topic has one habit that ruins it: every waiting core issues `EXCH` over and over, and every `EXCH` is a write. The test-and-atomic-op lock fixes this by splitting waiting from acquiring. A waiter spins on ordinary loads while the lock is busy and tries the atomic operation only after it has seen the lock free.

### The code

Original, repeated atomic op:

```c
R1 = 1;
while (R1 == 1)
    EXCH R1, lock_var;
```

Improved, test-and-atomic-op:

```c
R1 = 1;
while (R1 == 1) {
    while (lock_var == 1);   // ordinary loads while busy
    EXCH R1, lock_var;       // atomic attempt once it looks free
}
```

The inner loop only reads. When it sees `lock_var == 0`, the core still has to use `EXCH`, not a plain store of 1: between the read and the store another waiter may have grabbed the lock, and only an atomic read-write tells the core whether it won. If the exchange returns 1, someone else got there first, and the core goes back to spinning on loads. The exchange is now only the final, safe step of acquisition.

Note: one source restates the original loop as `while(R1 = 1)`, an assignment. That is a typo for `while(R1 == 1)`; as written in C it would loop forever.

### Coherence behaviour

The figure for this part shows three cores, caches 0 to 2, on a shared bus, each running the improved loop in turn, with the same sequence as before:

| Step | Cache 0 | Cache 1 | Cache 2 |
|---|---|---|---|
| S1 | `EXCH`, acquires lock | | |
| S2 | | test loop (spins on loads; `EXCH` only after release) | |
| S3 | | | test loop (spins on loads; `EXCH` only after release) |

The block states, using a protocol with an owned (O) state, go like this:

1. S1: cache 0 acquires the lock. The block holding `lock_var` is M in cache 0 and I in caches 1 and 2.
2. S2: cache 1 reads `lock_var`. It gets a copy in shared (S) state; cache 0 supplies the data and moves to O. Cache 1 sees 1 and keeps spinning, but every further load now hits in its own cache. No bus traffic.
3. S3: cache 2 does the same: one miss to get the block in S, then local hits.

Note: one source says in S3 that "cache 1 attempts to acquire the lock"; from the table and the rest of the sentence it is cache 2.

While cache 0 holds the lock, the two waiters generate nothing on the bus. The lock holder effectively has the interconnect to itself, so its own cache misses inside the critical section are served quickly. Waiting costs energy only for local cache hits, which are cheap compared with bus transactions.

The traffic does not vanish entirely. When cache 0 releases the lock by writing 0, that write invalidates the shared copies. Both waiters miss, re-read, see 0, and race with `EXCH`; one wins, the loser goes back to spinning on its new local copy. The bursts are confined to these short handover periods.

Note: one source says this "eliminates nearly all coherence traffic". That is fair for the time the lock is held, but it omits the burst at each release, when every waiter re-reads and competes. The other source describes it correctly.

### The LL/SC version

**Quiz:** The LL/SC lock from earlier is:

```mips
try_lock:
    MOV  R1, 1
    LL   R2, lock_var
    SC   R1, lock_var   # A
    BNEZ R2, try_lock   # B
    BEQZ R1, try_lock   # C
```

Reorder A, B and C so that it becomes a test-and-atomic-op lock.

**Answer:** B, A, C.

```mips
try_lock:
    MOV  R1, 1
    LL   R2, lock_var
    BNEZ R2, try_lock   # busy: retry without writing
    SC   R1, lock_var   # looks free: attempt the store
    BEQZ R1, try_lock   # SC failed: retry
```

Why: the point is not to write until the lock looks free. If `LL` loads 1, the branch goes straight back without an `SC`. In that case `LL` behaves as a normal load that hits in the local cache, so waiting causes no traffic. Only when `LL` loads 0 does the `SC` run, and the final branch checks that the `SC` returned 1, meaning the lock was actually acquired and nobody wrote `lock_var` in between.

### unlock()

**Quiz:** Which instruction sequence implements `unlock()` for this lock?

- (a) `SW 0, lock_var` (a normal store)
- (b) `LL`, check that the value is 1, then `SC`
- (c) additional atomic instructions are required

**Answer:** (a), a plain store:

```c
void unlock(mutex_type &lock_var) {
    SW 0, lock_var;
}
```

Why: `lock()` needs atomicity because many threads compete; it must check that the lock is free and then make sure it, and nobody else, took it. `unlock()` has no competition: only the holder ever calls it, and only the holder ever writes 0. Waiters may still write 1 with a failed `EXCH`, but that write is atomic and leaves the value unchanged, so a plain store of 0 is enough.

## Barrier synchronization: purpose and counter-plus-flag design

A lock lets one thread at a time into a critical section. A barrier makes every thread wait until all of them have reached the same point.

### The problem

A program often has a parallel section in which several threads do independent work at the same time. The lecture figure shows a few threads running side by side, then all of them converging on one line labeled as the barrier, after which the combined result is used.

The standard example is summing a shared array. The array is cut into sub-arrays, one per thread, and each thread adds up the numbers in its own sub-array. The total is only meaningful once every thread has finished its part. Two follow-ups are possible:

| After the parallel section | What must hold first |
|---|---|
| One thread, for example thread 0, forms the total and runs `print(sum)` | Every thread has finished adding up its own part |
| All threads use the total | Every thread has finished its own part before any thread uses the total |

In both cases something has to guarantee that the work is complete before the result is touched. That something is the barrier.

### Definition

A barrier is a global wait: every thread must arrive at the barrier before any thread is allowed to leave it. A thread that arrives early stops and waits. When the last thread arrives, all of them proceed. Arrival is per thread; departure is allowed only once everyone has arrived, though each waiting thread actually leaves when it next checks.

### The two-variable design

A barrier is usually built from two shared variables:

- **Counter.** Counts how many threads have arrived. Each thread increments it on arrival.
- **Flag.** Set when the counter reaches the total number of threads, that is, when `counter == N`. The thread whose arrival completes the count sets the flag ("all have arrived"); every other thread spins on the flag until it is set.

Because the counter is shared and every thread writes it, the increment has to sit inside a critical section, guarded by a lock of the kind covered earlier in this lesson.

This looks like a ten-line exercise. It is harder to get right than it appears, mostly because the same barrier variables get used again at the next barrier, and the obvious way of resetting them breaks. The next topic writes the simple version out and shows where it deadlocks.

## The simple barrier and why reuse deadlocks it

### The code

The obvious way to build a barrier from a counter and a flag is the following. `count` and `release` are shared variables, `total` is the number of threads, and `counter_lock` is an ordinary mutual exclusion lock that protects `count`, which every arriving thread contends to increment.

```c
lock(counter_lock);
if (count == 0) release = 0;  // first arrival re-arms the flag
count++;                      // count this arrival
unlock(counter_lock);
if (count == total) {         // last arrival
  count = 0;                  // reset the counter for next time
  release = 1;                // free the waiting threads
} else {
  spin(release == 1);         // wait until release becomes 1
}
```

Each thread enters the critical section in turn. The first thread to arrive sees `count == 0` and clears `release`, so the flag starts each barrier instance in the "not released" state. Every thread then increments `count`. After leaving the critical section, a thread checks whether everyone has arrived. If so, it resets `count` to 0 so the barrier can be used again and sets `release = 1`. Otherwise it spins until some other thread sets `release`.

A subtle point: the thread that finds `count == total` after unlocking is not necessarily the thread whose increment was the last one. The check happens outside the lock, so an earlier thread may read `count` after a later thread has already incremented it. What the check does guarantee is that by then the last thread has arrived. With two threads, both may therefore see `count == 2`, both reset `count` and set `release = 1`, and neither spins. The outcome is the same.

Note: one source says "the counter `counter` is re-initialized"; the variable in the code is `count`.

### The two-thread example

Take two threads on two cores, `total == 2`. The lecture figure shows core 0 (blue) and core 1 (magenta) as two timelines: core 0 spinning on `LW release`, which returns 0, and core 1 executing `SW release`, which writes 1.

| Step | Thread 0 | Thread 1 | `count` | `release` |
|---|---|---|---|---|
| 1 | Arrives first, sees `count == 0`, sets `release = 0`, increments | | 1 | 0 |
| 2 | Unlocks, `1 != 2`, spins: load of `release` returns 0 | | 1 | 0 |
| 3 | Still spinning | Arrives, increments | 2 | 0 |
| 4 | | Sees `count == 2`, sets `count = 0`, stores `release = 1`, leaves | 0 | 1 |
| 5 | Next load sees 1, leaves the barrier | | 0 | 1 |

On a single use this is correct. Thread 0 exits once coherence delivers thread 1's store to `release`.

### Why reuse deadlocks

The problem appears when the same barrier variables are used again, for example once per loop iteration. The design assumes that each instance starts with `count == 0` and `release == 0`, and that every waiting thread sees `release = 1` before anyone re-arms it. Nothing enforces the second assumption.

Suppose that at step 5 thread 0 does not get to look at `release` promptly. It might be handling an interrupt. Thread 1, meanwhile, has nothing to wait for. It finishes its next piece of work and arrives at the barrier again:

| Step | Thread 0 | Thread 1 | `count` | `release` |
|---|---|---|---|---|
| 5' | Delayed (interrupt), has not reread `release` | Reaches barrier instance 2, sees `count == 0`, sets `release = 0`, increments | 1 | 0 |
| 6' | Resumes spinning in instance 1, sees `release == 0`, keeps spinning | `1 != 2`, spins in instance 2 waiting for `release == 1` | 1 | 0 |

Thread 0 missed the window in which `release` was 1, so it is still waiting at the first barrier. Thread 1 waits at the second barrier for a release that only the last arrival can perform, and the last arrival would be thread 0, which never arrives. `count` stays at 1 and `release` stays at 0. Both threads spin forever. This is a deadlock: each waits for an event that only the other, also waiting, could cause.

With more than two threads the picture is the same: the delayed thread sits at barrier 1 while all the others pile up at barrier 2.

Note: the same source's walk-through says the store of `release = 1` "causes thread `1` to exit from `spin()`". Thread 1 is the last arrival and never spins; it is thread 0 that spins and should exit. A later sentence ("rather than exiting `spin()` ... instead thread `1` proceeds") switches subject mid-sentence and is ambiguous on the same point. The table above uses the consistent reading, which matches the other source.

**Quiz:** Two threads pass through the simple barrier once. Afterwards thread 0 continues with more work and thread 1 terminates. Is the simple barrier correct in this case?

**Answer:** Yes. On a single pass, thread 0 spins, thread 1 resets `count` and sets `release = 1`, and coherence eventually delivers the new `release` to thread 0, which proceeds. If both threads instead see `count == 2`, neither spins and the result is the same. Thread 1 never comes back to re-arm the flag, so the deadlock cannot happen.

The lesson of the quiz is that the first pass was never the problem. The simple barrier is not reusable: once a fast thread can return to the barrier before a slow thread has left it, re-initializing `release` destroys the signal the slow thread is still waiting for. The fix, which never resets `release`, is the subject of the next topic.

## Sense-reversing reusable barrier and lesson outro

The simple barrier from the previous topic breaks because the last arriver of one barrier instance and the first arriver of the next both write the same `release` flag, and the next instance's reset to 0 can wipe out the previous instance's 1 before a slow thread has seen it. The fix is to stop resetting `release` at all.

### The code

```cpp
local_sense = !local_sense;    // private to each thread: flip on every arrival
lock(counter_lock);
count++;
if (count == total) {          // last arriver of this instance
  count = 0;                   // reset the counter for the next instance
  release = local_sense;       // flip the shared flag to this instance's value
}
unlock(counter_lock);
spin(release == local_sense);  // wait until the flag matches this instance's value
```

Note: one source writes the first line as `local_sense != local_sense;`. That is a comparison whose result is discarded, so `local_sense` stays 0, every last arriver writes `release = 0`, and `spin(release == 0)` passes at once: no thread ever waits, and the barrier holds nobody. The other source's `localSense = !localSense;` is the correct statement.

Two details differ from the simple barrier. The `count == total` test now sits inside the critical section, so exactly one thread, the one whose increment reached `total`, sees it and performs the reset. And there is no `if (count == 0) release = 0;` line: nobody ever reinitializes `release`.

### Why it works: sense reversal

Each thread keeps a private variable, `local_sense`, that records which value of `release` ends the barrier instance it is currently in. Every arrival flips `local_sense`, so consecutive instances alternate between waiting for 1 and waiting for 0. The shared `release` flag is only ever flipped, once per instance, by that instance's last arriver. It behaves like a flip-flop: a thread waits for the flag to change to "its" value, not for the flag to be set after having been cleared.

The consequence is that a fast thread that races ahead into the next instance cannot undo the previous instance's release. It waits for the opposite value of `release`, and it cannot produce that value itself unless it is the last arriver of the new instance, which requires every other thread, including the slow one, to have arrived there too.

### Worked example: two threads, one delayed

The figure for this part shows two threads, 0 and 1, passing through consecutive instances of the same barrier. Take `total = 2`, `count = 0`, `release = 0`, and `local_sense = 0` in both threads.

| Step | Thread 0 | Thread 1 | `count` | `release` |
|---|---|---|---|---|
| 1. Instance 1: thread 0 arrives | flips `local_sense` to 1; `count++`; 1 is not 2; spins on `release == 1` | | 1 | 0 |
| 2. Thread 1 arrives | spinning | flips `local_sense` to 1; `count++` gives 2 = `total`; sets `count = 0`, `release = 1`; its own spin passes at once | 0 | 1 |
| 3. Thread 0 is delayed (an interrupt) and has not reread `release` | still inside `spin` | runs ahead to instance 2: flips `local_sense` to 0; `count++` gives 1; spins on `release == 0` | 1 | 1 |
| 4. Thread 0 resumes | reads `release == 1`, which matches its `local_sense` of 1; leaves instance 1 | spinning | 1 | 1 |
| 5. Thread 0 reaches instance 2 | flips `local_sense` to 0; `count++` gives 2 = `total`; sets `count = 0`, `release = 0`; its spin passes | sees `release == 0`; leaves instance 2 | 0 | 0 |

In step 3 the simple barrier would have reset `release` to 0 and stranded thread 0. Here thread 1 only increments `count` and waits, so `release` stays at 1 until thread 0 has had its look. In step 5 thread 0, as the last arriver of instance 2, flips `release` to 0, which is the value thread 1 was waiting for. The next instance flips it back to 1, and so on. Threads that finish early still wait at the next barrier for the late thread, which is exactly what a barrier should do, and nothing deadlocks.

Note: one source's narration of step 3 says the re-entering thread sets `release` to 0 and that the delayed thread is then released by seeing 0, and in the next breath says `release` is still 1. Only the second statement is right. The re-entering thread is not the last arriver of instance 2, so it does not touch `release`; the delayed thread has `local_sense = 1` and exits because `release` is still 1. That source's opening sentence, that apart from the instances in which `release` becomes 0 the other instances release on `release` reaching 1, is only loosely worded: it means that alternate instances end on alternate values.

### Lesson outro

Locks and barriers are the synchronization operations that coordinate threads: locks give one thread at a time access to a critical section, and barriers hold every thread until all have arrived. Implementing locks efficiently needs special atomic operations (exchange, test-and-write, LL/SC) rather than ordinary loads and stores. All of this assumes each processor performs its loads and stores in program order. The next lesson looks at what happens to synchronization when a processor reorders loads and stores, and how to guard against it.
