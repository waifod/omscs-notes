# Lesson 22 - Many Cores

## Many-core challenge 1: coherence traffic on a shared bus

This last lesson asks what happens when a large number of cores sit on one chip. Most of the answers reuse ideas from earlier lessons: snooping and directory coherence, cache hierarchies, power and frequency, and multithreading. The opening figure lists the challenges a many-core processor faces; this topic covers the first one, coherence traffic, and later topics take the rest in turn.

### Why traffic grows with core count

Recall from the coherence lesson (Lesson 19) that a write to a shared memory location invalidates the copies held by other cores. Those cores then miss the next time they touch the block. Both the invalidation messages and the resulting misses travel over the shared bus, so they all count as coherence traffic.

Adding cores makes this worse in a chain:

- More cores issue more writes per second, so more invalidations and more coherence misses reach the bus per unit time.
- The bus throughput required to carry that traffic therefore rises with the core count, and at some point it exceeds what the bus can deliver.

### Why the bus is the bottleneck

A bus carries one request at a time. Part of the reason is coherence: snooping relies on the bus to put all writes into a single order that every core observes. The same property that makes the bus useful for coherence also caps its throughput, and once demand passes that cap, cores stall waiting for the bus. More cores only push demand further past it.

### What is needed instead

Two changes together remove the dependence on the bus:

| Problem | Fix |
|---|---|
| One shared medium carries all traffic and saturates | A scalable on-chip network whose total throughput grows with the number of cores |
| Coherence needs the bus to serialize every write | Directory coherence (Lesson 19), where a directory orders accesses to each block, so no single bus has to serialize everything |

The lecture asks for both: the network supplies the throughput, and the directory removes the need for the bus to order every write. The next topic describes what such a network looks like.

## Network on a chip: mesh and other topologies

The previous topic ended with a requirement: an on-chip interconnect whose throughput grows with the number of cores. This topic looks at what such a "network on a chip" looks like and why a mesh meets the requirement where a bus does not.

### Tiles on a shared bus

A **tile** is one core together with its level 1 (L1) cache. In the conventional design every tile hangs off one shared bus, and all cache misses and coherence messages travel over it.

The lecture figure shows eight tiles on a single bus. Suppose a group of four tiles, on its own bus, uses half of that bus's throughput, and a second identical group of four uses the other half. Joining the two groups onto one bus puts all eight cores' traffic on it. Two things get worse at once:

- The bus is longer, because it has to reach more tiles, so each transfer is slower and the bus's throughput drops.
- The bus carries more traffic, because there are more cores generating misses and invalidations.

Throughput demand rises while throughput supply falls. The bus saturates quickly as tiles are added, and at high core counts it degrades badly.

### The mesh

A **mesh** connects each tile only to its adjacent tiles, with an individual link to each neighbour. There is no longer a single wire that every tile sees, so there is no bus-wide broadcast. Any tile can still reach any other tile: a message travels hop by hop, possibly through intermediate tiles, along a path of links.

The gain comes from concurrency. Different pairs of tiles use different links, so many transfers proceed at the same time over independent paths. The total throughput of the mesh is therefore several times the throughput of any one link. The links are also short, since each one only spans the distance to a neighbour, and short links can run faster, which raises the total further.

The figure's second panel shows a 16-tile mesh. It has many independent links.

Adding cores enlarges the mesh. Total traffic goes up, but so does the number of links and with it the network's total throughput. Capacity scales with demand, which is the property the bus lacks. A mesh therefore scales much better with core count than a single shared bus.

A mesh is also convenient to manufacture. Its links run only between neighbours and never cross one another, so the layout is flat and prints easily on silicon.

### Other topologies

A mesh is one of several **point-to-point networks**, meaning networks built from dedicated links between pairs of nodes rather than one shared medium. The lecture's figure shows the mesh, the torus and the flattened butterfly. The table below lists these and the bus for comparison:

