# Lesson 14 - Advanced Caches

## Improving cache performance: the AMAT levers

This lesson moves past the basic cache and looks at multi-level caches and a set of cache optimizations. They matter for two reasons: overall performance and energy efficiency.

### The AMAT formula

Average memory access time (AMAT), introduced in Lesson 12, is the yardstick for every optimization that follows:

```
AMAT = hit time + miss rate x miss penalty
```

- **hit time** is the time to serve an access that hits in the cache. Every access pays it.
- **miss rate** is how often accesses miss: misses divided by accesses.
- **miss penalty** is the extra cost of one miss, the time to fetch the block from the next level.

The first term is the time every access spends checking the cache. The product `miss rate x miss penalty` covers the cost of misses, weighted by how often they happen.

### The three levers

Since AMAT has three inputs, cache optimizations fall into three groups:

| Lever | What it changes | Where this lesson covers it |
|---|---|---|
| Reduce hit time | First term | Pipelined caches; translation look-aside buffer (TLB) and virtually indexed caches; way prediction; cheaper replacement state |
| Reduce miss rate | miss rate in the product | Larger blocks, prefetching, loop interchange |
| Reduce miss penalty | miss penalty in the product | Overlapping misses in non-blocking caches; cache hierarchies |

Any one lever, or any combination, lowers AMAT, provided the change does not push another term up by more than it saves. That proviso does a lot of work. Several techniques in the following topics trade one term against another; a smaller or less associative cache, for example, cuts hit time but raises the miss rate.

Note: one source names the three levers as hit rate, miss rate and miss penalty. Hit rate and miss rate are complements (hit rate = 1 - miss rate), so they are one lever counted twice. The formula above shows the third lever is hit time; "hit rate" is a slip for "hit time".

## Reducing hit time and pipelined caches

Hit time is the first term of AMAT, and the first lever the lesson pulls.

### Ways to reduce hit time

The obvious methods trade hit time against miss rate:

| Method | Effect on hit time | Cost |
|---|---|---|
| Smaller cache | Faster lookup | Higher miss rate; AMAT may stay flat or get worse |
| Lower associativity | Fewer blocks to search per set | More conflict misses, so higher miss rate |

Both can save cycles on every hit and give them back on the misses. The less obvious methods try to cut hit time while costing little or no miss rate:

- Overlap a cache hit with another cache hit (pipelining, below).
- Overlap a cache hit with the TLB hit (virtually indexed caches, next topic).
- Optimize the lookup for the common case without making the rare case much worse (way prediction, later in the lesson).
- Update the replacement state more cheaply on each hit (cheaper replacement policies, later in the lesson).

### Why pipeline a cache

Suppose a cache takes several cycles per access. An access arrives in cycle N and hits. Another arrives in cycle N+1 and also hits. In a non-pipelined cache the second access cannot start until the first has finished with the array, so it waits. Its effective hit time is

```
Hit Time = Actual Hit + Wait Time
```

where Wait Time is the time spent queued behind the previous access. Pipelining does not shorten the actual hit; it lets back-to-back hits overlap, which drives Wait Time toward zero.

### How to split an array read

A cache is, underneath, a read from a large array, and an array read does not divide neatly into stages. The access does have separable steps, though:

1. The index bits of the address select a set.
2. The tags and valid bits of every block in that set are read out and compared with the address tag. Combining the comparisons tells whether the access hit and in which way.
3. The data of the matching block is read, and the block offset selects the requested bytes, which go to the processor.

A 3-stage pipeline maps onto these steps:

| Stage | Work |
|---|---|
| 1 | Index into the set; read tags and valid bits |
| 2 | Compare tags, decide hit or miss and which way; begin the data read |
| 3 | Finish the data read, apply the offset, return it to the processor |

The lecture begins the data read in stage 2 and finishes it in stage 3. What makes the cache pipelinable is that the tags and valid bits are read first and the data is read only after the hit is known, so those two parts can be separate stages.

### Typical level 1 caches

A level 1 (L1) cache usually has a hit time of 1 to 3 cycles. A 1-cycle cache has nothing to pipeline. A 2-cycle or 3-cycle cache splits naturally into 2 or 3 stages, so L1 caches are typically pipelined in this way.

## TLB and hit time: PIPT, VIVT and VIPT caches

The processor issues virtual addresses, but memory is organized by physical address. The TLB does the translation, and where it sits relative to the cache lookup decides how much it adds to hit time. There are three arrangements.

### Physically indexed, physically tagged (PIPT)

In the plain arrangement the translation happens first:

1. The virtual page number indexes the TLB, which returns the physical frame number.
2. The frame number is joined with the page offset, which is the same in both addresses, to form the physical address.
3. The physical address indexes the cache and supplies the tag for the comparison.

Both the index and the tag come from the physical address, hence the name. This is also called a physically accessed cache, or simply a physical cache. The two lookups are serial:

```
PIPT hit time = TLB hit time + cache hit time
```

With a 1-cycle TLB and a 1-cycle cache, a load needs 1 + 1 = 2 cycles to get its data from a virtual address. The lecture diagram shows this chain: virtual address into the TLB, physical address out, physical address into the cache.

### Virtually indexed, virtually tagged (VIVT)

A virtually accessed cache uses the virtual address for both index and tag. On a hit the TLB is not needed to find the data; it is consulted only on a miss, to get the physical address for the fetch from memory. The promised advantages:

- Hit time = cache hit time, with no TLB latency added.
- No TLB access on a hit, which saves energy.

Two problems keep this from working as advertised.

- **Permissions.** The TLB also holds each page's read, write and execute (RWX) permissions. A real processor must check them on every access, so it reads the TLB on hits anyway, and the energy saving disappears.
- **Per-process addresses.** A virtual address only means something within one process. Two processes can use the same virtual address for different physical data, and a virtually tagged cache cannot tell them apart. The TLB avoids this by holding per-process translations; the cache has no such information. The fix is to flush the cache on every context switch, and each return to a process then starts with a burst of misses.

How bad the flush is depends on scale. Context switches happen roughly every 1 ms, which is millions of cycles at gigahertz clock rates. That sounds rare, but a large cache takes many misses to refill, and the refill is paid again after each switch.

### Virtually indexed, physically tagged (VIPT)

