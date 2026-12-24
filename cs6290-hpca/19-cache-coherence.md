# Lesson 19 - Cache Coherence

## The cache coherence problem

Cache coherence is the guarantee that when one core writes a value into its own cache, other cores reading the same address from their own caches eventually see that write.

### Why private caches cause it

The programmer's model of shared memory is simple: if core `A` writes `x = 15`, a later read of `x` by core `B` returns `15`.

The hardware does not look like that model. Each core has its own private level 1 (L1) cache. A single L1 shared by all cores would be too slow and could not supply the throughput that several cores demand at once, so private caches are a necessity. They are also the source of the problem.

The figure shows two cores, `A` and `B`, each with a private L1, both connected to one shared main memory that holds `x = 0`. The sequence of events:

| Step | Core `A` L1 | Core `B` L1 | Memory |
|---|---|---|---|
| Start | (no `x`) | (no `x`) | `x = 0` |
| `A` writes `x = 15`: miss, fetch `x = 0`, overwrite | `x = 15` | (no `x`) | `x = 0` |
| `B` reads `x`: miss, fetch from memory | `x = 15` | `x = 0` | `x = 0` |

`B` gets `0` because `A` holds the new value in its write-back cache and has not written it to memory yet. Nothing forces it to. Each core can go on updating its own copy many times before any write-back reaches memory, so the copies can drift arbitrarily far apart.

The problem is not limited to the first miss. After `B` caches `x = 0`, every later read of `x` on `B` is a hit and returns `0`, no matter how many times `A` writes. `B` never goes back to memory, so it never learns about the writes.

This state, where one memory location seen from different cores holds different values, is called incoherence. A coherent system is one in which the private caches together behave as if there were a single memory.

### Quiz: what an incoherent system can produce

The quiz figure shows three cores, each with a write-back L1 that provides no coherence at all; each cache acts as if its core were a lone uniprocessor. Location `A` starts at `0`. Core 0, then core 1, then core 2 each run the following, where `LW` is load word, `SW` is store word and `Reg` is a register:

```
LW  Reg <- A
Reg++
SW  Reg -> A
```

**Quiz:** What values can core 2's final store write to `A`? Options: `0`, `1`, `2`, `3`, `4`, more than `4`.

**Answer:** `1`, `2` and `3`. The trouble sits at the two hand-off points, where one core's store is followed by the next core's load.