| Topology | Structure | Layout |
|---|---|---|
| Bus | One link shared by all cores | Simple, does not scale |
| Mesh | Each core linked to its adjacent cores | Flat, no crossing links |
| Torus | A mesh whose edge tiles are also linked to the tiles on the opposite edge, wrapping around both horizontally and vertically | Wraparound links cross the grid, so it is less flat than a mesh |
| Flattened butterfly | A more advanced topology | Fancier than a torus; still reasonable to build on a chip |

Of the point-to-point networks, the mesh is the easiest to build. The torus gives up some of that flatness because its wraparound links cross the grid; the flattened butterfly is fancier still but remains reasonable to build on a chip.

The lecture does not go further into topologies. Detailed treatment of these and other network-on-chip topologies belongs to an advanced computer architecture course.

## Mesh vs. bus throughput quiz

This quiz puts numbers on the claim from the previous topic that a mesh scales better than a shared bus.

**Quiz:** A four-core system is arranged as a 2x2 mesh. Each core sends 10 million (10M) messages per second, spread round-robin over the other three cores, with no synchronization between cores. A shared bus can carry at most 20M messages per second in total. The mesh can carry at most 20M messages per second on each link. If the bus or a mesh link saturates, every core cuts its sending rate in proportion until the traffic fits. What is the speedup of the mesh over the bus?

**Answer:** 2. The bus caps each core at 5M messages per second; the mesh never saturates, so each core runs at its full 10M. The working follows.

### The bus

The cores want to send 4 × 10M = 40M messages per second in total. The bus carries 20M, half of that demand. Each core is throttled from 10M to 20M / 4 = 5M messages per second. Measured against the ideal 10M per core, the bus delivers an effective speedup of 0.5.

### The mesh

Label the cores top-left (TL), top-right (TR), bottom-right (BR) and bottom-left (BL). The four links are TL-TR, TR-BR, BR-BL and BL-TL. Each core has two adjacent cores, reached in one hop, and one diagonal core, reached in two hops through either neighbour.

Take TL. It sends 1/3 of its traffic to each of TR, BL and BR. The 1/3 of TL's traffic that is headed for the diagonal core BR is split evenly over the two possible routes, 1/6 through TR and 1/6 through BL. The load TL puts on each link, as a fraction of one core's rate:

| link | direct traffic | diagonal traffic | total from TL |
|---|---|---|---|
| TL-TR | 1/3 | 1/6 | 1/2 |
| BL-TL | 1/3 | 1/6 | 1/2 |
| TR-BR | 0 | 1/6 | 1/6 |
| BR-BL | 0 | 1/6 | 1/6 |

One core's traffic adds up to 1/2 + 1/2 + 1/6 + 1/6 = 4/3 of its rate across the four links. The total exceeds 1 because diagonal messages use two links each.

By symmetry, each core adds 1/2 to the two links it touches and 1/6 to the two links on the far side of the square. Any single link therefore touches two cores, which add 1/2 each, and lies opposite the other two, which add 1/6 each:

```
per-link load = 1/2 + 1/2 + 1/6 + 1/6 = 4/3 of one core's rate
              = (4/3) × 10M = 13.3M messages per second
```

13.3M is below the 20M per-link limit, so the mesh does not saturate. Each core sends at its full 10M, and the mesh carries all 40M messages per second of demand. The speedup over the bus is 10M / 5M = 2.

### Scaling beyond four cores

Adding cores makes the bus worse in proportion: the same 20M is split among more senders. A mesh adds links as it adds cores, so its capacity grows almost as fast as the demand. Messages travel more hops in a larger mesh, so per-link load still creeps up, and the mesh saturates only at a much larger core count.

## Many-core challenge 2: off-chip traffic and a shared LLC

The first challenge, coherence traffic that grows with the number of cores, has its fix: a scalable on-chip network such as a mesh, combined with directory-based coherence so that no single bus has to serialize every request. The second challenge (figure 22-011) is off-chip traffic, which also grows with the number of cores.

### Why off-chip traffic grows

Each core needs its own private caches to keep its performance up. A 4-core chip has four L1 caches and perhaps a level 2 (L2) cache; a 64-core chip has 64 L1 caches and a matching set of L2 caches. Adding cores does not make any single core miss more often. The miss rate per core stays roughly constant. The total number of misses, and therefore the number of requests sent to main memory, grows in proportion to the core count.