The VIPT cache takes the index from the virtual address and the tag from the physical address, and runs the two lookups in parallel:

1. The index bits of the virtual address select the cache set; the set's tags and valid bits are read out. The virtual tag bits play no part.
2. At the same time, the virtual page number goes to the TLB, which returns the frame number.
3. The frame number is compared with the physical tags read from the set, and hit or miss is decided as usual.

The lecture diagram shows the virtual address split into tag, index and block offset, and used two ways: index bits to the cache array, page number to the TLB, and the TLB output meeting the set's tags at the comparator.

This combines the good parts of the other two designs:

- Like VIVT, the TLB is off the critical path. Since the two lookups overlap, hit time = max(cache hit time, TLB hit time). The TLB is small and normally faster than the cache, so in practice hit time = cache hit time.
- Like PIPT, no flush is needed on a context switch. Lines carry physical tags, so another process whose virtual address maps to the same set still fails the tag check unless it really refers to the same physical data.

Note: one source gives VIPT hit time as max(cache hit time, TLB lookup time), the other as just the cache hit time. They agree; the second is the first under its stated assumption of a TLB faster than the cache array.

One question remains: aliasing, which a VIPT cache avoids only if it is small enough. The next topic explains both.

| Cache | Index from | Tag from | Hit time | Flush on context switch |
|---|---|---|---|---|
| PIPT | physical address | physical address | TLB + cache | no |
| VIVT | virtual address | virtual address | cache (TLB still read for permissions) | yes |
| VIPT | virtual address | physical address | max(cache, TLB), usually cache | no |

## Aliasing and alias-free VIPT cache size

### The aliasing problem

A virtually accessed cache takes the TLB off the path of a cache hit, which is the reason to build one. It also has a built-in correctness problem called aliasing: two or more virtual addresses (VAs) can legally refer to the same physical-memory location. The usual way this happens is `mmap()`. A program maps part of a file at one virtual page, then maps the same part of the same file at a second virtual page in the same address space. Both pages now point at one physical page. This is separate from the context-switch problem above: the two aliases belong to one process, so flushing on a switch does not help. The lecture figure shows one virtual address space with pages A and B drawn as arrows into the same physical page.

If the cache picks its set with virtual index bits, the two aliases can land in different sets. A write through one alias then goes unseen by the other.

### Worked example: two aliases, two sets

Take A = `0x12345000` and B = `0xABCDE000`, both mapped to the same physical location. The cache is 64 kilobytes (KB), direct-mapped, with 16-byte blocks, and virtually accessed (VIVT).

- Block offset: 16 bytes = 2^4, so 4 offset bits (the lowest hex digit; `0x0` = `0000` in binary).
- Number of blocks: 64 KB / 16 bytes = 4K = 2^12 entries, so 12 index bits (the next three hex digits).
- The rest is tag.

| Address | Tag | Index | Offset |
|---|---|---|---|
| A = `0x12345000` | `0x1234` | `0x500` | `0x0` |
| B = `0xABCDE000` | `0xABCD` | `0xE00` | `0x0` |

The sequence:

1. `WR A, 16`: index `0x500`, miss. The block is fetched from memory, which holds the value 4. The cache copy is then updated to 16. In a write-back cache the 16 stays in the cache only; memory still says 4.
2. `RD B`: index `0xE00`, a different set, miss. The block is fetched from memory and returns the stale 4.

B never sees A's write. Since `mmap()` sharing is legal, this is incorrect execution, not a performance issue. Fixing it requires checking every write for other cached copies of the same physical data and invalidating, removing or updating them. That check is expensive and gives back the latency the virtual cache was meant to save. VIVT caches are therefore impractical without costly extra hardware.

### Why VIPT can avoid aliasing

In a VIPT cache, the set index comes from VA bits and the tag comes from the physical address (PA) frame number. Translation replaces the VA page number with the PA frame number but copies the page offset unchanged into the low PA bits. The address-breakdown figure lines these fields up for a cache small enough that the index fits in the page offset:

| Field (low bits on the left) | Block offset | Index | Tag region |
|---|---|---|---|
| VA, for the cache | offset | index | tag |
| VA, for translation | page offset | page offset | page number |
| PA | page offset (same bits) | page offset (same bits) | frame number |

The figure draws the case where index and block offset exactly fill the page offset. In a smaller cache the low tag bits also fall inside the page offset, which is harmless.

If the index and block-offset bits all fall inside the page offset, the virtual index equals the physical index. Two aliases differ only in page number, so they share the page offset, pick the same set, and are matched by the same physical tag. No aliasing.

The catch is size. The property holds only while the cache is small enough for the index to fit in the page offset. With 4 KB pages the page offset is 12 bits. With 32-byte blocks the block offset is 5 bits, leaving 12 - 5 = 7 index bits, or at most 2^7 = 128 sets. With more than 128 sets the index spills into the page-number bits, which change under translation, and aliasing comes back.

**Quiz:** A VIPT cache is 4-way set associative with 16-byte blocks and 8 KB pages. What is the largest size it can have without aliasing?

**Answer:** 32 KB. An 8 KB page is 2^13 bytes, so the page offset is 13 bits. The block offset takes 4 bits (16 = 2^4), leaving 13 - 4 = 9 index bits, so 2^9 sets. Size = 2^9 sets x 2^4 bytes per block x 2^2 blocks per set = 2^15 bytes = 32 KB.

Note: one source shows this quiz only as an image with no answer; the 32 KB answer and working come from another source.

The quiz generalizes. Sets x block size must fit in the page offset, so one way of the cache can be at most one page. Hence:

```
cache size <= associativity x page size
```

The only way to grow an alias-free VIPT cache with a fixed page size is to add ways.

### Real VIPT caches

The lecture slide lists Intel L1 caches, oldest first, each sized at exactly associativity x page size:

| Processor | Associativity | Page size | L1 size |
|---|---|---|---|
| Pentium 4 | 4-way | 4 KB | 16 KB |
| Core 2, Nehalem, Sandy Bridge, Haswell | 8-way | 4 KB | 32 KB |
| Skylake (marked "rumored" in one source) | 16-way | 4 KB | 64 KB |

Note: one source leaves the Skylake page size as "??"; 64 KB / 16 ways = 4 KB, matching the other rows.