- No lag at either hand-off: core 0 writes `1` and replaces the block, so memory holds `1`; core 1 reads `1`, writes `2` and replaces the block; core 2 reads `2` and writes `3`. This is the intended result, and it happens only if each writer's block reaches memory before the next core reads.
- Lag at one hand-off: a writer keeps the block in its own write-back cache, so memory still holds the old value when the next core reads. That core reads a stale value, so one increment is lost. For example, core 1 reads the stale `0` and writes `1`, and core 2 reads that `1` and writes `2`. A lag between core 1 and core 2 instead (core 2 reads core 0's `1`) also gives `2`.
- Lag at both hand-offs: core 2 reads the initial `0` and writes `1`.
- `0` is impossible: whatever core 2 reads, it adds 1 before storing.
- `4` or more is impossible: at most two increments (cores 0 and 1) happen before core 2's, so the largest value core 2 can read is `2`, and it writes at most `3`.

Three identical programs run in a fixed order, and the result is still a range of answers. Coherence exists to remove that range.

## Formal definition of coherence

The informal goal, "many private caches should behave like one memory", is not precise enough to design hardware against. The lecture replaces it with three requirements on a single memory location `X`. The figure for this part simply lists them; the table below restates them.

| # | Name | Statement |
|---|---|---|
| 1 | Uniprocessor behavior | A read `R` of `X` on core `C1` returns the value of `C1`'s most recent write `W` to `X`, provided no other core wrote `X` between `W` and `R`. |
| 2 | Writes eventually become visible | If `C1` writes `X` and core `C2` reads `X` a sufficient time later, with no other writes in between, `C2` gets `C1`'s value. |
| 3 | Write serialization | Any two writes to the same `X` are observed in the same order by all cores. |

### Requirement 1: each core alone looks like a uniprocessor

If one core is the only one touching a location, its reads must return its own latest writes. Coherence therefore includes ordinary, correct single-core cache behavior for every core. This part comes almost for free: any working uniprocessor cache already does it.

### Requirement 2: no reading stale data forever

Once enough time has passed after `C1`'s write, `C2` must see it. If some other write to `X` happened in that interval, the later write is the correct value instead. The point is the slow reader: a core that keeps hitting its own cached copy of `X` would, in a plain uniprocessor cache, never fetch the block again, because nothing in its own program forces a replacement. Coherence forbids that. The hardware has to act to push the new value, or the news of a write, into other caches. This requirement does not happen by accident; it needs deliberate design.

### Requirement 3: everyone agrees on the order of writes

Writes to the same location are serialized. If two writes to `X` occur, every core, including the two cores that did the writing, must see them in the same order. No pair of cores may disagree about which value came first.

Requirement 2 alone does not give this. If `C1` and `C3` write `X` and `C2` reads later, requirement 2 lets `C2` return either value, since it may take either write as the later one. Requirement 3 adds that all cores must make the same choice: if `C2` sees `C1`'s value as final, no other core may later read `C3`'s value. It does not say which order is correct. Two nearly simultaneous writes may be ordered either way, as long as every core agrees.

### Quiz: spin loops on a shared variable

The figure shows two cores running the following programs at the same time on a coherent system. `A` is a shared memory location. The two programs do not run in lock step.

```c
// core 1
A = 1;
while (A == 1);
A = 1;
print("Done 1!");
```

```c
// core 2
A = 0;
while (A == 0);
A = 0;
print("Done 2!");
```

**Quiz:** Which outputs are possible? Select all that apply.
(a) `Done 1! Done 2!`
(b) `Done 2! Done 1!`
(c) `Done 1!` only
(d) `Done 2!` only
(e) no output

**Answer:** (a) and (b). Each core's loop spins until the other core writes the opposite value, so each loop is released by the other core. Which core gets out first depends on timing, so either order can print. Coherence guarantees that neither core spins forever: requirement 2 forces each core eventually to see the other's write, and requirement 3 makes both agree on the order of those writes. Every run therefore prints both lines, which rules out (c), (d) and (e).

Case by case: a core stuck in its loop must keep seeing its own value as the last write. If both are stuck, each treats its own write as last, so they disagree about the order, which requirement 3 forbids. If only one is stuck, the other core has left its loop. It could do that only after seeing the stuck core's write, and its own final write came after that, so in the agreed order its write is later. Requirement 2 then says the stuck core must eventually see it and leave the loop. This is also why one core cannot finish before the other has started: each loop waits for the other core's write.

Without coherence, all five outputs are possible. One or both cores can keep reading a stale copy of `A` in their own cache and never leave the loop. The set of outcomes of a coherent system is a subset of the outcomes of an incoherent one: anything a coherent machine prints, an incoherent machine might also print, but not the reverse.

## Ways to achieve coherence

The lecture lists the candidate strategies in one slide. The first three are either too slow or not coherent. Only the fourth works, and it is really two independent choices.

| # | Strategy | Coherent? | Verdict |
|---|---|---|---|
| 1 | No caches | Yes | Performance is unacceptable |
| 2 | All cores share one L1 cache | Yes | Faster than memory alone, still too slow |
| 3 | Private write-through caches | No | Stale local hits remain possible |
| 4 | Force reads in one cache to see writes made in other caches | Yes | The approach used in practice |

### Why the first three fail

Without caches, every access goes to main memory. Memory is the only copy, so the system is coherent by definition. It is also slow enough to rule itself out.

A single L1 shared by all cores is the same idea one level up. There is still only one copy of each block, so coherence holds, and it beats going to memory every time. It is still too slow and lacks the throughput to serve several cores, which is why cores got private L1s in the first place (see The cache coherence problem).

Private write-through caches send every write to memory, so memory always holds the latest value. The problem is the other caches. A core that already holds the block keeps hitting its local copy and never asks memory again, so it can read a stale value long after other cores have written newer ones. That breaks requirement 2 of the formal definition: a read issued a sufficient time after a write, with no other write in between, must see that write. Write-through fixes memory and leaves the caches as they were.

### Strategy 4: two choices

The working strategy forces a read in one cache to observe writes made in other caches. A cache may not keep serving a local hit indefinitely once another core has written the block. A design makes two choices.

How other copies learn about a write:
- **Write-update:** the writer broadcasts each write, and caches holding the block update their copies. This is the multi-core analogue of a write-through cache.
- **Write-invalidate:** a write prevents hits on all other copies of the block. Those copies become invalid, so the next access to them misses and fetches the new value.

How writes get ordered:
- **Snooping:** every write is broadcast on a shared bus. All caches watch ("snoop") the bus, and the bus order is the order every core sees. The bus can become the bottleneck.
- **Directory-based:** each block has an ordering point, called the directory, that orders all accesses to that block. Different blocks generally have different ordering points: blocks are spread across several directory slices, each serving a set of blocks, so no single structure carries all the traffic.

Each pair maps to one coherence requirement. Update and invalidate satisfy requirement 2: reads eventually see writes. Snooping and directories satisfy requirement 3, write serialization: all cores see writes to one location in the same order. A design needs one option from each pair, and all four combinations are possible. The rest of the lesson takes them in turn: write-update snooping, write-invalidate snooping, and then directories.

## Write-update snooping

Write-update snooping is the first working coherence scheme in the lesson. Every write is put on a shared bus, every cache watches (snoops) the bus, and any cache that holds a copy of the written block replaces its data with the new value.

### The setup

The running example has two cores. Each has a private cache of two blocks, and each block holds a valid bit (V), a tag (T) and the data. Both caches sit on one shared bus, which also connects to main memory. Both caches start empty, with V = 0 everywhere.

| Component | Contents at start |
|---|---|
| Cache 0 (left core) | 2 blocks, V = 0 |
| Cache 1 (right core) | 2 blocks, V = 0 |
| Bus | shared by both caches and memory |
| Memory | A = 0 |

### Why a write alone is not enough

Core 0 executes `RD A` (a read of block A; `WR` below is a write). Its cache misses, the request goes over the bus, and memory returns A = 0, which cache 0 stores with V = 1. Cache 1 sees the read on the bus but ignores it: a snooping cache in this scheme only reacts to writes.

Core 1 then executes `WR A ← 1`. Suppose its cache writes the value locally and even writes it through to memory. Cache 0 still holds A = 0 with V = 1, so the next `RD A` on core 0 is a hit that returns the stale 0. Updating memory does nothing for a copy that never asks memory again.

### The fix: broadcast and snoop

Under write-update, core 1's write misses in cache 1, so the block is fetched and the write is sent on the bus with its address and value. Memory takes the new value too, since these caches are still write-through. Cache 0 snoops the bus, sees a write to a tag it holds, and overwrites its copy of A with 1. Later reads on core 0 hit and return 1.

Note: one source says cache 0's copy "is now invalidated" at this step and then describes it being updated to 1. Under write-update the copy is updated and stays valid; invalidation belongs to the write-invalidate scheme.

### Simultaneous writes and ordering

The bus carries one transaction at a time. That serialization is what gives coherence requirement 3: every core sees writes to the same location in the same order.

Take this program:

```
     Core 0      Core 1
1    RD A        WR A ← 1
2    WR A ← 2    WR A ← 3
```

Step 1 is the case above: cache 0 loads A = 0, then core 1 writes A = 1 and broadcasts it, so cache 0 updates to 1.

In step 2 both cores write at about the same moment. Each writes its own cache first (cache 0: A = 2, cache 1: A = 3), then both arbitrate for the bus.

| Event | Cache 0 | Cache 1 |
|---|---|---|
| Local writes | 2 | 3 |
| Core 0 wins arbitration, broadcasts A = 2 | 2 | 2 |
| Core 1 broadcasts A = 3 | 3 | 3 |

Both caches end with A = 3. The bus carried the writes in one order, A = 1, then 2, then 3, and every cache applied the snooped writes in that order, so all cores agree on the order of the writes. The arbitration decides the order, and the snooping makes everyone follow it.

### Quiz

**Quiz:** Four cores, each with a single-block cache holding a valid bit, a tag and the data, use write-update coherence. Memory holds 6 at address 0x700, so a cache that loads it has V = 1, tag 700 (hex) and data 6. The operations are, in order: core 0 `RD 0x700`; core 1 `RD 0x700`; core 2 `WR 0x700 ← 17`; core 3 `RD 0x700`. What does each cache hold at the end?

**Answer:** All four caches hold block 0x700 with V = 1 and value 17, and memory also holds 17. Step by step, where C0 to C3 are the caches of cores 0 to 3:

| After | C0 | C1 | C2 | C3 | Why |
|---|---|---|---|---|---|
| 1: core 0 RD | 0x700, 6 | empty | empty | empty | miss, filled from memory |
| 2: core 1 RD | 6 | 6 | empty | empty | miss, filled from memory |
| 3: core 2 WR 17 | 17 | 17 | 17 | empty | write broadcast (and written through to memory); C0 and C1 snoop it and update |
| 4: core 3 RD | 17 | 17 | 17 | 17 | miss, filled from memory, which is current |

Core 3 had no copy when the write went by, so it was not updated; it gets 17 on its own miss because memory was kept current.

## Write-update optimizations: dirty and shared bits

Basic write-update sends every write to memory and to the bus. Two per-block bits remove one bottleneck each.

### Optimization 1: the dirty bit and memory writes

With write-through caches, every write is broadcast and also written to memory. Memory is large and slow, cannot keep up with writes from every core, and becomes the throughput bottleneck. Write-through already hurts a single core.

The fix is a **dirty bit (D)** per block. A write sets D = 1 in the writer's cache and leaves memory alone; memory is written only when a dirty block is replaced. "Dirty" means two things here: memory is stale, as with a uniprocessor write-back cache (Lesson 12), and this cache owns the eventual memory write and answers requests for the block until then.

Worked example, memory initially A = 6:

| Step | Event | Left | Right | Memory |
|---|---|---|---|---|
| 1 | Left RD A, miss, from memory | 6, D = 0 | empty | 6 |
| 2 | Right WR A ← 17, broadcast; left updates | 17, D = 0 | 17, D = 1 | 6 |
| 3 | Left drops A, then RD A again | 17, D = 0 | 17, D = 1 | 6 |
| 4 | Right WR A ← 20, broadcast | 20, D = 0 | 20, D = 1 | 6 |
| 5 | Right replaces A | 20, D = 0 | gone | 20 |

Without D, step 2 would also write 17 to memory, wasted if the right core writes again. In step 3 memory holds the stale 6, so the dirty right cache supplies 17 over the bus, which is also faster than memory. To do this, a cache with D = 1 must now snoop reads as well as writes: when it sees a read for a block it holds dirty, it responds first and memory's response is suppressed. Only step 5 writes memory.

Responsibility moves with the last write. If the right cache holds A dirty and the left core does WR A ← 30, the left cache broadcasts it; the right cache updates to 30 and clears D; the left cache sets D = 1. Only the last writer's replacement writes memory.

Benefits:

- Memory is written only on replacement of a dirty block, after any number of writes.
- Memory is read only if no cache holds the block dirty; otherwise the dirty cache supplies it.

Note: one source calls the dirty cache supplying data a "cache write-through operation" and the replacement update a "write-through". Both are write-back behavior.

### Optimization 2: the shared bit and bus writes

With D, memory is relieved, but every write still goes on the bus, which becomes the bottleneck. An update for a block no other cache holds is wasted.

The fix is a **shared bit (S)** per block plus one extra bus line, the shared line. A cache that snoops a read or write to a block it holds pulls the line to 1 and sets its own S = 1; the requester sees the line and sets S = 1 too. A write is broadcast only if S = 1.

Worked example:

1. Left RD A. No other copy, the line stays 0, left S = 0.
2. Right WR A ← 17 misses and broadcasts. Left updates to 17, sets S = 1, pulls the line; right records S = 1.
3. Right WR A ← 20 sees S = 1 and broadcasts; both hold 20. So far nothing differs from the protocol without S.
4. Left RD B, then WR B ← 5: D = 1, and with S = 0 the write stays local.
5. Likewise, the right cache can write 17, then 65, to a private block C without broadcasts.

Only shared blocks need bus traffic. Private data such as thread stacks stays off the bus.

### Quiz

**Quiz:** Two cores, write-update. Core 0 does WR A, then core 1 does RD A; the pair repeats through sequence 2000 (1000 pairs). At 2001 both cores REPLACE A. Count bus uses and memory writes with no optimization, dirty bit only, and dirty plus shared bits.

**Answer:**

| | None | Dirty only | Dirty + shared |
|---|---|---|---|
| Bus uses | 1001 | 1002 | 1002 |
| Memory writes | 1000 | 1 | 1 |

- None: 1000 writes, each a bus use and a memory write. Core 1's first read misses (1 bus use); its other 999 reads hit. Bus: 1000 + 1 = 1001. Memory is current, so replacement is free.
- Dirty only: 1000 write broadcasts, plus core 1's first read miss (1), plus core 0's write-back of its dirty block at replacement (1 bus use, 1 memory write). Core 1's copy is clean, so its replacement is free. Bus: 1000 + 1 + 1 = 1002. One extra bus use buys 999 fewer memory writes.
- Dirty plus shared: core 0's first write finds S = 0 but misses, so it uses the bus anyway. Core 1's read sets S = 1 in both caches, and the other 999 writes must broadcast. Bus: 1 + 1 + 999 + 1 = 1002, memory writes 1.

The shared bit saves bus uses only for blocks isolated to one core, where the savings are large. A is shared from the second operation on.

Note: one source says the replacement bus use is "to read from main memory"; replacing a dirty block writes it back. It also leaves unstated that core 0's first write is a miss, which the 1001 count folds into the first broadcast.

## Write-invalidate snooping

Write-invalidate is the second snooping approach to coherence. It starts from the optimized write-update design of the previous topic: each cache block has a valid bit (V), a tag, the data, a dirty bit (D) and a shared bit (S), and all caches watch (snoop) one shared bus. The bus also has the extra line from that design, the shared line, which a cache raises when it snoops an access to a block it holds. The difference is what a write puts on the bus and what the other caches do with it. Under write-update the writer broadcasts the address and the new value, and every other copy is overwritten. Under write-invalidate the writer broadcasts only the fact that the block with that tag was written. Any other cache holding that block sets V = 0. Its next access to the block misses and has to fetch the data again over the bus.

The refetch is served by whichever cache holds the block with D = 1, since that cache has the only current value and memory is stale. If no cache has the block dirty, memory answers.

Note: one source says the refetch is answered "by the cache with Dirty=0 or else the Memory". That is backwards. A clean copy (D = 0) is no newer than memory; the cache with D = 1 is the one that must supply the value, as the worked example below shows.

### Worked example

Two cores, each with a private cache on a shared bus to memory. Both caches start empty, and memory holds A = 0. In the table, WR A ← n writes value n to A.

| Step | Operation | Bus activity | Left cache A | Right cache A | Memory A |
|---|---|---|---|---|---|
| 1 | Left RD A | Read miss, memory supplies 0 | V=1, 0, D=0, S=0 | not present | 0 |
| 2 | Right WR A ← 1 | Write miss, broadcast invalidation | V=0 | V=1, 1, D=1, S=0 | 0 |
| 3 | Left RD A | Read miss; right cache (D=1) supplies 1 | V=1, 1, D=0, S=1 | V=1, 1, D=1, S=1 | 0 |
| 4 | Right WR A ← 2 | S=1, so broadcast invalidation | V=0 | V=1, 2, D=1, S=0 | 0 |
| 5 | Right WR A ← 3 | None: S=0, write is local | V=0 | V=1, 3, D=1, S=0 | 0 |

Step by step:

1. The left core misses and reads A = 0 from memory. No other cache holds A, so the shared line stays low and the left cache records S = 0.
2. The right core misses on its write and puts the write on the bus. The left cache snoops it and invalidates its copy. Memory is not written; the right cache now holds A = 1 with D = 1. Because every other copy has just been invalidated, the writer sets S = 0. This holds after any write in this protocol: the writing cache ends up as the only holder.
3. The left core's read now misses. Under write-update this would have been a hit. The request goes on the bus, the right cache sees that it holds A with D = 1 and supplies the value 1 instead of memory. The shared line is raised, so both caches set S = 1. Memory still holds 0.
4. The right core writes 2. Its copy has S = 1, so it must broadcast; the left copy is invalidated and the right cache goes back to S = 0.
5. The right core writes 3. Its S = 0 tells it no one else has a copy, so the write stays in its cache with no bus traffic. Write-update would have broadcast both step 4 and step 5.

Blocks that only one core uses behave the same way. If the left core reads and writes block B and the right core reads and writes block C, neither ever broadcasts. This matches what the shared bit achieved for private data under write-update.

### Costs and benefits

The disadvantage of write-invalidate is that every write makes all other readers of the block miss on their next read. The advantage is that a run of writes does not keep refreshing copies that the other caches may never read again. After the first invalidation the writer clears S, and later writes cost no bus traffic at all. In short, write-update gives more hits but broadcasts on every repeated write; write-invalidate causes misses in readers after a write but keeps the writer's later writes local.

### Why it is still coherent

Coherence requirement 2 (a read after a sufficient time sees another core's write) holds because no stale copy survives a write: the other copies are gone, so the next read must fetch the new value. Write-update meets the same requirement by overwriting all copies instead. Requirement 3 (all cores see writes to one location in the same order) holds because the bus carries one transaction at a time, which fixes a single order of writes. At any moment every valid copy in the caches holds the value from the last write.

Note: one source mislabels the protocols in this part. It says the private-block optimization works "as with write-invalidate" and "similarly to the write-invalidate protocol" where it means write-update, and it says "a write-update from another core's cache will invalidate" where it means a write.

## Update vs invalidate

Both snooping protocols are assumed here in their optimized form, with a dirty bit and a shared bit on every cache block. The question is which one uses the shared bus less, and the answer depends on the access pattern. Two quizzes make this concrete; a summary table and the thread migration argument then settle which protocol real processors use.

### Quiz 1: producer and consumer

**Quiz:** Two cores start with empty caches. Core 0 does `WR A` (sequence 1), core 1 does `RD A` (sequence 2), and this pair repeats through sequence 2000, so there are 1000 write/read pairs. How many bus uses occur with optimized write-update, and with optimized write-invalidate?

**Answer:** Write-update: 1001. Write-invalidate: 2000. This is the sequence from the dirty and shared bit quiz without the final replacement, which is why write-update counts 1001 here rather than 1002.

Write-update, step by step:

| Event | Bus uses |
|---|---|
| Each of the 1000 core 0 writes is broadcast (the first is a miss, the rest go out because the shared bit is 1 once core 1 holds A) | 1000 |
| Core 1's first read misses | 1 |
| Core 1's other 999 reads hit, because each write updated its copy | 0 |
| Total | 1001 |

Write-invalidate, step by step:

| Event | Bus uses |
|---|---|
| First core 0 write misses and fetches A from memory | 1 |
| First core 1 read misses and gets A from core 0 | 1 |
| Each of the other 999 pairs: core 0's write broadcasts an invalidation, then core 1's read misses and goes to the bus | 999 x 2 = 1998 |
| Total | 2 + 1998 = 2000 |

Each pair costs two bus uses under invalidate, so 1000 x 2 = 2000. When one core keeps producing a value and another keeps consuming it, write-update wins: the consumer's reads hit locally, while under write-invalidate every consumer read is a miss.

### Quiz 2: one core at a time

**Quiz:** Same two-core system. Core 0 does `RD A`, `WR A`, repeated through sequence 1000 (500 pairs). Then core 1 does `RD A`, `WR A`, repeated through sequence 2000 (another 500 pairs). How many bus uses occur with optimized write-update, and with optimized write-invalidate?

**Answer:** Write-update: 502. Write-invalidate: 3.

The first half is identical in both protocols. Core 0's first read misses (1 bus use). Its write is local because the shared bit is 0, and the remaining 499 pairs are hits. Core 1's first read then gets A from core 0 over the bus (1 bus use), and both caches set the shared bit to 1.

The protocols part ways at core 1's writes:

| | Write-update | Write-invalidate |
|---|---|---|
| Core 0 first read miss | 1 | 1 |
| Core 1 first read, served by core 0 | 1 | 1 |
| Core 1 writes | all 500 broadcast updates to core 0 | first write invalidates core 0 (1); the other 499 are local |
| Total | 1 + 1 + 500 = 502 | 1 + 1 + 1 = 3 |

The lecture shows one figure per protocol, write-update first and write-invalidate second, tracing these bus accesses. Under write-update, core 0 receives 500 updates for a block it no longer uses, which is pure waste. Under write-invalidate, A becomes effectively private to core 1 after one invalidation. When a block is used by one core for a long run of accesses, invalidate is far cheaper.

### Comparison by application behavior

The lecture summarizes the trade-off in a table:

| Application does | Write-update | Write-invalidate |
|---|---|---|
| Burst of writes to one address (for example, repeated updates to a running result) | Every write sends an update and competes for the bus. This causes bus contention, uses more energy, and makes writes slower (bad) | First write invalidates; later writes are local hits (good) |
| Writes to different words of one shared block (for example, initializing the block) | One update per word written (bad) | First write invalidates; later writes are local hits (good) |
| Producer-consumer, write then read (for example, a shared buffer) | Producer sends updates; consumer hits (not great, but about the best possible, since the data has to travel) | Producer invalidates; consumer misses and re-reads from the producer (bad) |

The table alone does not settle the choice: invalidate wins two of the rows and update wins one. The deciding case is thread migration, when the operating system moves a thread to another core:

| Application does | Write-update | Write-invalidate |
|---|---|---|
| Thread moves to another core | The old core's cache keeps receiving updates until its blocks are eventually replaced (horrible) | The first write to each block invalidates the old copy, then no further traffic (good) |

Threads move between cores often, and write-update keeps paying for a cache nobody reads. Modern processors therefore use write-invalidate, and the rest of the lesson assumes it.

## The MSI protocol

The modified-shared-invalid (MSI) protocol is one of the simplest snooping coherence protocols. It is invalidation-based: a cache that wants to write first makes sure no other cache holds a copy. Each cache block is in exactly one of three states, and each state maps onto the V and D bits of a uniprocessor cache.

| State | Meaning | Uniprocessor bits |
|---|---|---|
| Invalid (I) | Block absent, or present without its valid bit | V = 0 |
| Shared (S) | Block may be read locally; a write needs bus action first | V = 1, D = 0 |
| Modified (M) | Block may be read and written locally; no other cache has a copy | V = 1, D = 1 |

The S state is not the shared bit S of the snooping designs above; from here on, S means the state.

With three states the V/D mapping is trivial. Later protocols, such as MOSI (modified-owned-shared-invalid), MESI (modified-exclusive-shared-invalid) and MOESI (modified-owned-exclusive-shared-invalid), add states and need more bits.

### Transitions

The state diagram has nodes I, S and M, with arrows for local accesses (from this core) and snooped ones (seen on the bus from other cores):

| From | Event | To | Bus action |
|---|---|---|---|
| I | Local read | S | Put a read request on the bus (read miss) |
| I | Local write | M | Put a write request on the bus (write miss) |
| I | Snooped read or write | I | None |
| S | Local read | S | None, the hit is local |
| S | Local write | M | Put an invalidation on the bus |
| S | Snooped read | S | None |
| S | Snooped write or invalidation | I | None; the block is clean, so just clear V |
| M | Local read or write | M | None |
| M | Snooped write | I | Write the block back first |
| M | Snooped read | S | Write the block back first |

Details behind the table:

- **I to S.** The data comes from memory, or from another cache that held the block in M. Later reads hit locally.
- **I to M versus S to M.** Both are local writes, but they need different bus messages. From I the cache does not have the block, so it sends a write request that also fetches the data. From S the cache already holds the current data, because any write elsewhere would have invalidated it, so it only broadcasts an invalidation.
- **S to I.** No write-back, since S is clean. A later local read goes back on the bus and returns the block to S.
- **No write-backs from S.** S only allows reads, so it never holds data newer than memory.
- **What M can snoop.** A cache in S can see either a write request or an invalidation, and both send it to I. A cache in M can see a write request but never an invalidation. If one cache holds M, every other cache is in I, and a cache in I that wants to write must send a write request, not an invalidation.
- **M to I and M to S.** The M cache holds the only current copy, so it must write back, and the requester must get the new data, not memory's stale copy. The response waits for the write-back, in one of two ways: cancel the request, write back, change state, and let the requester retry from memory; or suppress the memory response and send the data straight to the requester. The next topic compares the two.

### Invariants

For any block, across all caches:

- If one cache has it in M, all others are in I.
- If one cache has it in S, the others are in S or I.
- S and M never coexist.

### Quizzes

Both quizzes use two cores with private MSI caches C1 and C2. Block X starts only in memory, so both caches start in I.

**Quiz:** Give the state of X in C1 and C2 after each step: S1, C1 reads X; S2, C2 reads X; S3, C1 writes X.

**Answer:**

| Step | Operation | C1 | C2 |
|---|---|---|---|
| S1 | C1 READ X | S | I |
| S2 | C2 READ X | S | S |
| S3 | C1 WRITE X | M | I |

In S1, C1 takes a read miss and goes I to S. Nothing is shared yet; S here means clean and read-only, not "held by several caches". In S2, C2 goes I to S, and C1 snoops a read, which leaves S unchanged. In S3, C1 is in S, so it broadcasts an invalidation and goes to M; C2 snoops it and goes to I.

**Quiz:** Same system and start. S1, C1 reads X; S2, C2 writes X; S3, C1 writes X.

**Answer:**

| Step | Operation | C1 | C2 |
|---|---|---|---|
| S1 | C1 READ X | S | I |
| S2 | C2 WRITE X | I | M |
| S3 | C1 WRITE X | M | I |

In S1, C1 goes I to S as before. In S2, C2 is in I, so it takes a write miss, sends a write request and goes to M; C1 snoops the write and goes S to I. In S3, C1 is in I, so it also takes a write miss and sends a write request. C2 snoops a write while in M, writes the block back (and either C1 retries or C2 supplies the data directly), and goes to I; C1 ends in M.

Note: the source explains S3 as C1 broadcasting an invalidation. C1 is in I after S2, and an invalidation is only sent from S, so S3 is a write miss with a write request.

## Cache-to-cache transfers

### The situation

In the MSI protocol, a block in the M state is the only up-to-date copy in the system; even main memory holds a stale value. A cache-to-cache transfer is what happens when another cache asks for that block.

The lecture figure shows two caches and memory on one bus:

| Party | State of block B | Action |
|---|---|---|
| Cache C1 | M (dirty, sole valid copy) | Snoops the read request and must react |
| Cache C2 | I | Places an RD for B on the bus |
| Memory | stale copy | Would answer the read with old data unless stopped |

C1 has to make sure C2 receives the new data, not memory's stale copy. After the transfer both caches end in the S state, which means clean. There are two ways to do this.

### Solution 1: abort and retry

1. C1 cancels C2's request by asserting an abort signal on the bus.
2. C1 does an ordinary write-back of B to memory, so memory is now current.
3. C2 retries its read, and memory answers it with the new data.

This is simple, and slow. A normal read miss costs one memory access. Here C2 waits for two: C1's write to memory, then its own read from memory. The read miss pays roughly double the memory latency, purely because another cache happened to hold the block.

### Solution 2: intervention

1. C1 asserts an intervention signal on the bus, telling memory that C1 will supply the data and memory should not respond.
2. C1 sends B directly to C2.
3. Memory also captures the data as it crosses the bus.

Step 3 is not optional in MSI. After the transfer, C1 and C2 are both in S, and S means clean, so neither cache will ever write B back. If memory skipped the update, the only copy of the new value would sit in caches that consider it disposable, and a later eviction from both would lose it. Memory's capture is effectively the last write-back of that data.

The cost is hardware: the bus needs the intervention signal, and the cache needs logic to suppress memory's response and drive the data itself. The benefit is that C2 gets the block at cache speed rather than after two memory accesses. Most real designs use some form of intervention for that reason.

### Where this leads

Intervention removes the extra latency but still writes memory on every transfer. When a block bounces between caches, each hop costs a memory write that nobody needs yet. Removing that write requires a cache that stays responsible for the dirty data while sharing it, which is the owned state of the next topic.

Note: one source says modern processors use a variant of intervention in which more sophisticated snooping protocols drop the memory update and remove much of the transfer's complexity. In plain MSI, dropping the update would lose data, since both caches end clean. The more sophisticated protocols avoid that by keeping some cache responsible for the dirty copy; the owned state of MOSI is the mechanism this lecture uses. For MSI, the other source's version, intervention with memory picking up the data, is the correct description.

## Avoiding memory writes: the O state and MOSI

### The problem with MSI cache-to-cache transfers

As the previous section showed, intervention in MSI still makes memory take a copy on every cache-to-cache transfer, because both caches end in the clean S state. The lecture figure shows one block moving among caches C1 to C4 on a bus, with a memory write on each cache-to-cache transfer. Step by step:

| Step | Event | States after | Memory traffic |
|---|---|---|---|
| 1 | C1 holds the block | C1: M | none |
| 2 | C2 reads; C1 supplies the data | C1: S, C2: S | memory write |
| 3 | C2 writes; it already has the data, so it broadcasts only an invalidation | C1: I, C2: M | none |
| 4 | C1 reads; C2 supplies the data | C1: S, C2: S | memory write |
| 5 | C3 reads | C1: S, C2: S, C3: S | memory read |
| 6 | C4 reads, and so on | all readers S | memory read |

Writes and reads can alternate like steps 3 and 4 any number of times, with a memory write each time a cache supplies the data. In steps 5 and 6 memory answers the read even though two or more caches hold a valid, up-to-date copy. No cache is in M, and S caches are not allowed to respond, so memory is the only one left.

Note: one source says that in step 4 memory is updated "when C1 broadcasts the data"; C1 is the reader in that step, and the data comes from C2.

This is not ideal. Memory has much lower bandwidth than the caches, higher latency, and costs more power per access. The goal follows directly: as long as at least one cache holds the latest value of a block, avoid both memory writes and memory reads for it.

### The owned (O) state

The fix is a state that is not M but still carries responsibility for the block. That cache must:

- supply the latest data to other caches that ask for it, which removes the memory reads;
- eventually write the block back to memory, which removes the repeated memory writes.

Among all the caches that share a block, one has to be picked for these duties. That cache holds the block in the **owned (O)** state. O looks like S, except that the owner answers requests for the block and writes it back to memory when it replaces the block.

### MOSI coherence

The MOSI protocol keeps the M, S and I states of MSI and adds O. The state diagram is the MSI diagram with one changed edge and one new node:

| State | Event | MSI | MOSI |
|---|---|---|---|
| M | snooped read | supply data, write back to memory, go to S | supply data, go to O; memory is not accessed |
| O | snooped read | (no O state) | supply data, stay in O |
| O | replacement | (no O state) | write the block back to memory |

Local reads, local writes (broadcast an invalidation, go to M) and snooped invalidations (go to I with no write-back, since the writer already has the latest data and takes over the dirty block in M) follow S. A snooped write request from a cache in I differs: memory is stale, so the owner, not memory, supplies the data before going to I, as M does. The sources do not spell this case out; it follows from the owner's duty to answer any request for the block's data. While a block is in O, every other cache is in S or I, and the caches in S do not know the block is dirty. Only the owner knows, and only the owner will write it back.

Rerun the earlier sequence under MOSI. In step 2, C1 goes to O and C2 to S, with no memory write. Step 3 is unchanged: C2 invalidates, C1 goes to I, C2 to M. In step 4, C2 supplies and goes to O, C1 goes to S, again with no memory write. In steps 5 and 6, C2 as owner answers the reads from C3 and C4, so memory is not read either. From step 1 on, memory sees the block once, when the owner finally evicts it.

### State properties

| State | Read access | Write access | Clean or dirty |
|---|---|---|---|
| M | exclusive | exclusive | dirty |
| S | shared | needs an invalidation first (moves to M) | clean: memory has a valid copy |
| O | shared | needs an invalidation first (moves to M) | dirty: the owner is responsible for the write-back |

O combines the shared read access of S with the dirty status of M. Only one cache can hold a given block in O at a time, since only one cache can be responsible for writing it back.

Note: one source says that in M "all other caches contain dirty versions" of the block; that is wrong. When one cache holds a block in M, every other cache holds it in I, with no valid copy at all.

## M(O)SI inefficiency, the E state, and MOESI quizzes

### The inefficiency: thread-private data

The O state removed redundant memory traffic, but the MSI and MOSI protocols share another waste. It shows up with thread-private data, meaning data that only one thread ever touches. Two common cases:

- all the data of a single-threaded program;
- the per-thread stacks of a multithreaded program.

Take a read followed by a write to such a block. In MSI or MOSI the block goes I, read miss, S, then an invalidation is broadcast so the write can proceed, then M. That happens for every block the thread reads and then writes. A uniprocessor cache does the same work with its V and D bits: V = 0, read miss, V = 1, write hit, D = 1, with no second bus access. The invalidation costs a bus transaction, far slower than a hit, and nobody needed to be told. For shared data that cost is justified. For private data it is pure overhead. The fix is a new state, exclusive (E).

### The four valid states

| State | Access | Status | Duties |
|---|---|---|---|
| Modified (M) | exclusive read and write | dirty | supplies data to requesters; responsible for updating memory |
| Shared (S) | shared read | clean | none: only reads |
| Owned (O) | shared read | dirty | supplies data to requesters; writes the block to memory on replacement |
| Exclusive (E) | exclusive read and write | clean | none: memory already matches |

E is M without the dirt: the only holder, free to write silently, with memory still current.

A read miss enters E instead of S when no other cache holds the block. A later local write is a hit with no bus traffic; the block moves E to M because it is now dirty. This reproduces the uniprocessor sequence.

| Operation | MSI | MOSI | MESI | MOESI |
|---|---|---|---|---|
| `RD A` | I to S (read miss) | I to S (read miss) | I to E (read miss) | I to E (read miss) |
| `WR A` | S to M (invalidation) | S to M (invalidation) | E to M (write hit) | E to M (write hit) |

MSI and MOSI use 2 bus accesses for this pair (the miss and the invalidation); MESI and MOESI use 1. MOSI behaves exactly like MSI here, because O only helps when other cores read the block after the write.

Note: one source calls the silent E-to-M write a "write-through". It is not: a write-through would update memory, and here only the local cache changes.

### Quiz: MOESI states

**Quiz:** Three cores with private MOESI caches C0, C1 and C2. Block X starts only in memory, so all caches are I. Give the state of X (M, O, E, S or I) in C0, C1 and C2 after each step: S1 C0 `READ X`; S2 C1 `READ X`; S3 C2 `READ X`; S4 C1 `WRITE X`.

**Answer:**

| Step | Operation | C0 | C1 | C2 |
|---|---|---|---|---|
| S1 | C0 `READ X` | E | I | I |
| S2 | C1 `READ X` | S | S | I |
| S3 | C2 `READ X` | S | S | S |
| S4 | C1 `WRITE X` | I | M | I |

S1: C0 is the only holder after a read, so it goes to E, not M. S2: C1 sees another holder and enters S; C0 snoops the read and drops from E to S, since it is no longer alone. S3: C2 enters S; the others stay S. S4: C1 is in S, so it broadcasts an invalidation and moves to M; C0 and C2 go to I. The general rule: after a write, the writer is in M and every other copy is I.

### Quiz: counting memory reads and bus requests

**Quiz:** Three cores with caches C1, C2 and C3, block A only in memory, all caches I. Only A is accessed, so it leaves a cache only through coherence actions. Sequence: S1 C1 `RD A`, S2 C1 `WR A`, S3 C2 `RD A`, S4 C2 `WR A`, S5 C3 `RD A`, S6 C1 `RD A`, S7 C2 `RD A`. Count main memory reads and bus requests under MESI, MOSI and MOESI. Assume a cache in M or O supplies data by intervention.

**Answer:**

| | MESI | MOSI | MOESI |
|---|---|---|---|
| Memory reads | 2 | 1 | 1 |
| Bus requests | 5 | 6 | 5 |

Step by step, with cumulative counts written as MESI / MOSI / MOESI:

| Step | What happens | States (C1, C2, C3) | Memory reads | Bus requests |
|---|---|---|---|---|
| S1 C1 RD | read miss, memory supplies | E (MOSI: S), I, I | 1 / 1 / 1 | 1 / 1 / 1 |
| S2 C1 WR | MOSI broadcasts an invalidation; with E the write is silent | M, I, I | 1 / 1 / 1 | 1 / 2 / 1 |
| S3 C2 RD | C1 supplies by intervention, no memory read | S (with O: O), S, I | 1 / 1 / 1 | 2 / 3 / 2 |
| S4 C2 WR | C2 is in S, broadcasts an invalidation | I, M, I | 1 / 1 / 1 | 3 / 4 / 3 |
| S5 C3 RD | C2 supplies from M, no memory read | I, S (with O: O), S | 1 / 1 / 1 | 4 / 5 / 4 |
| S6 C1 RD | MESI: C2 and C3 are only S, so memory supplies; with O, C2 supplies | S, S or O, S | 2 / 1 / 1 | 5 / 6 / 5 |
| S7 C2 RD | local hit | unchanged | 2 / 1 / 1 | 5 / 6 / 5 |

E saves one bus request (S2); O saves one memory read (S6). MOESI gets both. E does nothing at S4, because C2 holds a shared copy and must invalidate regardless.

Note: one source explains S4 by saying the block was "already owned by cache C1". Under MESI, C1 was in S, not O; the real reason E does not help is that C2's copy was shared.

## Directory-based coherence and the directory

Coherence needs some way to order writes to the same block. Snooping is one way; directory-based coherence is the other. The lecture opens this part by setting the directory up as the alternative to the snooping bus used so far.

### Why snooping stops scaling

Snooping broadcasts every request on a shared bus. The broadcast does two jobs: every cache that needs to see a request sees it, and the bus, which carries one request at a time, fixes a single order for all of them. The cost is that one bus carries everything: cache misses and the broadcast invalidations, some of which may be unnecessary. As cores are added, the bus saturates. Past about 8 to 16 cores, snooping performs poorly, and most cores spend their time idle, waiting for their turn on the bus.

The fix is a non-broadcast network, where many messages travel at once over different paths. Giving up the broadcast brings back the two problems the bus used to solve for free:

- **Observation.** How does a cache see a request it must react to? A cache holding a block in S has to learn that another core is writing that block, so it can move to I. Without a broadcast, nothing delivers that write to it automatically.
- **Ordering.** How are requests to the same block ordered? Two cores may issue writes to one block from different parts of the network, and something has to decide which one happened first.

The structure that answers both questions is the directory.

### The directory

The lecture figure shows the directory split into slices, one next to each core. The directory is distributed across the cores rather than centralized the way a bus is, so requests for different blocks go to different parts of it.

- **Slices.** Each slice serves its own set of blocks, and the sets do not overlap. Slices work largely independently, which is where the extra bandwidth comes from. A slice holds one entry for each block it serves.
- **Entries.** An entry records which caches hold the block in a non-I state. A copy in I counts as absent, so the entry ignores it.
- **Home slice.** The slice that holds a block's entry is that block's home slice. Every access to the block passes through this entry, which serializes them; the order in which they reach the entry is the order. This solves the ordering problem for that block without any global serialization.

Each entry, by listing the caches that hold the block, also solves the observation problem: the directory knows exactly whom to tell about a write.

The caches themselves do not change. They keep the same MOESI states as under snooping. What changes is the transport. A cache that needs to read or write sends its request over the network to the block's directory slice instead of broadcasting it. Many requests can be travelling at the same time, each to its own slice, and the slices handle them in parallel.

The bus, in short, did two things for every block at once; a directory slice does the same two things for its own blocks only. A request reaches its home slice and the caches that hold the block, and no other cache or slice sees it. The layout of an entry and a worked example come in the next topics.

## The directory entry

Each block has one entry in its home slice of the directory. The entry is small:

- One dirty bit (D). D = 1 means the block is *possibly* dirty in some cache, so before the directory serves a new request it must check with the holder whether a write-back or data transfer is needed. D = 1 does not by itself cause a write-back.
- One presence bit (P) per cache. P[i] = 1 means cache i *definitely* holds the block in a non-I state; P[i] = 0 means it does not.

For an 8-core system the entry is therefore 1 + 8 = 9 bits per block. The figure for this section draws the entry as a dirty bit followed by one presence bit per cache, with caches 0 and 1 shown for the example.

### Example: a read, then a write from another core

The system has 8 cores; the example follows caches 0 and 1 and block B. Initially no cache holds B, so the entry for B has D = 0 and every P = 0.

**Step 1: cache 0 does RD B.** Cache 0 misses and sends a read request for B (RREQ B) over the network to B's home slice, the slice chosen from B's address. A snooping system would put this request on the bus. The entry shows no holders, so the directory fetches B from memory and sends it to cache 0, together with the state to use: E, since no other cache shares B. Cache 0 stores B in E. The directory sets P[0] = 1 and D = 1, because it granted exclusive access and cache 0 may now write B silently.

**Step 2: cache 1 does WR B.** Cache 1 sends a write request (WREQ B) at nearly the same time as cache 0's read. The directory controller orders the two; here it finishes cache 0's read first, then handles the write. The entry shows P[0] = 1 and D = 1, so the directory forwards the write request to cache 0 only. Cache 0 reacts as it would to a snooped write: it goes to I and either sends back the data or just acknowledges the invalidation. In E the block is clean, so either reply is correct. On the acknowledgement the directory clears P[0]; if no data came back, it may also clear D. Memory then supplies B to cache 1 (if cache 0 did not), the directory sets P[1] = 1 and D = 1, and cache 1 goes to M.

| Moment | D | P[0] | P[1] | Cache 0 | Cache 1 |
|---|---|---|---|---|---|
| Initial | 0 | 0 | 0 | I | I |
| After cache 0 RD B | 1 | 1 | 0 | E | I |
| After cache 0 acknowledges | 1, or 0 if no data returned | 0 | 0 | I | I |
| After cache 1 WR B | 1 | 0 | 1 | I | M |

The final states, cache 0 in I and cache 1 in M, are the ones snooping would produce.

### Why this beats a bus

Two things improve. First, independence: while cache 0 works with B's slice, cache 1 can be handling a different block through a different slice at the same time, without breaking coherence. A bus allows one transaction at a time. Second, traffic: the directory contacts only the caches whose presence bits say they may hold the block. B was used by caches 0 and 1 only, so the other six cores saw no messages at all, where snooping would have broadcast both requests to every cache.

Note: both sources set D = 1 when a read grants E, even though the data is clean. This follows from the definition of D as "possibly dirty": a cache in E may move to M without telling anyone, so the directory must assume it might. Directories that set D only when a cache takes the block in M differ on this point.

## Directory example and MOESI directory quiz

### A four-core directory example

Four cores have private caches 0 to 3, each next to one directory slice: X, Y, Z, W. For simplicity each slice tracks one block of the same name. An entry holds the D bit and one P bit per cache, as in the previous section. States are M, E, S and I.

Three misses start at about the same time:

| Cache | Operation | Goes to | Result |
|---|---|---|---|
| 0 | WR X | slice X | no holders; cache 0 gets X in M; entry X: D = 1, P[0] = 1 |
| 1 | RD Y | slice Y | no holders; cache 1 gets Y in E; entry Y: D = 1, P[1] = 1 |
| 2 | RD Y | slice Y, via the network | still in flight |

Slices X and Y sit next to caches 0 and 1, so those two misses stay local; cache 2's read crosses the network and arrives later.

When cache 2's RD Y arrives, entry Y shows P[1] = 1, D = 1, so the directory forwards the read to cache 1. Cache 1 has not written; it goes from E to S and acknowledges without data. The directory clears D, sends the data from memory to cache 2 and sets P[2] = 1. Cache 2 ends in S.

Meanwhile cache 1 issues WR X. Entry X shows P[0] = 1, D = 1, so the directory forwards the write to cache 0, which sends its data and goes to I. The directory clears P[0], sets P[1] = 1 and keeps D = 1. Cache 1 ends in M for X.

Note: the source first says cache 0 issues WR X, then has cache 1 "still being accessed via WR X" and ending in M while cache 0 goes to I. Only two writes to X, by cache 0 and then cache 1, fit those final states. The source also omits clearing P[0].

The X and Y traffic barely interact: different slices, different caches, only network delay in common. On a network with many paths they do not compete, as two requests on one bus would.

### Invalidating several sharers

Cache 3 then does WR Y and misses to slice Y. The entry shows P[1] = P[2] = 1, D = 0. The directory sends invalidations to caches 1 and 2; both go to I and acknowledge. With both acknowledgements in, the directory clears P[1] and P[2], sends the data to cache 3, sets P[3] = 1 and D = 1. Cache 3 ends in M.

Only caches 1, 2, 3 and slice Y took part. Cache 0 and the other slices stayed free.

### MOESI directory quiz

Four cores C0 to C3 with private caches run MOESI (the states above plus O). Block A's entry is in slice 0; no cache holds A at first. Only A is accessed, so A leaves a cache only through coherence invalidations, never through replacement. The sequence: S1 C0 RD A, S2 C0 WR A, S3 C1 RD A, S4 C2 RD A, S5 C3 RD A, S6 C0 WR A.

**Quiz:** Count (a) requests from caches to the directory, (b) requests the directory forwards (not necessarily as many as in (a)), (c) replies the directory receives, (d) responses the directory sends.

**Answer:** (a) 5, (b) 4, (c) 4, (d) 5. Cumulative counts for (a) Req, (b) Fwd, (c) Reply and (d) Resp, with states after each step:

| Step | States {C0,C1,C2,C3} | Req | Fwd | Reply | Resp | What happens |
|---|---|---|---|---|---|---|
| S1 | {E,I,I,I} | 1 | 0 | 0 | 1 | no holders; memory supplies A, C0 gets E |
| S2 | {M,I,I,I} | 1 | 0 | 0 | 1 | E allows a silent write |
| S3 | {O,S,I,I} | 2 | 1 | 1 | 2 | forwarded to C0, which replies with data and goes to O |
| S4 | {O,S,S,I} | 3 | 1 | 1 | 3 | directory answers C2 from memory |
| S5 | {O,S,S,S} | 4 | 1 | 1 | 4 | same for C3 |
| S6 | {M,I,I,I} | 5 | 4 | 4 | 5 | C0 in O must ask; 3 invalidations, 3 acknowledgements, then the response to C0 |

In S4 and S5 the O state buys nothing. The presence bits show that C0 and C1 hold A. The lecture serves C2 and C3 from memory without forwarding anything, because the directory no longer sees the block as dirty. The directory forwards whenever a presence bit and D are both 1, so D must have been cleared in S3. The lecture does not say how memory got C0's data; for memory to be correct, it must have captured the data when C0 replied in S3. The directory then treats A as clean and answers from memory, and C0's O copy goes unused. C0's copy is in O, but the directory entry treats A as clean, which is why C0 is never asked to supply data. A D-plus-P entry has no way to record that C0 holds A in O rather than S, so it cannot route the read to C0 instead. A richer entry would.

The totals pair up: each request gets one response (5 and 5), and each forwarded message gets one reply (4 and 4): C0 answers the S3 read with data, and in S6 the directory collects every invalidation acknowledgement before granting write access.

Note: the source's states column shows states before the step for S1 and S2 and after it later. It ends S6 with C0 in E; after a write, MOESI gives M. Its S6 row shows 4 forwarded while the comment describes 3 invalidations; 4 is cumulative, 1 from S3 plus 3. Its table never shows C0 in M, yet the S3 comment calls O a "downgrade" from M. Its "cannot identify the owner" in S4 is loose: the presence bits identify holders; the missing piece is O versus S.

## Coherence misses, true and false sharing

### A fourth C

Lesson 14 sorted cache misses into the "three Cs":

| Miss type | Cause |
|---|---|
| Compulsory | The block is accessed for the first time, so it was never in the cache and misses by default. |
| Capacity | The block does not fit in a cache of the given size. |
| Conflict | The cache lacks the associativity to hold the incoming block alongside the blocks already in its set. |

A coherent multi-core system adds a fourth: the **coherence miss**. The block was in the cache, but a coherence action removed it. The standard case: this core reads a block, another core writes the same block (which, under write-invalidate, invalidates this core's copy), and this core's next read misses. A multi-core system therefore has four Cs: compulsory, capacity, conflict and coherence.

The lecture figure shows the three Cs extended with coherence as a fourth category, which it splits into two sub-types.

### True and false sharing

- **True sharing:** different cores access the same data. One core writes a word that another core uses, so the coherence miss reflects real communication between them. Every coherence miss shown earlier in this lesson was of this kind.
- **False sharing:** different cores access different data that happen to sit in the same cache block.

False sharing exists because coherence is tracked per block, not per word. If two unrelated variables share a block, a write to one invalidates the other core's copy of the block, and that core misses on a variable nobody else touched. As far as the protocol is concerned, two items in one block are one item.

### False sharing quiz

Memory has two blocks of four words each: block 0 holds A, B, C and D, and block 1 holds X, Y, Z and W (a 16-byte block of four 4-byte words). Caches C0 to C3 start empty.

| Step | Program 1 | Program 2 | Program 3 |
|---|---|---|---|
| S1 | C0: RD X | C0: RD X | C0: RD X |
| S2 | C1: WR X | C1: WR X | C1: WR X |
| S3 | C2: RD A | C2: RD Z | C2: WR W |
| S4 | C3: WR B | C3: WR Z | C0: RD X |

**Quiz:** Which programs produce false-sharing misses? (Select all that apply: Program 1, Program 2, Program 3.)

**Answer:** None of them. A miss is a coherence miss only when the cache held the block before and lost it to another core's write. Most accesses here are a cache's first touch of a block, so they are compulsory.

Program 1, step by step:
- S1: C0 has never held block 1, so RD X is a compulsory miss.
- S2: C1 has never held block 1, so WR X is a compulsory miss. It invalidates C0's copy, but C0 never reads block 1 again.
- S3: C2 has never held block 0, so RD A is a compulsory miss.
- S4: C3 has never held block 0, so WR B is a compulsory miss.
- Four compulsory misses, no coherence misses of any kind.

Program 2, step by step:
- S1 and S2: compulsory misses in C0 and C1, as in program 1.
- S3: C2 has never held block 1, so RD Z is compulsory.
- S4: C3 has never held block 1, so WR Z is compulsory. It invalidates the copies in C1 and C2, but no one reads afterwards.
- Again four compulsory misses and no coherence misses. Z and X share a block, which looks like a setup for false sharing, but nothing returns to the block after losing it.

Program 3, step by step:
- S1 and S2: compulsory misses in C0 and C1. C1's WR X invalidates C0's copy of block 1.
- S3: C2 has never held block 1, so WR W is compulsory. It invalidates C1's copy; C0's copy is already invalid.
- S4: C0 reads X again, but its copy was invalidated in S2. This is a coherence miss, the only one in the three programs.
- It counts as true sharing because C1 wrote X itself, the same word C0 had read. The S3 write to W also touched the block, but the miss would have happened from S2 alone, and C0 really needs the new value of X.

So program 3 has one true-sharing miss, and no program has a false-sharing miss.

## Lesson wrap-up

When each core has a private cache, the hardware must keep those caches coherent, or shared-memory programs read stale values and behave incorrectly. This lesson covered the main ways to do it: snooping with update or invalidate, the MSI family of protocols and its O and E extensions, and directories. The next lesson covers how cores coordinate their work in a parallel program, that is, synchronization.