### Why the pins cannot keep up

Memory requests leave the chip through its pins. Pin count grows much more slowly than core count: doubling the cores might add about 10% more pins, nowhere near 100%. The pins have to stay physically large so they survive being plugged into and pulled out of a motherboard, which caps how many fit on the package.

Taking the lecture's example of 10% more pins per doubling, and assuming off-chip bandwidth scales with pin count, demand per unit of bandwidth rises by about 2 / 1.1 = 1.82 times. Off-chip bandwidth, not the cores, becomes the bottleneck.

| Change when cores double (illustrative, using the 10% example) | Factor |
|---|---|
| Cores | 2x |
| Memory requests (same misses per core) | 2x |
| Pins (and off-chip bandwidth) | about 1.1x |
| Requests per unit of off-chip bandwidth | about 1.82x |

### Fix: a shared last level cache

To avoid saturating the pins, each core must send fewer requests to memory. The standard tool is a shared last level cache (LLC), in current processors usually the level 3 (L3) cache. All cores share it, and its capacity is scaled roughly in proportion to the number of cores, so that the extra misses from extra cores are caught on chip instead of going out to memory.

### Why one big LLC is not enough

A single, monolithic LLC has two problems:

- It is slow. A large array takes longer to access than a small one.
- It has one entry point, the place where an address goes in and data comes out. That entry point sits at some location in the on-chip network. Every core's L2 misses converge on it, so the network links next to it carry a disproportionate share of the traffic. A mesh offers high total throughput only when traffic spreads across many links; one hot spot undoes that, and the problem gets worse as cores are added.

The answer is to keep the LLC logically shared but split it physically into slices spread across the chip, a distributed LLC. How that works, and how an address picks its slice, is the next topic.

## Distributed LLC and slice mapping

### What a distributed LLC is

A distributed LLC is one cache logically and many caches physically. Logically it is a single shared cache: a block lives in exactly one place and is not copied the way private per-core caches copy shared data. A 4 MB distributed LLC therefore holds 4 MB of distinct data, with no capacity lost to replicas.

Physically the LLC is cut into disjoint slices, one per tile. The tile from the network topic now grows: it holds a core, its private L1 and L2 caches, and one slice of the L3 cache, which is the LLC here. The figure shows a 2x2 mesh of four such tiles, each with a core, L1, L2 and an L3 slice, joined by mesh links.

Capacity scales with the core count:

```
L3 size = number of cores × L3 slice size
```

With 1 MB slices and the 4 tiles in the figure, the L3 is 4 × 1 MB = 4 MB. A 16-tile chip with the same slices has 16 MB.

The main gain over one monolithic LLC is the entry points. Each slice has its own, so requests to the LLC spread over many mesh links instead of piling onto the links next to a single entry point.

### Which slice holds a block

On an L2 miss the core must send its request to the slice that owns the block. The mapping has to be a fixed function of the address, so every core computes the same answer.

**Round-robin by set index (block interleaving).** Sets are dealt out to slices in turn: set 0 to slice 0, set 1 to slice 1, and so on, wrapping around. The slice number is the low bits of the set index.

Worked example: 8 cores, an L3 with 1024 sets, 8 slices.

1. The set index needs log2(1024) = 10 bits.
2. 8 slices need log2(8) = 3 bits, so the 3 least-significant bits of the set index name the slice.
3. Each slice holds 1024 / 8 = 128 sets, picked out by the remaining 7 index bits.
4. Set 13 is binary 00 0000 1101; its low 3 bits are 101, so it lives in slice 5. Set 21 (binary 00 0001 0101) also ends in 101 and lands in slice 5 as well.

Adding cores adds slices and sets, so the index and the slice field both grow by a bit each time the core count doubles.

Sequential access works well under this scheme. Consecutive blocks fall in consecutive sets, which sit in different slices, so a streaming access pattern spreads its load across all slices.