Note: the Skylake row does not match the shipped part. Skylake's L1 data cache is commonly documented as 32 KB 8-way. Early Pentium 4 models had an 8 KB 4-way L1 data cache; Prescott moved to 16 KB 8-way. The constraint itself is unaffected.

## Associativity, hit time and way prediction

### The associativity trade-off

Associativity is one more lever on hit time, and it pulls in two directions. The lecture figure for this part sets the two extremes side by side.

| | High associativity | Direct-mapped |
|---|---|---|
| Conflicts between blocks that map to the same set | Fewer, so miss rate falls (good) | More, so miss rate rises (bad) |
| Largest alias-free VIPT cache | Larger, so miss rate falls (good) | Smaller, so miss rate rises (bad) |
| Hit speed | Slower, so hit time rises (bad) | Faster, so hit time falls (good) |

The second row comes from the previous topic: an alias-free VIPT cache is at most associativity x page size, so more ways permit a bigger cache. Hit time grows with associativity while miss rate shrinks. The goal is the miss rate of a set-associative design with the hit time of a direct-mapped one, by cheating a little on associativity.

### Way prediction

Way prediction starts from an ordinary set-associative cache. The index bits select the set as usual. Instead of reading and comparing every tag in that set, the cache guesses which way (line in the set) is most likely to hold the block and checks only that tag first.

- Correct guess: the access costs about what a direct-mapped access costs.
- Wrong guess: the cache falls back to the normal set-associative check of the whole set, with the usual, higher hit time.

This pays off only if the guesses are mostly right. The lecture figure shows index bits picking a set and one predicted way probed first.

A second figure, of a 2-way cache, gives the mental model: the cache first behaves like a smaller direct-mapped cache made of the predicted lines, one per set, and widens to the full set only when that probe fails.

Note: one source says the cache would otherwise read "all of the tags in that line"; it means all tags in the selected set. The same source introduces the 2-way figure as "a relatively small direct-mapped cache"; the figure is 2-way set-associative, and only the predicted half acts like a direct-mapped cache.

### Way prediction performance

The lecture figure for this part compares three caches. AMAT is computed with the formula from the first topic, with miss rate = 1 - hit rate.

| | 32 KB, 8-way set-associative | 4 KB direct-mapped | 32 KB, 8-way with way prediction |
|---|---|---|---|
| Hit rate | 90% | 70% | 90% |
| Hit latency (cycles) | 2 | 1 | 1 if the guess is right, 2 otherwise |
| Miss penalty (cycles) | 20 | 20 | 20 |
| AMAT (cycles) | 4 | 7 | 3.3 |

The 4 KB direct-mapped cache is not arbitrary: 32 KB / 8 ways = 4 KB, so it is the size of one way of the 8-way cache. It stands in for the predicted subset.

Step by step:

1. 8-way, no prediction: 2 + (1 - 0.90) x 20 = 2 + 0.10 x 20 = 2 + 2 = 4.
2. 4 KB direct-mapped: 1 + (1 - 0.70) x 20 = 1 + 0.30 x 20 = 1 + 6 = 7.
3. 8-way with way prediction. Assume the predicted way hits 70% of the time, the same rate as the 4 KB direct-mapped cache; those accesses take 1 cycle. The other 30% pay the full 2-cycle set-associative check. That 30% includes the 20% that hit in another way and the 10% that miss entirely, since a miss is only known after the full check. Hit part: 0.70 x 1 + 0.30 x 2 = 0.7 + 0.6 = 1.3. Miss part: (1 - 0.90) x 20 = 2. AMAT = 1.3 + 2 = 3.3.

The overall hit rate stays at 90% because a wrong guess is resolved by the full 32 KB set-associative lookup.

Note: one source writes the direct-mapped AMAT as 2 + (1 - 0.70) x 20, which equals 8, while labelling the result 7. The table's 1-cycle latency gives 1 + 0.30 x 20 = 7, so the 2 is a typo.

Reading the results:

- The plain 8-way cache beats the 4 KB direct-mapped cache, 4 against 7. It pays one extra cycle on every hit and gets a much lower miss rate in return.
- Way prediction gives the lowest AMAT of the three, 3.3, because it combines the 8-way hit rate with a hit latency that is mostly the direct-mapped 1 cycle.

Note: one source says the extra hit cycle buys a "lower miss penalty". The miss penalty is 20 cycles in every column; what the extra cycle buys is the lower miss rate (10% against 30%).

**Quiz:** (lecture quiz figure) For which caches can way prediction be used? Select all that apply: fully associative, 8-way set-associative, 2-way set-associative, direct-mapped.

**Answer:** Fully associative, 8-way and 2-way. Way prediction needs more than one block per set so there is something to guess. A direct-mapped cache has one block per set and already knows which line to check, so prediction adds nothing.

## Replacement policy and hit time: LRU, NMRU, PLRU

The replacement policy decides which block in a set to evict when a new block needs room (Lesson 12). It also affects hit time, because some policies have bookkeeping to do on every hit, not only on misses.

### Random versus LRU

Random replacement keeps no state. A hit needs no update, so hits stay fast. The price is a higher miss rate, since a random victim is often a block that is about to be used again.

Least recently used (LRU) replacement gives a lower miss rate, but it keeps an ordering counter per line and must check and possibly update those counters on every hit. That costs power and makes hits slower. In an n-way set, one hit can change up to n counters.

Take a 4-way set whose lines W, X, Y, Z hold LRU counters 0, 1, 2, 3, where 0 marks the least recently used line and 3 the most recently used (MRU) line. On a hit, the accessed line becomes 3 and every line that was above it drops by one.

| Hit on | W | X | Y | Z | Counters changed |
|---|---|---|---|---|---|
| (start) | 0 | 1 | 2 | 3 | |
| W (LRU, 0) | 3 | 0 | 1 | 2 | 4 |
| Y (next-most-recent, 2), from start | 0 | 1 | 3 | 2 | 2 |
| Z (MRU, 3), from start | 0 | 1 | 2 | 3 | 0 |

Even the MRU hit, which changes nothing, still has to read all four counters to find that out. The goal is a policy with a miss rate close to LRU and much less work per hit.

### Not most recently used (NMRU)

NMRU approximates LRU by remembering only which line in each set is the MRU line. On a replacement it picks any other line, for example at random.