The cost is locality. A block is as likely to sit in a slice at the far corner of the chip as in the requesting core's own tile, so many LLC hits pay for several mesh hops.

**Round-robin by page number (page interleaving).** The slice is chosen by the low bits of the page number instead. All blocks of one page then share a slice. The operating system (OS) already decides where pages go in physical memory, so it can pick page frames whose numbers map to the slice of the core that uses them, for example a thread's stack pages in that thread's own tile. LLC accesses become mostly local. Data shared by several cores can sit in only one slice, so it is local to at most one of them; the gain is for data that one core mostly uses, such as a thread's stack.

The figure contrasts the two placements. A small version, with 4 slices and pages of 4 blocks:

| Data | Block-interleaved slice | Page-interleaved slice |
|---|---|---|
| Page 0, blocks 0 to 3 | 0, 1, 2, 3 | 0, 0, 0, 0 |
| Page 1, blocks 4 to 7 | 0, 1, 2, 3 | 1, 1, 1, 1 |
| Page 2, blocks 8 to 11 | 0, 1, 2, 3 | 2, 2, 2, 2 |

Block interleaving smears every page over every slice. Page interleaving keeps each page in one slice and leaves the choice of which slice to the OS. The 4-block page is a toy size chosen for the table; real pages hold far more blocks.

## Distributed LLC quiz

### Setup

The quiz chip has 16 cores in a 4x4 mesh. Each tile holds a core, its private L1 and L2 caches, and one slice of the shared L3 cache, which is the LLC. The L3 has these parameters:

| Parameter | Value |
|---|---|
| Capacity | 8 MB |
| Block size | 256 B |
| Associativity | 16-way set-associative |
| Slices | 16, one per tile |
| Set placement | round-robin over slices: set 0 in slice 0, set 1 in slice 1, ..., set 15 in slice 15, set 16 back in slice 0 |

**Quiz:** The core in tile 0 executes a load word (LW) to address 0x12345678. It misses in both its L1 and its L2. To which tile's L3 slice is the request sent?

**Answer:** Tile 6. The block offset takes the low 8 bits of the address (0x78); the next 4 bits, which are the lowest bits of the set index, pick the slice. Those 4 bits are the hex digit 6.

### Working it out

The rule from round-robin placement is that the slice number is the set index modulo the number of slices. With 16 slices, that is the low 4 bits of the set index.

1. Block offset bits: log2(256) = 8. These are the two low hex digits, 0x78.
2. Drop the offset: 0x12345678 shifted right by 8 bits is 0x123456.
3. Slice bits: 16 tiles need log2(16) = 4 bits, which is exactly one hex digit. The low hex digit of 0x123456 is 0x6.
4. The request goes to the L3 slice in tile 6.

The full set index is not needed, since its least significant bits already name the tile. For the curious, here it is anyway, because it confirms the shortcut:

- Number of blocks: 8 MB / 256 B = 2^23 / 2^8 = 2^15 = 32,768.
- Number of sets: 32,768 / 16 ways = 2,048, so the index is log2(2,048) = 11 bits (address bits 8 to 18).
- Sets per slice: 2,048 / 16 = 128.
- Set index: 0x123456 AND 0x7FF = 0x456 = 1110.
- Slice: 1110 mod 16 = 6, since 69 × 16 = 1104 and 1110 - 1104 = 6.
- The remaining high bits form the tag: 0x123456 shifted right by 11 bits is 0x246.

Both routes give tile 6.

### The address split

For a 32-bit address, with bit 0 on the right, the eight hex digits split as follows:

| Hex digit | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Binary | 0001 | 0010 | 0011 | 0100 | 0101 | 0110 | 0111 | 1000 |
| Bits | 31-28 | 27-24 | 23-20 | 19-16 | 15-12 | 11-8 | 7-4 | 3-0 |
| Field | tag | tag | tag | tag (bit 19), index (18-16) | index | slice (low 4 index bits) | offset | offset |

The tag is bits 31 to 19 and the index is bits 18 to 8. The tag and index boundary falls inside the fourth digit, between bits 19 and 18. It does not matter for the slice.

## Many-core challenge 3: directory size, on-chip and partial directory

### Where we are

This topic opens with the running list of many-core problems (figure 22-016). Two are already handled. Coherence traffic on the chip grows with core count, and a scalable on-chip network such as a mesh, combined with directory coherence, absorbs it. Off-chip traffic also grows with core count, and a large, shared, distributed LLC cuts the number of memory requests that leave the chip.

The third problem comes from the first fix. Directory coherence needs a directory, and a traditional directory keeps one entry for every memory block. With many gigabytes of main memory, that is billions of entries. No chip has room for that.

### The directory has to live on the chip

Moving the directory off chip is not an option. The private caches are fast; if every coherence action had to consult a directory sitting in slow memory, the latency of that lookup would cancel most of the reason for having fast caches.

The first design question has an easy answer. The home node of a block, the tile that holds the block's directory entry, is the same tile that holds the block's LLC slice. Figure 22-017 shows this: each tile contains a core, its private L1 and L2 caches, an LLC slice, and a directory slice next to that LLC slice. The reason is traffic. When the directory entry says no private cache holds the block, the next step is to fetch it from the LLC. If the directory and the LLC slice sat in different tiles, every such case would add a round trip across the network between them. Putting them together removes that traffic, and the request was going to that tile anyway.

### Partial directory

The second question is harder: how to avoid an entry per memory block. An LLC slice stores data only for blocks actually in it, but a naive directory slice would still need an entry for every memory block that could ever map to that slice.

The insight is that a block held in no private cache is shared by no tile. Its directory entry would have every presence bit (the per-tile bit saying "this tile may have a copy") equal to 0. An all-zero entry carries no information, so it need not be stored. Blocks that sit only in the LLC or in main memory get no entry; their absence implies "no sharers".

A **partial directory** follows from this:

- It has a fixed, limited number of entries.
- An entry is allocated only for a block with at least one presence bit set to 1, meaning the block may be in at least one tile's private L1 or L2.

The number of blocks held in private caches at any moment is limited by the total private cache capacity, so the partial directory can be far smaller than one entry per memory block. With enough allocations a slice still runs out of entries, which leads to the quiz.

### Quiz

Figure 22-019A shows a partial directory with every entry in use and a new block that needs one.

**Quiz:** The on-chip partial directory has run out of entries. What can be done?

**Answer:** Replace an existing entry, choosing the victim with a replacement policy such as least recently used (LRU). This is the same answer as for a full cache: when there is no free slot, evict something.

### Replacing a directory entry

Figure 22-020 shows what eviction involves. Let E be the victim entry chosen by LRU. The new entry will be installed with one presence bit set, for the tile that just requested the block. E cannot simply be overwritten, because some of its presence bits may be set, and those tiles still hold copies that the directory would then stop tracking.

The procedure:

1. For each presence bit set in E, tell that tile's private caches to invalidate the block. A cache that holds a modified copy sends the data back and then invalidates.
2. When all invalidations are done, every presence bit in E is 0.
3. Drop E and install the new entry in its slot, with the requester's presence bit set to 1.

This drives the directory and the private caches back into agreement before the entry disappears. It also has a side effect. The tiles that lost their copies will miss the next time they touch that block, and the cause is neither true sharing nor a lack of cache space in the tile. These invalidations come from the directory's limited capacity, not from coherence. The result is a distinct kind of cache miss that fits none of the four usual categories (compulsory, capacity, conflict, coherence). The lecture does not give it a name; "directory-replacement miss" describes it.

## Many-core challenge 4: power budget and per-core frequency

### Where we stand

The lecture reopens its list of many-core challenges (figure 22-021). Coherence traffic, off-chip traffic and directory size now have fixes; the power budget is the newest entry.

### The new problem

The chip has a fixed power budget, say 100 W. That budget is split among the cores, so each added core lowers the power available per core. Less power per core means a lower voltage and frequency per core. A single-threaded program uses one core either way, so it runs slower on a chip with more cores. With 64 cores, a single-threaded program would get only 1/64 of the chip's power budget. Adding cores makes a single-threaded program slower, which is not the usual direction of progress.