The state is one MRU pointer per set of log2(n) bits: 1 bit for a 2-way set, 2 bits for a 4-way set. LRU for a 4-way set needs four 2-bit counters, 8 bits in all. So NMRU keeps N times less state than LRU for an N-way set.

Note: one source says NMRU reduces the overhead "to log2(n) such counters" versus n counters. The saving is one log2(n)-bit pointer versus n counters of log2(n) bits each. The same source writes "which of the two sets" where it means lines within a set.

NMRU works reasonably well. Its hit rate is slightly below LRU, and because a hit updates at most one small pointer, hit time can drop. The lecture's point is that if the lower hit rate is what lets the hit time go from 2 cycles to 1, the trade can be worth it. It protects only the MRU line and knows nothing about the order of the rest, so the second-most-recently used line can be evicted early. The next policy stays cheap but tracks the non-MRU lines better.

### Pseudo-LRU (PLRU)

PLRU keeps one bit per line, all starting at 0. An access sets the line's bit to 1. A replacement picks a line whose bit is 0. When setting a bit would leave no 0 bits, all other bits are cleared, so only the just-accessed line keeps a 1.

For an 8-way set this is 8 bits per set, against 3 bits per line (24 per set) for LRU counters. The lecture figures show the stages of the progression below; the bit values are illustrative, not read from the figures:

| Step | Bits (lines 0 to 7) | State |
|---|---|---|
| Start | 0 0 0 0 0 0 0 0 | empty knowledge |
| A few accesses | 1 0 1 0 0 1 0 0 | 1s mark recently used lines |
| More hits | 1 1 1 0 1 1 1 1 | one 0 left |
| Last 0 accessed | (1 1 1 1 1 1 1 1 never stored) | would leave no 0 bit, so the reset below happens at once |
| Reset | 0 0 0 1 0 0 0 0 | other bits cleared: only the MRU bit stays, like NMRU |
| Further accesses | 0 1 0 1 0 0 1 0 | ordering knowledge rebuilds |

PLRU therefore sits between the two extremes. Right after a reset it is NMRU (one bit set). With all but one bit set, the remaining 0 line is exactly the least recently used one, so in that state it matches true LRU. In general it tracks recency at least as well as NMRU and less well than LRU, matching LRU only in the all-but-one state. A hit only sets one bit, so per-hit work stays small.

Both NMRU and PLRU do little on a hit compared with LRU.

### NMRU quiz

**Quiz:** A fully associative cache has 4 lines, uses NMRU, and starts empty. The access sequence is `A A B A C A D A E A A A A B`. What are the fewest and the most misses possible?

**Answer:** Fewest 5, most 6.

```
A A B A C A D A E A A A A B
M H M H M H M H M H H H H ?
```

- A misses into an empty line, then hits.
- B, C and D each miss. The valid bits make the cache fill empty lines first, so none of them evicts anything, even though B is non-MRU when C arrives. Each A between them hits and sets the MRU pointer back to A.
- After D, the cache holds A, B, C, D with A as MRU, so the next A hits.
- E misses and must evict a non-MRU line: B, C or D, chosen at random. A is safe, so the next four A accesses hit.
- If E evicted C or D, the final B hits: misses are A, B, C, D, E, which is 5. If E evicted B, the final B misses too: 6.

The quiz figures show the lines and the MRU pointer after each step as A to D fill the cache. A third source gives this quiz only as an image, with no answer in its text.

## Reducing miss rate: the three Cs and larger blocks

The earlier part of the lesson attacked the hit time term of AMAT. This topic and the next two target the miss rate term. The lecture figure shows the AMAT equation with those two terms marked as the levers.

### The three Cs

To reduce misses you first need to know why they happen. The lecture sorts every miss into one of three causes, the "three Cs". Each has a test: a hypothetical cache in which the miss would or would not still happen.

| Cause | What happens | Test |
|---|---|---|
| Compulsory | First access to a block; the cache has to be warmed up | Would still miss in an infinite cache that starts empty |
| Capacity | Block was evicted because the cache is too small | Would still miss in a fully associative cache of the same size |
| Conflict | Block was evicted because its set ran out of ways (limited associativity) | Would not miss in a fully associative cache of the same size |

The tests are listed in descending order of cache size and associativity: classify a miss by checking an infinite cache first, then a fully associative cache of the real size; a miss that neither of those would take is a conflict miss in the real cache. For example, if an 8 KB direct-mapped cache misses on a block it has seen before, and an 8 KB fully associative cache would miss on it too, the miss is a capacity miss, not a conflict miss.

The obvious fixes follow from the causes:

- A larger cache cuts capacity misses.
- Higher associativity cuts conflict misses.
- A better replacement policy also cuts conflict misses.

Each of these also raises hit time. The rest of this topic and the next two look for ways to lower the miss rate without paying that price. Larger blocks are the first.

### Larger cache blocks

A larger block brings more words into the cache on each miss. If the program then touches those neighbouring words, the accesses hit instead of missing. This works only when spatial locality is good. With poor spatial locality the extra words are never used, but they still take up room. The cache's effective capacity drops, other useful blocks get pushed out, and capacity misses go up. The miss rate rises.

The lecture plots miss rate against block size for several cache sizes. Every curve is U-shaped: it falls to a minimum and then rises again.

| Cache size | Shape of the curve | Best block size |
|---|---|---|
| 4 KB (small) | Starts high, falls, then rises once usable spatial locality runs out | 64 bytes |
| 256 KB (large) | Starts lower, keeps falling past the small cache's optimum, then rises | 256 bytes |

The reason for the shift is the share of the cache filled with unused words. A small cache runs out of room for them sooner, so its optimum comes at a smaller block size. A large cache can absorb more unused words before they start evicting useful data, so it benefits from larger blocks. Note: one source gives the block sizes as bare numbers 64 and 256; the other states bytes, and bytes is the only reading that makes sense here. The figure itself is not reproduced, so the optima cannot be checked independently.

**Quiz:** A larger block size can reduce which kinds of misses? (a) compulsory, (b) capacity, (c) conflict. Select all that apply.

**Answer:** All three, provided there is enough spatial locality.