### How much slower

Dynamic power is

```
P = c × V² × f
```

where c is a constant (capacitance and activity), V the supply voltage and f the clock frequency. Voltage has to scale roughly with frequency (V ∝ f), so

```
P ∝ f² × f = f³,   which gives   f ∝ ∛P
```

Worked example (figure 22-022, which compares one core at 100 W with two cores at 50 W each):

1. One core takes the whole 100 W and runs at f1 = 3.8 GHz.
2. Two cores split the budget, 50 W each, so P2 = P1 / 2.
3. Frequency scales with the cube root of power: f2 = ∛(1/2) × f1.
4. ∛(1/2) ≈ 0.794, which the lecture rounds to 0.8.
5. f2 = 0.8 × 3.8 GHz ≈ 3.0 GHz.

Halving the power per core costs only about 20% of the frequency, because of the cube root. The single thread still loses that 20%.

Whether the extra cores pay for that slowdown depends on how much parallelism the program has; the next topic works through that tradeoff as a quiz.

## Performance vs. number of cores quiz

This quiz puts numbers on the power-budget problem from the previous topic. A chip has a fixed budget, so each extra core gets a smaller share of it, and dynamic power grows roughly with the cube of frequency (P ∝ f³). More cores therefore means more parallel work but slower cores. The question is which effect wins.

### Setup

The quiz slide (figure 22-024A) gives a program whose single-core run time splits by how much parallelism is available at each moment:

| Available parallelism (cores that can be busy) | Share of single-core time |
|---|---|
| 1 | 20% |
| 2 | 30% |
| 3 | 40% |
| 4 | 10% |

For 20% of the single-core run only one core has work, for 30% two cores could have work, and so on. The chip has a 100 W budget. One core using all 100 W runs at 5 GHz and finishes the program in 100 s.

**Quiz:** With the same 100 W split evenly, what frequency does each core reach, and how long does the program take, on (a) 2 cores and (b) 4 cores?

**Answer:** (a) 4 GHz, 75 s. (b) 3.2 GHz, 79.4 s. The 4-core chip is slower than the 2-core chip; the working follows.

### Frequency per core

Because P ∝ f³, the frequency scales with the cube root of the power share.

- 2 cores: 50 W each, a share of 1/2. ∛(1/2) ≈ 0.8, and 0.8 × 5.0 GHz = 4.0 GHz.
- 4 cores: 25 W each, a share of 1/4. ∛(1/4) ≈ 0.63, and 0.63 × 5.0 GHz = 3.15 GHz, which the lecture rounds to 3.2 GHz.

### Execution time

The time has to account for two changes at once: the parallel phases shrink, and every phase runs at the lower clock. Start from the 100 s single-core time, compute the fraction left after parallelism at the original clock, then stretch it by the frequency ratio.

A phase with parallelism k runs in 1/k of its single-core time, but only up to the number of cores present.

2 cores. Every phase with parallelism 2 or more is capped at 2 cores, so 80% of the work is halved:

- 0.20 × 1 + 0.80 × 1/2 = 0.20 + 0.40 = 0.60
- Unscaled time: 0.60 × 100 s = 60 s
- Clock scaling: 60 s × (5.0 / 4.0) = 60 × 1.25 = 75 s

4 cores. Each phase gets its full parallelism:

- 0.20 × 1 = 0.200
- 0.30 × 1/2 = 0.150
- 0.40 × 1/3 = 0.133
- 0.10 × 1/4 = 0.025
- Sum: 0.508
- Unscaled time: 0.508 × 100 s = 50.8 s
- Clock scaling: 50.8 s × (5.0 / 3.2) = 50.8 × 1.5625 = 79.4 s

Note: 79.4 s uses the rounded 3.2 GHz. With the unrounded 3.15 GHz the result is 50.8 × 5.0 / 3.15 ≈ 80.6 s. The 2-core figure carries a similar rounding (∛(1/2) is 0.794, not 0.8). Neither changes the ranking.

### Summary

| Configuration | Power per core | Frequency per core | Execution time |
|---|---|---|---|
| 1 core | 100 W | 5.0 GHz | 100 s |
| 2 cores | 50 W | 4.0 GHz | 75 s |
| 4 cores | 25 W | 3.2 GHz | 79.4 s |

Of the three configurations, two cores are fastest (a 3-core chip, not in the quiz, would come in slightly lower, at about 74.5 s under the same model). Going from 2 to 4 cores buys extra parallelism only in the 50% of the run with parallelism 3 or 4, and pays for it with a lower clock on the entire run. Under a fixed power budget the best core count is the one that balances clock frequency against the parallelism the program offers; past that point, more cores make the program slower.

## Boosting frequency when parallelism is low (turbo)

The quiz in the previous topic showed that, under a fixed chip power budget, adding cores past some point makes a program slower: each core gets a smaller share of the watts, so it runs at a lower voltage and frequency. That conclusion holds only if voltage and frequency are fixed at design time. Real chips can change them while running. When the program has little or no parallelism and only one or two cores are busy, the chip can raise the clock on the active cores so that they consume the power the idle cores are not using. Intel calls this "Turbo" mode. The idea is to spend the full chip budget at every moment, whether that means many slow cores or a few fast ones.

### Laptop example: Intel Core i7-4702MQ

This part, released in the second quarter (Q2) of 2013, targets laptops and other mobile devices.

- Design power limit: 37 W for the whole chip.
- 4 cores, each at a normal clock of 2.2 GHz. This is a maximum; on battery the chip can lower it even with all four cores busy.
- Turbo clock with one core active: 3.2 GHz.

The frequency gain is 3.2 / 2.2 = 1.45x. Using the cube law from the power-budget topic (dynamic power grows roughly as f cubed when voltage tracks frequency), the boosted core draws about 1.45 × 1.45 × 1.45 = 3.05, or roughly 3x, its normal power.

With all 4 cores at 2.2 GHz, each core gets about 37 / 4 = 9.25 W. One core at 3x uses about 27.75 W, which leaves roughly a quarter of the budget unused. The obvious question is why the chip does not go to 4x and use all 37 W on the single core. The limit is heat, not total power. The figure for this example shows the 4-core die with one core running at the turbo clock; its heat spreads into the neighbouring cores. Up to about 3x, the die can still spread that heat across its area so that temperatures stay close to what normal operation at 2.2 GHz on all cores produces. Beyond 3x the chip can no longer spread the heat evenly, and the hot spot around the boosted core becomes the limit.

### Desktop example: Intel Core i7-4771

This part, released in Q3 2013, targets desktop machines.

- Design power limit: 84 W.
- 4 cores at a normal clock of 3.5 GHz.
- Turbo clock: 3.9 GHz.

The frequency gain is 3.9 / 3.5 = 1.114, about 1.11x, and the power increase is 1.114 × 1.114 × 1.114 = 1.38x. At normal clocks each core gets 84 / 4 = 21 W; in turbo the active core uses about 1.38 × 21 = 29 W.

A desktop has better cooling, which is why it can sustain 84 W at all. The catch is that it already runs close to its maximum safe temperature at normal clocks, so there is little thermal headroom left for a boost.

| Chip | Market | Design power | Normal clock | Turbo clock | Clock gain | Power gain |
|---|---|---|---|---|---|---|
| i7-4702MQ | laptop | 37 W | 2.2 GHz | 3.2 GHz | 1.45x | about 3x |
| i7-4771 | desktop | 84 W | 3.5 GHz | 3.9 GHz | 1.11x | 1.38x |

### The general pattern

The two chips illustrate a common trend. Chips designed for low power run well below their physical limits, so they have room to shift the power budget toward one core when the others are idle. Chips that already operate near those limits have little room to shift anything. The laptop part gets the larger relative boost (1.45x against 1.11x), although the desktop part's 3.9 GHz turbo clock is still the faster one in absolute terms.

## Many-core challenge 5: OS thread mapping across SMT, cores and chips