- Compulsory: suppose a cache with small blocks takes compulsory misses on two blocks, then a third compulsory miss on the block right after the first. With blocks twice as large, that third block would have arrived with the first fetch, so there would be no miss. Put another way, a compulsory miss happens once per block touched for the first time; larger blocks mean the same data spans fewer blocks, so there are fewer first touches.
- Capacity: a program reads an array too large for the cache, then reads it again. The first pass takes compulsory misses. By the time it reaches the end, the start has been evicted, so the second pass takes capacity misses (an infinite cache would not), one per block the array occupies. Larger blocks mean the array occupies fewer blocks, so there are fewer misses.
- Conflict: two blocks that map to the same set keep evicting each other. A larger block fetched on each access brings more of the useful data along, so conflict misses fall.

In practice, compulsory misses nearly always fall as blocks grow. Capacity misses usually fall if the larger block actually captures more spatial locality. Conflict misses probably fall, or stay roughly the same.

## Software and hardware prefetching

Prefetching attacks the miss rate with the same idea as larger blocks: bring data into the cache before the program asks for it. The programmer, the compiler or the hardware guesses which blocks will be used soon and fetches them ahead of time, so the memory latency is paid before the load instead of during it.

The figures contrast the two cases. Without prefetching, the load `LW A` (load word from address A) misses and waits for memory. With prefetching, A is fetched earlier, so `LW A` hits and the latency is hidden.

The outcome depends on the guess:

- A correct guess turns a would-be miss into a hit.
- A wrong guess still leaves the real access as a miss, and adds cache pollution: prefetched data that is not needed soon takes a cache slot and may evict a useful block, which causes an extra miss later.

Prefetching pays off only when good guesses remove misses and bad guesses stay rare.

### Prefetch instructions

The software approach adds prefetch instructions to the instruction set architecture (ISA) and leaves the compiler or programmer to decide where to issue them. Summing a large array is the standard example:

```c
for (int i = 0; i < 1000000; i++)
  sum += a[i];
```

The loop has plenty of spatial locality but little temporal locality, and the array is far larger than the cache, so it misses often. With a prefetch a fixed distance ahead (braces added; the source omits them, which as written would leave only the prefetch inside the loop):

```c
for (int i = 0; i < 1000000; i++) {
  prefetch a[i + pdist];   // pdist >= 1
  sum += a[i];
}
```

Choosing the prefetch distance `pdist` is the hard part:

- Too small (for example 1): the prefetch is too late. It gets a head start, but part of the memory latency still spills into the access.
- Too large: the prefetch is too early. The data arrives long before use and may be evicted by the intervening accesses before it is read.

Note: one source says a too-small distance gives no benefit. The other is more precise: the prefetch still starts before the access, so it hides part of the latency.

The right value also depends on the hardware: a faster processor with the same memory latency needs a larger `pdist`. A tuned value may not carry over to the next hardware generation.

**Quiz:** Consider

```c
for (int i = 0; i < 1000; i++)
  for (int j = 0; j < 1000; j++)
    a[i] += b[i][j];
```

Elements are 8-byte floats. The cache is 16 KB, fully associative, with LRU replacement. One inner iteration takes 10 cycles if it hits; a miss costs 200 cycles. Should the outer loop issue `prefetch a[i + ?]`, and with what distance? Should the inner loop issue `prefetch b[i][j + ?]`, and with what distance?

**Answer:** Yes to both: `a[i + 1]` in the outer loop and `b[i][j + 20]` in the inner loop.

- Inner loop: the prefetch must start one miss penalty before the use. Distance = miss penalty / cycles per iteration = 200 / 10 = 20 iterations, so the block of `b` arrives just in time.
- Outer loop, timing: one outer iteration runs 1000 inner iterations, 1000 x 10 = 10,000 cycles on hits. A prefetch of `a[i + 1]` needs 200 cycles, well within that, so distance 1 is already early enough.
- Outer loop, eviction: one outer iteration brings in 1000 x 8 = 8,000 bytes of `b` (plus one 8-byte element of `a`). The cache holds 16 x 1024 = 16,384 bytes, so `a[i + 1]` survives until the next outer iteration uses it.
- `a[i + 20]` would be wrong: 20 outer iterations stream 20 x 8,000 = 160,000 bytes of `b`, about ten times the cache, so the prefetched element would be evicted before use.

Note: one source calls the inner distance "20 cycles" (it is 20 iterations), calls the 8,000 bytes "per inner-loop iteration" (it is per outer iteration), takes 16 KB as 16,000 bytes, and runs the 200-cycle and 10,000-cycle figures together. Another source has the quiz only as an image.

### Hardware prefetching

Hardware prefetching needs no program change: the processor or cache watches the access stream and guesses what comes next from some locality property. Three common designs:

| Prefetcher | Pattern it detects | What it fetches |
|---|---|---|
| Stream buffer | Sequential block accesses (block k, then k+1, ...) | The following sequential blocks, ahead of use |
| Stride-based | Accesses a fixed distance apart (A, A+d, A+2d, ...) | An address an integer multiple of the stride ahead |
| Correlating | Any sequence that repeats | The block that followed the current one last time |

The stride figures show accesses at a constant interval and the prefetcher reaching an integer multiple of the stride ahead. The prefetcher picks the multiple so that the data arrives just in time, the same timing argument as the choice of `pdist` above, except that the hardware makes the choice.

The correlating prefetcher keeps a history table. In the figures it records "A then B", then "B then C"; when A recurs it prefetches B, and on B it prefetches C. A linked list is the typical use: its nodes sit at arbitrary addresses, but repeated traversals of an unchanged list visit them in the same order.

Note: one source says a stream buffer fetches "the next sequential block"; that is the minimal case. A stream buffer usually runs several blocks ahead, as the other source says, so the data arrives in time.

## Loop interchange

Loop interchange is the last miss-rate technique in the lesson. It needs no hardware support: the compiler does all of it. The compiler swaps the nesting order of two loops so that the inner loop walks memory in the order the data is laid out. Nothing about the cache changes; the program simply stops working against it.

### The bad ordering

Take a loop nest that zeroes a two-dimensional array:

```c
for (int i = 0; i < N; i++)
  for (int j = 0; j < N; j++)
    a[j][i] = 0;
```

C stores arrays in row-major order: `a[j][i]` and `a[j][i+1]` are neighbours in memory, while `a[j][i]` and `a[j+1][i]` are a whole row apart. The address of `a[j][i]` is the base plus `(j * N + i)` times the element size.

The figure in the lecture draws the matrix as rows of memory and marks the access order. With `i = 0` the inner loop touches `a[0][0]`, `a[1][0]`, `a[2][0]`, and so on down the first column; with `i = 1` it goes down the second column. In element offsets:

| access number | original order (inner loop on `j`) | offset | interchanged order (inner loop on `i`) | offset |
|---|---|---|---|---|
| 1 | `a[0][0]` | 0 | `a[0][0]` | 0 |
| 2 | `a[1][0]` | N | `a[0][1]` | 1 |
| 3 | `a[2][0]` | 2N | `a[0][2]` | 2 |
| 4 | `a[3][0]` | 3N | `a[0][3]` | 3 |

In the original order each access lands in a different cache block, and only one element of that block is used. The rest of the block, which holds `a[j][1]`, `a[j][2]` and so on, is needed only when the outer loop comes back for the next column. If one pass down a column touches more blocks than the cache holds (N blocks, one per row), that block has long been evicted by then. The result is roughly one miss per access, with every block fetched once per element it holds.

### The interchanged loop

Swapping the two loops fixes this:

```c
for (int j = 0; j < N; j++)
  for (int i = 0; i < N; i++)
    a[j][i] = 0;
```

The inner loop now steps through consecutive addresses. One miss brings in a block, and the next several accesses hit in it. As an illustration, with 8-byte elements and 64-byte blocks that is one miss per 8 accesses instead of about one per access. The sequential pattern also suits the hardware prefetchers from the previous topic, since a stream buffer is built for exactly this kind of access.

Note: one source writes the `j` loop condition as `i < ...` in both fragments; it should test `j`. The code above uses the corrected form.

### When the compiler may do it

The gain in hit rate is large, but the transformation is not free to apply. The compiler must prove that the interchanged loops compute the same result as the original. In practice that means showing there are no dependences between iterations that the new order would break, such as one iteration reading a value that another writes. Zeroing an array has no such dependences, so the swap is legal. A body like `a[j][i] = a[j-1][i+1] + 1` is different. In the original order, `a[j-1][i+1]` is written in a later outer iteration, so the read sees the old value; after the swap it is written in an earlier outer iteration, so the read sees the new one. The two versions compute different results, and the interchange is illegal. When the compiler cannot prove equivalence, it leaves the loops alone, and the programmer is left with the misses.

## Overlapping misses: non-blocking caches and MSHRs

The earlier topics of this lesson worked on hit time and miss rate. The remaining techniques attack the miss penalty, the cycles lost once a miss has happened. The first of them overlaps misses with each other.

### How much of a miss the processor actually feels

Picture a timeline. The processor completes several instructions per cycle until a load (`LW`) misses in the cache and has to wait for memory. Without anything to overlap it, the processor stalls for the whole miss penalty.

An out-of-order processor keeps going: it executes independent instructions while the load waits in the background. It cannot do this forever. The missing load cannot commit, so the reorder buffer (ROB) eventually fills behind it, or the reservation stations fill with instructions that depend on the load's result. At that point the processor stalls. Part of the miss penalty overlaps with useful work, and the rest is exposed as idle time.

### Blocking and non-blocking caches

Suppose a second load also misses while the first miss is still outstanding.

- In a **blocking cache**, the second miss cannot start until the first one completes. The processor waits out the first miss, then sends the second request, then waits again. Instructions after the second load can still overlap with the second miss, as they did with the first, but the two memory latencies are paid one after the other.
- A **non-blocking cache** supports two things while a miss is outstanding:
  - **hit under miss**: later accesses that hit are served normally;
  - **miss under miss**: a later access that misses is sent to memory right away, without waiting for the earlier miss.

With miss under miss, the second request travels to memory while the first is still in flight, so the two latencies overlap. On the timeline, activity picks up when the first miss returns, decays again, and revives when the second miss returns shortly after.

The lecture's comparison figure sets the two cases side by side, with stall time marked in orange:

| Cache type | Second miss starts | Stall time (two misses) |
|---|---|---|
| Blocking | after the first miss completes | two miss latencies paid back to back, each partly overlapped |
| Non-blocking | immediately | roughly halved |

Overlapping three, four or more misses cuts the effective miss penalty further. Having several memory accesses in progress at once is called **memory-level parallelism (MLP)**. A blocking cache never gives memory more than one request at a time. A non-blocking cache sends overlapping requests, so the memory system must be able to serve them in parallel for the overlap to pay off.

### What miss under miss requires: MSHRs

A blocking cache needs no extra hardware; it just waits. Hit under miss needs nothing special either, since a hit is handled as usual. Miss under miss is the case that needs new state, held in **miss status handling registers (MSHRs)**. An MSHR records a block that has been requested from memory by an in-progress miss, plus the instructions waiting on it.

Note: one source calls the cache that "simply blocks" a "non-blocking cache"; that description is of a blocking cache. The same source also spells MSHRs as "MHSRs" in two places.

The sequence on each miss:

1. The MSHRs track every miss currently in progress.
2. On a new miss, the cache compares the block address with all MSHRs.
   - **No match: a (true) miss.** The request is for a different block. The cache allocates a free MSHR, sends the request to memory and records which instruction to wake when the data arrives.
   - **Match: a half-miss.** A fetch of this block is already under way. The cache adds the instruction to the existing MSHR and sends nothing new. In a blocking cache this access would have been a hit, because the first miss would already have filled the block before the access was tried. It is a miss only because the non-blocking cache tries it early. The no-match case, by contrast, is a true miss: it would miss in a blocking cache too.
3. When the data comes back, the cache wakes every instruction recorded in that MSHR and frees the MSHR for the next miss.

A miss and a half-miss to the same block need not touch the same word. The common case is a program reading word 1 of a block (a true miss) and then word 2 of the same block (a half-miss).

### How many MSHRs

- 2 MSHRs give a large benefit over a blocking cache.
- 4 are better.
- 16 to 32, on the order of tens, still help.

Memory latency is long, so it pays to keep issuing requests during it. Each extra MSHR allows one more distinct block in flight and raises memory-level parallelism.

**Quiz:** Which applications get no benefit from miss-under-miss support? (Select all that apply.)
(a) An application that always hits in the cache.
(b) An application with a miss every 1000 instructions.
(c) An application with a miss every 10 instructions.
(d) An application with a miss every 2 instructions.