### Where the list stands

By this point the lecture has a fix for four of the many-core challenges: a scalable network with directory coherence, a distributed LLC, a distributed partial directory, and turbo. The recap slide (figure 22-027) adds the last one.

The remaining problem is that the OS can be confused about what hardware it is scheduling on. This happens on systems with any of three features, and often all three at once:

- Simultaneous multithreading (SMT): each core runs several hardware threads.
- Multiple cores on a chip, which share caches.
- Multiple chips, each of them a multi-core processor.

### A machine with all three

The example machine (figure 22-028) is not hypothetical; such systems are sold:

- a dual-socket motherboard, so two chips;
- 4 cores per chip;
- 2-way SMT per core.

The number of hardware threads is 2 chips × 4 cores × 2 threads = 16. To the programmer and to the OS, the machine can run 16 threads at once: 16 single-threaded programs, one program with up to 16 threads, or any mix. A simple OS treats all 16 hardware threads as 16 equivalent "cores". The figure draws the 16 hardware threads as 16 identical "core" boxes, with the real chip and core grouping hidden behind them, and marks the 3 runnable threads that the OS places on those boxes.

Assume the OS numbers slots so that each core's two SMT threads are adjacent. This is one common scheme; the lecture does not fix one.

| Chip | Core | Slots |
|---|---|---|
| 0 | 0, 1, 2, 3 | 0-1, 2-3, 4-5, 6-7 |
| 1 | 0, 1, 2, 3 | 8-9, 10-11, 12-13, 14-15 |

### Placing 3 threads

Suppose 3 threads are ready to run. A topology-blind OS puts them in the first 3 slots. Under this assumed numbering, slots 0 and 1 are the two SMT threads of the same core, and all three slots are on chip 0. Two threads now compete for one core's pipeline and its private caches, all three share one chip's LLC, and chip 1 sits idle. The naive mapping also leaves the second chip's large cache unused, so the system gets only about half of its total cache capacity.

A smarter policy spreads the threads out to reduce competition for resources such as cache capacity. The preferred order:

1. One thread per chip, until every chip has one. Each chip brings its own LLC, so this maximizes total cache capacity.
2. Then one thread per core within each chip, until every core has one. Two SMT threads on one core compete for issue slots and the other resources of the out-of-order pipeline, so a thread that has a core to itself runs faster.
3. Only then put more than one thread on a core using SMT.

For 3 threads on this machine that gives: thread A on chip 0 core 0, thread B on chip 1 core 0, thread C on chip 0 core 1. No two threads share a core, and the load is split across both chips.

### Caveat

The policy only works if the OS knows the hardware topology: which slots are SMT siblings, which cores share a chip. Most well-known operating systems, such as Windows and Linux, do detect this and schedule threads accordingly.

## Many-core challenges summary and course outro

The lesson closes by filling in the last row of its running challenge list (figure 22-029). Every problem that appears as the core count grows now has an answer:

| Challenge | Solution |
|---|---|
| On-chip coherence traffic | Scalable on-chip network with directory-based coherence |
| Off-chip memory traffic | Large, shared, distributed LLC |
| Directory size | Distributed partial directory: tracks only blocks with non-zero presence bits, replaces entries by a replacement policy, and invalidates the on-chip cached copies when an entry is evicted |
| Fixed power budget | Turbo: when the program has little parallelism, raise the frequency of one core to use the whole chip budget and finish sooner, limited by cooling |
| OS confusion | A topology-aware OS that knows about SMT, cores that share caches, and multiple multi-core chips, and maps threads accordingly |

Of the five, only the last fix is in software. The two-socket, 4-core, 2-way SMT machine from the previous topic offers 16 hardware threads; the hardware cannot make the OS use them sensibly.

### Course outro

This lesson looked at modern and likely future many-core processors, and it ends the third and final part of Prof. Prvulovic's high-performance computer architecture course (CS 6290). The three parts covered:

1. The internals of a modern out-of-order processor.
2. The memory hierarchy behind that processor.
3. Multi-core and multi-threaded execution on it.