**Answer:** (a) and (b). With no misses, (a) has nothing to overlap. In (b), after a miss the ROB fills long before the processor reaches the next missing instruction 1000 instructions later, so two misses are never outstanding together. In (c) and (d) the next miss arrives while the previous one is still pending, so sending it to memory early overlaps the two latencies.

## Cache hierarchies and multilevel AMAT

Hit time and miss rate are now covered, and so is the first miss-penalty technique, overlapping misses. A cache hierarchy is the second technique aimed at the miss penalty.

### The idea

In a multilevel cache, or cache hierarchy, a miss in the L1 cache goes to a level 2 (L2) cache instead of main memory. The L1 miss penalty is therefore no longer the full memory latency. It is whatever it costs to service the miss in L2, which the next subsection writes out.

The L2 miss penalty is either the memory latency or, if there is a level 3 (L3), L4 and so on, the same expression one level down.

### AMAT, applied recursively

The single-level AMAT formula still holds at the top:

```
AMAT = L1 hit time + L1 miss rate x L1 miss penalty
```

With one cache, L1 miss penalty was simply main-memory time and the formula stopped there. With a hierarchy it unrolls:

```
L1 miss penalty = L2 hit time + L2 miss rate x L2 miss penalty
L2 miss penalty = L3 hit time + L3 miss rate x L3 miss penalty
...
LN miss penalty = main memory latency
```

Level N of an N-level hierarchy is the last level cache (LLC). It is the one whose misses go to memory, so its miss penalty is the memory access time.

### Worked comparison

Assume a main-memory latency of 100 cycles. The lecture compares two single caches, no cache, and the two combined as L1 and L2.

| Configuration | Hit time (cycles) | Hit rate | AMAT (cycles) |
|---|---|---|---|
| 16 KB cache | 2 | 90% | 12 |
| 128 KB cache | 10 | 97.5% | 12.5 |
| No cache | 100 | 100% | 100 |
| 16 KB L1 + 128 KB L2 | 2 (L1), 12 (L2) | 90% (L1), 75% (L2) | 5.5 |

Step by step, with miss rate = 1 - hit rate:

- 16 KB: 2 + 0.10 x 100 = 2 + 10 = 12.
- 128 KB: 10 + 0.025 x 100 = 10 + 2.5 = 12.5.
- No cache: every access goes to memory, which always "hits", so 100 + 0 x 100 = 100.
- Two levels: first the L1 miss penalty, 10 + 0.25 x 100 = 10 + 25 = 35 cycles. Then AMAT = 2 + 0.10 x 35 = 2 + 3.5 = 5.5.

The 12 listed as L2 hit time is cumulative: the 2 cycles spent checking L1 first plus L2's own 10. The calculation correctly uses 10, because the L1 hit time is already counted once at the front of the AMAT formula. One source states this reading; the other lists 12 in the table and uses 10 in its calculation without comment.

The L2 hit rate drops from 97.5% on its own to 75% in the hierarchy. The next topic explains why, through the difference between local and global hit rates.

### What the numbers say

- Growing a single cache from 16 KB to 128 KB raises the hit rate and the hit time together, and AMAT gets slightly worse (12 to 12.5). A large cache that is slow does not buy much.
- Any cache beats none by a wide margin (12 against 100).
- The hierarchy cuts the effective L1 miss penalty from 100 cycles to 35, and AMAT to 5.5, better than either cache alone. Most accesses get L1's 2-cycle hit time, most of the rest get L2's 10 cycles, and few pay the full 100. The fast hit time of L1 and the high hit rate of L2 complement each other.

### Quiz: L1 versus L2

**Quiz:** Which of these hold for L1 and L2 caches? (a) L1 capacity < L2 capacity. (b) L1 latency < L2 latency. (c) L1 number of accesses < L2 number of accesses. (d) L1 associativity = L2 associativity.

**Answer:** (a) and (b). L2 needs more capacity to catch what L1 misses; otherwise it would mostly pass misses along. L1 sits first because it is fastest, not because it hits more often. (c) is false: every load and store goes through L1, and only L1 misses reach L2, so L1 sees the most accesses. (d) is false in general: L1 gives up capacity and associativity to keep its hit time low, while L2 accepts a longer hit time for more of both.

## Local versus global hit rate and MPKI

### Why L2 seems to get worse in a hierarchy

The multilevel comparison in the previous topic gives the 128 KB cache a hit rate of 97.5% when it is the only cache, but only 75% when it sits as the L2 cache behind a 16 KB L1 cache. A lecture slide covers why the L2 hit rate looks lower inside a hierarchy. Read naively, L2 hits less often than L1 (75% against 90%), so it looks like the worse cache. That reading is misleading.

The L2 cache in the hierarchy does not see every memory reference. The 90% of references that hit in L1 never reach it, and those are the easy ones, the accesses with a lot of locality. What L2 receives is what L1 could not serve: the hard, miss-prone residue, roughly the worst 10% of accesses in this example. A cache that only gets the hard cases will report a lower hit rate on them. The L2 has not become a worse cache; it has been handed a worse workload.

This gives two ways to state a hit rate:

- **Local hit rate:** the hit rate a cache observes over the accesses that actually reach it, after the upstream levels have filtered out the high-locality ones. The 75% is L2's local hit rate.
- **Global hit rate:** one minus the global miss rate, where the global miss rate divides this cache's misses by every memory reference the processor makes. It is the fraction of all references that do not miss in this cache. The 97.5% is L2's global hit rate.

The two numbers are consistent. In the hierarchy, 10% of references miss L1, and L2 misses 25% of those, so L2's global miss rate is 0.10 x 0.25 = 0.025, and its global hit rate is 1 - 0.025 = 0.975, the same 97.5% the cache showed on its own.

When people say a larger cache has a better hit rate, they mean the global hit rate. The local hit rate depends on what the levels above it filter out, so it is not a property of the cache by itself.

Note: one source first describes the global hit rate as the cache's "intrinsic" hit rate measured in isolation, treating it and everything below it as a black box. That description happens to give the right number here, but it is not the definition. The definition, given next, counts this cache's misses against all processor references.

Note: another source says that L2 used alone has a higher hit rate (97.5% against 75%) and then that it looks like it has a lower hit rate. The sentence is garbled. The intended point is that L2's 75% inside the hierarchy makes it look worse than it is.

### Definitions

The slide for this part states the formulas:

```
Global hit rate  = 1 - global miss rate
Global miss rate = (# misses in this cache) / (# all memory references made by the processor)
Local hit rate   = (# hits in this cache) / (# accesses to this cache)
```

The denominators are the whole difference. "All memory references" means every reference the processor issues, including those that never reach this cache. "Accesses to this cache" counts only the references that arrive at it. For L1 the two are the same set, so its local and global rates are equal. For L2 and below they differ.

**Misses per 1000 instructions (MPKI)** is another popular metric, used mainly for caches below L1. It resembles the global miss rate, except that it divides the cache's misses by the number of instructions executed, in thousands, rather than by the number of memory references. Non-memory instructions count in the denominator too.

Note: one source introduces MPKI as a measure of "how often the cache hits." It counts misses, as the name says.

### Quiz

The quiz slide gives a two-level hierarchy and asks for local and global miss rates. One source has the quiz only as an image with no text, and another omits it; the numbers and answers below come from the third source.

**Quiz:** An L1 cache has a 90% hit rate. What are its local and global miss rates?

**Answer:** Local 10%, global 10%. Every processor reference reaches L1, so both rates have the same denominator: 100% - 90% = 10%.

**Quiz:** An L2 cache behind that L1 hits for 50% of the L1 misses. What are L2's local and global miss rates?

**Answer:** Local 50%, global 5%. Only L1 misses reach L2, and L2 misses half of them, so its local miss rate is 50%. Measured against all references, 10% reach L2 and half of those miss, so the global miss rate is 0.10 x 0.50 = 0.05, or 5%. L2's global hit rate is therefore 95%.

Note: the source's explanation calls L2's 50% an "intrinsic/global hit rate." The 50% is the local hit rate; the global figures are a 5% miss rate and a 95% hit rate.

## Inclusion property and lesson outro

### Three possible relationships

Take a two-level hierarchy: an L1 cache in front of an L2 cache, which sits in front of memory. The lecture slide draws exactly this stack. For a block that is currently in L1, there are three possible rules for L2:

| Rule | Is the block also in L2? |
|---|---|
| Neither (no policy) | It may or may not be |
| Inclusion | It must be |
| Exclusion | It cannot be |

Unless the hardware makes an explicit effort to enforce inclusion or exclusion, the first case is what you get: at any moment a given L1 block may or may not also be in L2.

### Worked example: inclusion breaking by itself

Setup: L1 holds 2 blocks, L2 holds 4 blocks. Both are fully associative, both use LRU replacement, both start empty. On an L1 miss that also misses in L2, L2 fetches the block from memory and passes it up to L1, so the block lands in both. On an L1 hit, only L1's LRU order changes; L2 never sees the access.

Lists below are ordered from least recently used to most recently used.

| Step | Access | L1 result | L2 result | L1 after | L2 after | Inclusion? |
|---|---|---|---|---|---|---|
| 1 | A | miss | miss | A | A | yes |
| 2 | B | miss | miss | A, B | A, B | yes |
| 3 | A | hit | not accessed | B, A | A, B | yes |
| 4 | C | miss, evicts B | miss | A, C | A, B, C | yes |
| 5 | A | hit | not accessed | C, A | A, B, C | yes |
| 6 | D | miss, evicts C | miss | A, D | A, B, C, D | yes |
| 7 | A | hit | not accessed | D, A | A, B, C, D | yes |
| 8 | E | miss, evicts D | miss, evicts A | A, E | B, C, D, E | no |

The misses on A through E are all compulsory, since each is a first access. At step 8, L2 is full and must evict its LRU block. From L2's point of view, A was last touched at step 1, so A is the oldest block. From L1's point of view, A is the hottest block in the program. L2 evicts it, and A is now in L1 but not in L2.

The lecture also shows a side path: after steps 1 and 2, access C directly instead of re-accessing A. Both caches miss, L1 evicts A (its LRU block), and L2 holds A, B, C. L1 holds B, C, both of which are in L2, so inclusion still holds there. It is the repeated L1 hits on A that cause trouble, not the miss on C itself.

The general point: L2 sees only L1's misses, so blocks that are hot in L1 look cold to L2. L1 hits do not update L2's LRU state, so over time L2 may choose to replace blocks that L1 still uses constantly. Inclusion does not hold on its own.

### Enforcing inclusion

L2 keeps an inclusion bit per block. The bit is 1 when the block is also present in L1. When L2 picks a victim, blocks with the bit set are not eligible. In the example, A's bit would be 1 at step 8, so L2 would evict B instead, and inclusion would survive.

### Why bother

A natural objection is that inclusion wastes capacity by storing the same block twice, and exclusion would fit more distinct data. Inclusion buys simpler hardware:

- Write-backs from L1 always hit in L2 (see the quiz below), which limits how much buffering and special-case handling the write-back path needs.
- If L1 is write-through, a write that hits in L1 is guaranteed to hit in L2 as well, rather than turning into an L2 miss.
- For coherence with private L1 and L2 caches per core (as in Intel's Core i3, i5 and i7), L2 can filter requests from other processors. If another processor's request misses in our L2, inclusion guarantees the block is not in our L1 either, so L1 need not be probed. Without inclusion, an L2 miss still requires checking L1.

**Quiz:** An L1 and L2 hierarchy maintains inclusion. A dirty block is replaced in L1 and written back to L2. Can this write-back be an L2 hit, an L2 miss, or both? Same question for a hierarchy that does not maintain inclusion.

**Answer:** With inclusion: L2 hit only. The block was in L1 until the replacement, so inclusion guaranteed it was in L2 too, and it stays there until the write-back completes. Without inclusion: either. L2 may still hold the block (hit) or may have evicted it earlier (miss). The second case is the one the hardware must be built to handle, which is why inclusion makes write-backs simpler.

### Lesson outro

This lesson covered how modern processors use multi-level caches and related techniques (shorter hit times, lower miss rates, and smaller miss penalties through overlapped misses and cache hierarchies) to hide the fact that main memory is slow. Why main memory is slow in the first place is the subject of the next lesson.
