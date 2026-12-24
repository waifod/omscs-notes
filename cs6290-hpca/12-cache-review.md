# Lesson 12 - Cache Review

## Locality principle and memory references

Caches are a course prerequisite, so this lesson is a review. It still goes into more detail than a typical review, because virtual memory (Lesson 13) and the advanced caching topics (Lesson 14) build directly on it.

### The locality principle

The **locality principle**: things that will happen soon are likely to be close to things that just happened. Past behavior lets you guess near-future behavior. The course already relied on this for branch prediction (Lesson 4), where a branch's recent outcomes predict its next one. Caches apply the same idea to memory. The lecture slide for this part states the principle at a high level.

**Quiz:** Which of these are *not* good examples of locality? (Select all that apply.)
1. It rained 3 times today, so it will probably rain again today.
2. We ate dinner at 6 PM every day last week, so we will probably eat around 6 PM this week.
3. It was New Year's Eve yesterday, so it will probably be New Year's Eve today.

**Answer:** Only 3. Rain tends to persist for a while, and people eat at habitual times, so 1 and 2 follow the principle. New Year's Eve yesterday guarantees it is *not* New Year's Eve today. That is anti-locality: the past predicts the opposite of what locality would suggest.

### Memory references: temporal and spatial locality

In computer architecture the principle is applied to memory references. Suppose the processor has recently accessed address `x`. The lecture slide gives two consequences:

| Kind | Statement |
|---|---|
| Temporal locality | The processor is likely to access the same address `x` again soon. |
| Spatial locality | The processor is likely to access addresses near `x` soon. |

Both usually hold together: once an address is touched, expect the same address and its neighbors to be touched shortly after.

The two quizzes below use this loop:

```c
int sum = 0;
for (int j = 0; j < 1000; j++)
  sum = sum + arr[j];
```

**Quiz:** Which memory locations have *temporal* locality: `j`, `sum`, or the elements of `arr`?

**Answer:** `j` and `sum`. The variable `j` is the loop counter and the array index, so it is read and updated on every one of the 1000 iterations after its first access. `sum` is initialized before the loop and then read and written on every iteration. Each element of `arr` is read exactly once and never again, so the elements have no temporal locality.

**Quiz:** Which memory locations have *spatial* locality: `j`, `sum`, or the elements of `arr`?

**Answer:** The elements of `arr`. Array elements sit in adjacent memory locations, and iteration `j + 1` reads the neighbor of what iteration `j` read, so the loop sweeps through every element in order. Repeated access to `j` or `sum` says nothing about nearby addresses, so as the quiz frames it they have no spatial locality.

Caveat: when `j` and `sum` live in memory (for example, in unoptimized code), the compiler usually places them near each other on the stack. Accessing one and then the other is therefore a nearby access, and the pair does show some spatial locality in practice. The quiz answer ignores this.

## Library analogy, cache purpose, hits and misses

### The library analogy

The lecture motivates caches with a student who needs information from a library. The library holds a great deal, but every visit is slow: travel to the building, find the shelf, check the book out, come home. The student's lookups also show both kinds of locality from the previous topic:

- Temporal locality: the same definition, say "locality", gets looked up again and again.
- Spatial locality: after one computer architecture lookup, the student tends to look up other computer architecture material soon after.

The lecture figure lists three strategies for the student. The table below summarizes them.

| Option | What the student does | Verdict |
|---|---|---|
| 1 | Go to the library for each lookup, then go home | Wastes time on repeated round trips and gets no benefit from either kind of locality |
| 2 | Borrow the relevant books and keep them at home | Exploits both kinds of locality and hides the library's slowness; the usual choice |
| 3 | Carry the whole library home | Very expensive. It saves the trip to the library, but searching among many shelves is still slow, so the benefit is small |

Option 2 wins. The complaint about option 3 is that it costs a lot and saves only the trip, since finding anything among so many books is still slow. A few relevant books close by beat many books searched slowly. Having everything nearby is not the same as finding it quickly.

### From books to memory

A processor has the same problem with main memory, which is large and slow compared with the processor. Instead of going to memory for every access, the processor keeps a limited subset of recently useful memory contents in a small local store. That store is the cache. The subset has to stay small, or lookups inside it become slow again and the processor is back at option 3.

**Quiz:** Main memory is large and slow relative to the processor, and data accesses show plenty of spatial and temporal locality. On a memory access, what should the processor do? (a) Go to main memory for every access. (b) Keep a small memory inside the core and store retrieved data there for later accesses. (c) Put a huge memory next to the chip, since it cannot fit on the chip, and store all the data there.

**Answer:** (b). It is option 2 of the library: a small store close to the core removes most trips to slow memory and exploits both kinds of locality. Option (a) is the repeated round trip, and option (c) is the library moved home, still large and therefore still slow.

### Cache lookups: hits and misses

The lecture figure shows the processor checking the cache first and going to main memory only when it must. The cache has one hard requirement: it must be fast. Being fast forces it to be small, so most memory locations are not in it at any given moment. Every access therefore ends in one of two ways:

- Cache hit: the requested location is already in the cache. The access is fast and main memory is not touched.
- Cache miss: the requested location is not in the cache. The processor fetches it from main memory, which is slow, and copies it into the cache so that later accesses to it can hit.

Misses are the price of filling the cache with data that is likely to be reused. A program starts with a cold cache and takes a run of misses while the cache warms up. After that, locality keeps most accesses hitting, misses become infrequent, and the program runs mostly out of the cache.

## Cache performance, AMAT, hit time and miss rate quizzes

The lecture asks what makes a cache good, meaning fast as the processor sees it. The summary measure is the average memory access time.

### Average memory access time

Average memory access time (AMAT) is the memory access time seen by the processor, averaged over all accesses. Lower is better; the ideal is 0.

```
AMAT = Hit Time + Miss Rate × Miss Penalty
```

- **Hit Time**: how quickly the cache returns data on a hit.
- **Miss Rate**: the fraction of accesses that miss.
- **Miss Penalty**: the extra cost of each miss, which is in effect the main-memory access time.

Each term pulls the design in a direction:

| Term | What lowers it |
|---|---|
| Hit Time | a small, fast cache |
| Miss Rate | a large cache (holds more) and/or a smart one (better at choosing what to keep) |
| Miss Penalty | little can be done: it is set by main memory, tens to hundreds of cycles, and every miss pays it |

Hit time and miss rate pull against each other. A small, fast cache has a good hit time and a worse miss rate. A large, smart cache hits more slowly, since the extra size and cleverness cost time, but misses less, so the Miss Penalty term shrinks. Cache design is choosing a point between the two.

### Miss time and the alternate form

Miss Time is the total time of an access that misses. The cache is checked first, then memory:

```
Miss Time = Hit Time + Miss Penalty
```

Substituting Miss Penalty = Miss Time - Hit Time into the AMAT formula gives a form with no Miss Penalty:

```
AMAT = (1 - Miss Rate) × Hit Time + Miss Rate × Miss Time
```

Here (1 - Miss Rate) is the hit rate, so this reads as a weighted average of hit and miss times. Expanding it returns the original. Writing MR for Miss Rate, HT for Hit Time and MP for Miss Penalty: (1 - MR) × HT + MR × (HT + MP) = HT + MR × MP.

The original form is the usual one because it matches what the hardware does: every access pays the Hit Time to check the cache, and only some go on to pay the Miss Penalty.

### Quizzes

**Quiz:** Which hold for a well-designed cache? (Select all that apply.) (a) Hit Time < Miss Time; (b) Hit Time > Miss Penalty; (c) Hit Time = Miss Penalty; (d) Miss Time > Miss Penalty.

**Answer:** (a) and (d).
- (a) holds: Miss Time includes Hit Time plus the Miss Penalty. It holds for a poorly designed cache too.
- (b) fails: a cache slower than going to memory directly is worse than no cache.
- (c) fails: this is the break-even point where the cache is no better than memory.
- (d) holds by definition: the difference Miss Time - Miss Penalty is the Hit Time, which is positive.

The takeaway: a good cache needs Hit Time < Miss Time, and ideally Hit Time ≪ Miss Time. The limit is Miss Time = Miss Penalty, which is what a Hit Time of 0 would give. In a well-designed cache, Miss Time and Miss Penalty are close to each other, because their difference is the Hit Time and the Hit Time is small.

**Quiz:** Given Hit Rate = 1 - Miss Rate, which hold for a well-designed cache? (a) Hit Rate > Miss Rate; (b) Hit Rate < Miss Rate; (c) Hit Rate = Miss Rate; (d) Hit Rate is almost 1; (e) Miss Rate is almost 1.

**Answer:** (a) and (d). The Hit Rate is how often an access pays only the cache latency; the Miss Rate is how often it pays full memory latency. Hit Rate should be much larger than Miss Rate, ideally 1 with a Miss Rate of 0. Options (b) and (e) describe a cache that sends most accesses to memory; option (c) sends half of them, which is still far from a Hit Rate near 1.

## Cache size in real processors, cache organization, block size

### How big real caches are

A cache has to be small enough to be fast, but large enough to hold a useful amount of data. Asking "how big is the cache" in a real processor is complicated by the fact that real processors have several caches arranged in levels.

The level 1 (L1) cache is the one that directly services the processor's reads and writes. When an access misses in L1, the processor does not go straight to main memory; it first tries the next-level cache. Later lessons cover those levels.

In recent processors, L1 caches are 16 kilobytes (KB) to 64 KB. That range is a compromise:

| Property | Typical L1 value | Why |
|---|---|---|
| Size | 16 KB to 64 KB | balance of the two rows below |
| Hit rate | about 90% | large enough that only about 10% of accesses go past L1 |
| Hit time | 1 to 3 cycles | small enough to answer quickly |

For comparison, a main memory access takes hundreds of cycles.

### How a cache is organized

Two questions drive the internal organization:

1. Given an address from the processor, how does the cache decide quickly whether it is a hit or a miss?
2. When the cache is full, what gets evicted? Without eviction, the program moves on to new data and the cache drifts from mostly hits back to mostly misses. The section on replacement policies covers this.

The first question needs a fast answer, so the cache is built as a table indexed by some of the bits of the data's address. The lecture figures build this up in steps: first the cache drawn as a plain table; then the table being indexed by a subset of the address bits, which select the entry to check for a hit; then the data portion of each entry, which is what the cache returns on a hit. In short, each entry holds the information used to decide whether an access hits (the section on tags and the valid bit makes this precise) and the data itself.

### Block size

Each entry holds a fixed number of data bytes, the block size (the section on block alignment separates the words block and line).

Small blocks cause trouble. With 1-byte blocks, every byte address maps to its own entry. Instructions such as load word (LW) and store word (SW) touch 4 bytes at once, so one access would need four separate lookups, which makes the cache slower and more complicated. A block should therefore be at least as large as the largest single access, and preferably slightly larger, so a load word or store word usually finds all its bytes in one block.

Spatial locality pushes in the same direction. On a miss, the cache fetches a whole block from memory. If the program has spatial locality, fetching more than the current access pays off, because the neighboring bytes are likely to be used soon.

Large blocks also cause trouble. With a 1 KB block, each miss brings in a lot of data. If spatial locality is weak, most of it goes unused while occupying space, and 1 KB is a large share of a 16 KB to 64 KB cache.

The workable middle is 32 to 128 bytes for L1 caches. That is larger than a typical access and captures most of the spatial locality programs have, without filling the cache with data nobody reads.

### Block size quiz

**Quiz:** A cache is 32 KB with 64-byte blocks. A program accesses scalar variables x1, x2, ..., xN (separate variables, not elements of one array). The accesses have high temporal locality and no spatial locality. What is the largest N that still gives a high hit rate?

**Answer:** 512. With no spatial locality, no two variables share a block, so each variable brought in on a miss occupies a full 64-byte block by itself. High temporal locality means every variable should stay resident for the hit rate to stay high, so the limit is the number of blocks in the cache:

- 32 KB = 32 × 1024 = 32,768 bytes
- 32,768 / 64 = 512 blocks
- one variable per block, so N = 512

The limit counts blocks, not bytes. If each variable is 4 bytes, 512 variables are only 2 KB of useful data in a 32 KB cache. Up to 512 variables the wasted space in each block does no harm to the hit rate. With more than 512, the hit rate falls even though most of the cache holds data nobody asked for.

Each variable uses only a few bytes of its 64-byte block, typically 4 to 8 depending on its type; the rest of the block is wasted. If the variables were placed next to each other in memory, they would have spatial locality, several would share a block, and more of them would fit.

## Block alignment, blocks vs lines, line sizes, block offset and number

### Where a block may start

A cache miss brings in a whole block, not one byte. That raises a design question: at which memory addresses may a block begin?

Suppose blocks are 64 bytes and may start anywhere. Then bytes 0 to 63 form a block, so do bytes 1 to 64, bytes 2 to 65, and so on. The lecture figure shows memory with these 64-byte windows starting at arbitrary addresses, next to the cache drawn as a table whose row is chosen by some bits of the accessed address. Two problems follow.

- **Many possible locations.** Each block maps to a cache row according to its own start address. Block 0 to 63 lands in one row, block 1 to 64 in another, and so on. Address 27 belongs to all of these blocks, so it could be sitting in many rows, and a lookup has no single place to check.
- **Duplicate data.** The blocks overlap. In the figure, blocks 0 to 63 and 1 to 64 share bytes 1 to 63; byte 64 is the only byte of the second block not in the first. Reads are easy, since any copy of byte 27 will do. Writes are not: the cache must find every copy and update all of them, or later reads return stale data.

The fix is to allow only **block-aligned** blocks: for 64 bytes, bytes 0 to 63, 64 to 127, and so on. Each byte belongs to exactly one block, so some address bits identify the block, and nothing overlaps. Every reasonable cache is assumed to be aligned.

### Blocks and lines

Memory is viewed as an array of locations divided into blocks. The lecture figure draws memory in 4-byte locations (addresses 0, 4, 8, ...) grouped into 16-byte blocks (0 to 15, 16 to 31, ...), beside a cache that holds two blocks.

The cache is divided into **lines**. A line is a slot in the cache that can hold one block; the **block** is the memory content placed there. The memory block starting at address 0, for instance, can be fetched into line 0. The two words separate the container from the contents, and line size equals block size.

### Choosing a line size

**Quiz:** Which of these are *not* good line sizes for a 2 KB cache? (Select all that apply.) 1 byte; 32 bytes; 48 bytes; 64 bytes; 1 KB.

**Answer:** 1 byte, 48 bytes and 1 KB.

| Line size | Good? | Why |
|---|---|---|
| 1 byte | No | No spatial locality is exploited, and a word access spans several lines |
| 32 bytes | Yes | Power of 2, exploits spatial locality, 64 lines fit in 2 KB |
| 48 bytes | No | Reasonable magnitude, but not a power of 2 |
| 64 bytes | Yes | Same reasoning as 32 bytes; half as many lines (32), still plenty |
| 1 KB | No | Power of 2, but the cache would hold only 2 lines |

The power-of-2 rule is about arithmetic. With 32-byte blocks, the lowest 5 bits of an address give the position inside the block and the upper bits give the block number, so dividing by 32 is just dropping 5 bits. With 48-byte blocks, finding the block number needs a real division by 48 on every access.

A good block size is a power of 2, large enough to exploit spatial locality, and small relative to the cache so many lines fit.

### Block offset and block number

Take a processor that issues 32-bit addresses, bits 0 to 31, and a cache made of 16-byte lines. The address splits into two fields:

- **Block offset**: the low bits that select a byte within the block. For a block of 2^N bytes it takes N bits, so offset bits = log2(block size). Here log2(16) = 4, so bits 0 to 3 are the offset.
- **Block number**: the remaining high bits, which say which block is wanted. If the address has A bits, the block number has M = A - N bits. Here M = 32 - 4 = 28, bits 4 to 31.

| Bits 31 .. 4 | Bits 3 .. 0 |
|---|---|
| block number (28 bits) | block offset (4 bits) |

An access first uses the block number to find the block in the cache. If it is there, the offset picks the requested data within it.

Note: one source describes the second group of bits as indicating "in which particular block the data resides". That is the block number's job; the offset gives the location *within* the block.

### Worked example

**Quiz:** A cache has 32-byte blocks and the processor issues 16-bit addresses. For the address `1111 0000 1010 0101`, give the block offset and block number in binary.

**Answer:** Offset `00101`, block number `11110000101`.

1. Offset width: 32 = 2^5, so log2(32) = 5 bits.
2. Take the 5 least significant bits of `1111000010100101`: `00101`, which is byte 5 of the block. Split: `11110000101 | 00101` (block number | offset).
3. The remaining 16 - 5 = 11 bits are the block number: `11110000101`.
4. Check in decimal: the address is 0xF0A5 = 61605. Then 61605 / 32 = 1925 remainder 5, and `11110000101` = 1024 + 512 + 256 + 128 + 4 + 1 = 1925. Both fields agree.

Note: one source says the block number is the remaining "32 - 5" bits. The address is 16 bits, so it is 16 - 5 = 11 bits, which matches the 11-bit answer it gives.

## Cache tags and the valid bit

### Tags

Knowing the block offset and block number of an address (previous section) is not enough to find data in the cache. Take a cache of four lines, each holding 64 bytes of data, and assume any memory block may sit in any of the four lines. The low bits of the address say where to look inside a line once the line is known, but nothing in the address says which line, if any, holds the block. The offset alone cannot decide whether the access hits.

The fix is to store, next to each line's data, a **tag**: a record of which block currently occupies that line. In this cache the tag is simply the block number of the resident block. The lecture slide shows the four lines, each with a tag column beside its 64 bytes of data, and an incoming address split into block number and offset.

A lookup works like this:

1. Split the address into block number and block offset.
2. Compare the block number against the tag of every line.
3. If one comparison comes out true (result `1`), that line holds the block: a hit. In the lecture figure, the third line's tag matches.
4. Use the block offset to select the requested bytes inside that line.

On a miss, the block is fetched from memory, its data fills a line, and its block number is written into that line's tag so later lookups can find it.

The part of the address compared against the tags is called the **tag region**. Here it equals the block number. Direct-mapped and set-associative caches (covered in the next two sections) use some block-number bits as an index, and the tag region shrinks to the rest; a fully associative cache keeps the whole block number as the tag.

Note: one source says a match occurs "if one of the tags has value 1"; the `1` is the result of the comparison, not the tag's value. It also says the "tag-region data" is placed in the line on a miss; it is the block's data that goes in the line, and the block number that goes in the tag.

**Quiz:** Which of these are always true of a cache tag? Select all that apply. (a) It contains the entire address of the block's first byte. (b) It contains at least one bit from the block offset. (c) It contains at least one bit from the block number. (d) It contains some bits from the block offset and some from the block number.

**Answer:** Only (c). Blocks are aligned, so the offset bits of a block's first byte are always `0`; storing them in the tag would waste bits, which rules out (a). The offset only picks bytes within a line after the line is found, so it never helps identify the block, which rules out (b) and (d). The tag must carry block-number bits because that is how a line is identified. It may hold the whole block number, as in the example above, or fewer bits when the rest is implied by the line's position, but never zero of them. The answer slide marks (c) and shows the address split into block number (high bits) and block offset (low bits).

### The valid bit

The lecture figure returns to the four-line cache, where each line holds data and a tag naming its block. At power-on the cache holds nothing useful, yet its tag and data bits still hold some values. Something has to stop an address from matching a block that was never loaded.

Suppose every tag starts out as all `0`s. With 64-byte lines the offset is the low 6 bits, so address `0x0000001C` (decimal 28) has offset `011100` and block number 0, a tag region of all `0`s. The comparison matches every line's zero tag, and the cache returns garbage data that was never fetched from memory. The lecture figure shows this false match. Zero is only the convenient demonstration: any leftover tag value would match some real address in the same way.

The solution is one extra state bit per line, the **valid bit** `V`, which says whether the line's tag and data are meaningful. All `V` bits are cleared to `0` at power-on, and a line's `V` is set to `1` when it is filled from memory. The slide shows each line extended with a `V` column alongside the tag and data. The hit condition becomes:

```
Hit = (Tag == Block Number) & Valid Bit
```

With `V = 0`, a matching tag still counts as a miss, and the data is fetched from memory.

The valid bit also saves work. Clearing the `V` bits at power-on means the tags and data never need initializing, and later invalidating a single line only requires clearing its `V`, leaving its tag and data as they are.

## Cache placement types and the direct-mapped cache

### Where a block may go

Caches differ in how many lines a given memory block is allowed to occupy. The lecture's overview slide names three placement types:

| Type | Lines a block may occupy | Lines checked per lookup |
|---|---|---|
| Fully associative | any line | all of them (a 16-line cache may compare up to 16 tags) |
| Set-associative | one of N lines, 1 < N < total lines | N |
| Direct-mapped | exactly one line | 1 |

The four-line cache in the tags section, where any block may sit in any line, is fully associative. The direct-mapped cache is the opposite extreme. The set-associative cache sits between them, and both extremes are special cases of it: direct-mapped is N = 1, fully associative is N = total lines. In practice "set-associative" means a small N, typically 2, 4 or 8. Set-associative and fully associative caches get their own treatment in the next topic.

### Mapping blocks to lines

Picture memory blocks 0, 1, 2, ... next to a cache with four lines, numbered 0 to 3. In a direct-mapped cache block 0 can only live in line 0, block 1 in line 1, block 2 in line 2, block 3 in line 3 (the lecture figure shows this by giving each block the same color as its line). Block 4 wraps around to line 0, block 5 to line 1, and so on. The line is block number mod 4. Each block therefore has a single possible location, and a lookup checks only that line.

### Splitting the address

The address breaks into three fields, from least to most significant:

- **Block offset:** the low bits, selecting the byte within the block.
- **Index:** the next bits, the low bits of the block number, selecting the line. Four lines need 2 index bits.
- **Tag:** the remaining high bits of the block number.

The tag does not store the index bits. Any block found in line 2 must have index bits equal to 2, so storing them again would be redundant. The tag only has to distinguish among the blocks that share that line.

### Upsides and downsides

Looking in one place makes a direct-mapped cache:

- **Fast:** low hit time. Either the one line holds the data or it is a miss; there is no wait to read out several candidates and pick one.
- **Cheap:** one comparator and one valid-bit check.
- **Energy-efficient:** one comparison per access instead of several.

The cost is that a block has nowhere else to go. Suppose blocks A and B map to the same line and the program accesses A B A B. A is brought in, B evicts A, A evicts B, and every access misses, while the other lines sit idle. These **conflicts** raise the miss rate, which can cancel the benefit of the fast hit time.

### Quiz 1: finding conflicts

**Quiz:** A 16 KB direct-mapped cache has 256-byte blocks. Which addresses conflict with `0x12345678`? Select all that apply. Options: `0x12345677`, `0x11335577`, `0x11115678`, `0x12341666`.

**Answer:** `0x11115678` and `0x12341666`. A conflict needs the same index but a different block.

Step by step:

1. Offset bits = log2(256) = 8. These are the two lowest hex digits and can be ignored.
2. Lines = 16 KB / 256 B = 16384 / 256 = 64, so index bits = log2(64) = 6. The index is the low 6 bits of the second byte from the right.
3. `0x12345678`: that byte is `0x56` = `0101 0110`, index `010110`. Block number `0x123456`.

| Address | Byte | Low 6 bits | Block number | Conflict? |
|---|---|---|---|---|
| `0x12345677` | `0x56` = `0101 0110` | `010110` | `0x123456` | no, same block |
| `0x11335577` | `0x55` = `0101 0101` | `010101` | `0x113355` | no, different index |
| `0x11115678` | `0x56` = `0101 0110` | `010110` | `0x111156` | yes |
| `0x12341666` | `0x16` = `0001 0110` | `010110` | `0x123416` | yes |

The last row is the trap: the hex byte differs, but the top two bits of the byte belong to the tag, and the 6 index bits match.

### Quiz 2: filling the cache

**Quiz:** A direct-mapped cache has 8 lines (0 to 7) of 32 bytes each. The processor accesses `0x3F1F`, `0x3F2F`, `0x3F2E`, `0x3E1F` in that order. What does the cache hold afterward?

**Answer:** Line 0 holds the block containing `0x3E1F` (bytes `0x3E00` to `0x3E1F`). Line 1 holds the block containing `0x3F2F` and `0x3F2E` (bytes `0x3F20` to `0x3F3F`). Lines 2 to 7 are empty.

Offset = log2(32) = 5 bits, index = log2(8) = 3 bits, tag = the rest (the lecture figure marks these fields on the 8-line cache). Offset and index together are 3 + 5 = 8 bits, the lowest byte, so the tag is the upper byte.

| Access | Low byte | Index / offset | Tag | Line | Effect |
|---|---|---|---|---|---|
| `0x3F1F` | `0x1F` | `000` / `11111` | `0x3F` | 0 | miss, fill line 0 |
| `0x3F2F` | `0x2F` | `001` / `01111` | `0x3F` | 1 | miss, fill line 1 |
| `0x3F2E` | `0x2E` | `001` / `01110` | `0x3F` | 1 | hit, same block as `0x3F2F` |
| `0x3E1F` | `0x1F` | `000` / `11111` | `0x3E` | 0 | miss, tag differs, evicts the `0x3F1F` block |

Note: one source's table describes `0x3E1F` as being in the "same block as `0x3F1F`". It is the same line (index `000`) but a different block (tag `0x3E` against `0x3F`), which is exactly why it replaces it.

## Set-associative and fully associative caches, general address breakdown

### N-way set-associative caches

An N-way set-associative cache splits its lines into groups called sets. Some bits of the block's address choose the set, and the block may then occupy any of the N lines inside that set. The lecture figure shows an eight-line cache arranged as four sets of two lines each, which makes it 2-way set-associative.

"2-way" counts the lines per set, not the sets; the example has four sets.

### Offset, index and tag

The address splits into three fields, from least to most significant bits:

| Field | Size | Purpose |
|---|---|---|
| offset | log2(block size) | byte within the block |
| index | log2(number of sets) | which set to search |
| tag | the remaining high bits | which block, among those mapping to this set, is stored |

The lecture figure for the four-set, 2-way cache shows an arrow from the index bits to one set; four sets need 2 index bits. As in a direct-mapped cache, the tag omits the index bits, which the set already implies.

A direct-mapped cache of the same capacity has twice as many sets (one line each), so it uses one more index bit and one fewer tag bit than the 2-way version. In the eight-line example: 2-way has 4 sets and 2 index bits; direct-mapped has 8 sets and 3 index bits.

### Quiz: 2-way set-associative

**Quiz:** A 2-way set-associative cache has 32-byte blocks and four sets of two blocks each. The processor accesses `0xF303`, `0xF503`, `0xF563`, `0xEF63` in order, starting from an empty cache. What does the cache hold afterward?

**Answer:** Set 0 holds the blocks of `0xF303` and `0xF503`; set 3 holds the blocks of `0xF563` and `0xEF63`. Sets 1 and 2 are empty, and nothing is evicted.

Working (the lecture figure marks these fields on the cache diagram):

- Offset = log2(32) = 5 bits. Index = log2(4) = 2 bits. Offset and index together use 7 bits, so the low byte (two hex digits, 8 bits) contains both fields plus the lowest tag bit.
- Written as tag bit | index | offset:

| Address | Low byte | Bits | Set | Line |
|---|---|---|---|---|
| `0xF303` | `0x03` | `0 \| 00 \| 0 0011` | 0 | 0 |
| `0xF503` | `0x03` | `0 \| 00 \| 0 0011` | 0 | 1 |
| `0xF563` | `0x63` | `0 \| 11 \| 0 0011` | 3 | 0 |
| `0xEF63` | `0x63` | `0 \| 11 \| 0 0011` | 3 | 1 |

- `0xF303` and `0xF503` share index `00` but are different blocks (tags `0x1E6` and `0x1EA`, the address shifted right by 7). In a direct-mapped cache of the same size (eight lines, index bits 5 to 7, both 000) the second would evict the first. Here it takes the other line of set 0. The same happens in set 3 with tags `0x1EA` and `0x1DE`.

Note: one source says offset plus index is "7 = 2 + 5 bits, or equivalently the two least-significant hex digits". The 7 is correct, but two hex digits are 8 bits; its own table shows 8.

The point of the quiz is conflict reduction: several blocks with the same index can live in the cache at once, so the miss rate falls. The cost is that a lookup must compare the tags of all N lines in the set, which adds hit time, comparators and energy.

The general method: drop the low log2(block size) offset bits, use the next log2(number of sets) bits to pick the set, and compare the remaining tag bits against all N lines of that set.

### Fully associative caches

In a fully associative cache any block may go in any line. The address has an offset and a tag and no index bits, because the whole cache is one set. A lookup must compare the tag against every line. The lecture example is an eight-entry fully associative cache: its address is offset plus tag, with the offset sized by the block size (the lecture gives none; with 32-byte blocks it would be 5 bits), and all higher bits are tag.

Note: one source sizes the fully associative offset by the number of lines (3 bits for eight entries) and says the offset picks the line. That is wrong. The offset is always log2(block size) and selects a byte within the block; nothing in the address selects a line, which is why every tag is compared.

### One formula for all three

Direct-mapped and fully associative caches are the ends of the set-associative range. The lecture figure shows one processor address split into tag, index and offset, the same split for all three organizations.

| Organization | Ways (N) | Sets | Index bits |
|---|---|---|---|
| direct-mapped | 1 | number of lines | log2(lines) |
| N-way set-associative | N | lines / N | log2(lines / N) |
| fully associative | number of lines | 1 | log2(1) = 0 |

For any of them:

- offset bits = log2(block size)
- index bits = log2(number of sets)
- tag bits = address bits minus offset bits minus index bits

Find the offset first, since the index bits sit directly above it; then the index; whatever is left is the tag.

Note: one source writes the index formula with an extra closing parenthesis, "log2(# of sets))"; the intended formula is log2(number of sets).

## Cache replacement policies and implementing LRU

### When replacement happens

A miss brings a new block into the cache. If its set is full, a block already there must leave, and the replacement policy picks which. The lecture figure shows a full set with a new block arriving.

- **Random:** eject a randomly chosen block from the set.
- **First in, first out (FIFO):** eject the block that has been in the set longest. The figure draws the set as a queue: with A and B present, C ejects A, then D ejects B, then E ejects C.
- **Least recently used (LRU):** eject the block unused for the longest time; the next victim is the next-least-recently-used block, and so on.

Note: one source says the victim after the LRU block is the "next-most-recently-used"; the order runs upward from least recently used.

LRU works because it follows locality: a block used a moment ago is likely to be used again soon, one untouched for a long time is not. Ejecting the most recently used (MRU) block would be the worst choice, since it is the block most likely producing hits.

LRU performs well, but true LRU is hard to build, so designs approximate it. **Not most recently used (NMRU)** tracks only the most recently used block (or few blocks) and picks the victim at random from the others, without ordering every block.

### Implementing LRU with counters

The lecture figure shows one set of a 4-way set-associative cache. Each line holds a tag, a valid bit and an LRU counter with values 0 to N-1 (here 0 to 3). Counters start at 0, 1, 2, 3 for lines 0 to 3 and must stay distinct at all times. Counter 0 marks the LRU line, replaced on a miss.

On an access to a line whose counter is c:

1. Decrement every counter greater than c; leave smaller ones alone.
2. Set the accessed line's counter to N-1.

A miss counts as an access to the victim, which had c = 0, so every other counter drops by one.

After every access the counters must still be all different, using each value from 0 to N-1 once. If two are equal, an update was done wrong.

### Worked example: 4-way set

Each column is the state after the access in its header, written block:counter; a dash is an empty line.

| Line | start | A miss | B miss | C miss | D miss | E miss | B hit | D hit | B hit |
|---|---|---|---|---|---|---|---|---|---|
| 0 | -:0 | A:3 | A:2 | A:1 | A:0 | E:3 | E:2 | E:1 | E:1 |
| 1 | -:1 | -:0 | B:3 | B:2 | B:1 | B:0 | B:3 | B:2 | B:3 |
| 2 | -:2 | -:1 | -:0 | C:3 | C:2 | C:1 | C:0 | C:0 | C:0 |
| 3 | -:3 | -:2 | -:1 | -:0 | D:3 | D:2 | D:1 | D:3 | D:2 |

- Each fill lands in the counter-0 line and becomes 3; the rest drop. After D the counters are back to 0, 1, 2, 3. The lecture figure shows this full set, A0 B1 C2 D3, just before E arrives.
- E ejects A (counter 0).
- B hits at 0, so all others drop. A second hit on B at once changes nothing: nothing is above 3.
- D hits at 1: only E (2) and B (3) drop; C keeps 0.
- B hits at 2: only D (3) drops; E and C are unchanged.

Note: one source says every other counter is decremented on an access. On the D hit, from E2 B3 C0 D1, that would push C to -1, which a 2-bit counter cannot hold, and the counters would stop being a ranking. Only counters above c drop.

### Cost

An N-way set needs N counters of log2(N) bits. For N = 4 that is four 2-bit counters per set; for N = 32 it is 32 counters of 5 bits per set.

Energy is the other cost. An access at counter c decrements the N-1-c counters above c and raises the accessed one to N-1: N changes on a miss or a hit on the LRU line, none on a hit to the MRU line, whose counter is already N-1. Hits are the common case, so updates happen on most accesses. LRU approximations aim for fewer counter bits and fewer updates per access, especially on hits.

Note: one source says N counters change on every access; N is the worst case.

**Quiz:** One set of an 8-way set-associative cache holds A to H in lines 0 to 7 with counters A7 B3 C2 D6 E5 F1 G4 H0. The accesses are A, B, A, D, K. What does the set hold afterward?

**Answer:** A5 B4 C1 D6 E3 F0 G2, and K in line 7 at 7. With N-1 = 7:

| Line | start | A | B | A | D | K miss |
|---|---|---|---|---|---|---|
| 0 | A:7 | A:7 | A:6 | A:7 | A:6 | A:5 |
| 1 | B:3 | B:3 | B:7 | B:6 | B:5 | B:4 |
| 2 | C:2 | C:2 | C:2 | C:2 | C:2 | C:1 |
| 3 | D:6 | D:6 | D:5 | D:5 | D:7 | D:6 |
| 4 | E:5 | E:5 | E:4 | E:4 | E:4 | E:3 |
| 5 | F:1 | F:1 | F:1 | F:1 | F:1 | F:0 |
| 6 | G:4 | G:4 | G:3 | G:3 | G:3 | G:2 |
| 7 | H:0 | H:0 | H:0 | H:0 | H:0 | K:7 |

A is already at 7, so nothing changes. B (3) lifts to 7 and A, D, E, G drop. A (6) lifts to 7 and only B drops. D (5) lifts to 7 and A, B drop. K misses, ejects H (counter 0), takes 7, and every other counter drops.

## Write policies, write-back caches and the dirty bit

### The two write-policy choices

A cache's write policy answers two separate questions. The lecture's overview slide lays them out side by side:

| Question | Option A | Option B |
|---|---|---|
| On a write miss, is the block brought into the cache? | write-allocate | no-write-allocate |
| On a write hit, where does the write go? | write-through (cache and memory) | write-back (cache only, memory later) |

**Allocate policy.** A write-allocate cache brings the written block into the cache on a write miss. A no-write-allocate cache brings blocks in on read misses only; a write miss goes to memory and leaves the cache alone. Most modern caches are write-allocate, because data that was just written tends to be read soon. Allocating on the write miss turns those later reads into hits.

**Write-hit policy.** A write-through cache sends every write to main memory immediately, as well as to the cache. A write-back cache writes only to the cache and updates memory when the block is replaced. Until that write-back happens, the cache holds the only current copy, so the block cannot simply be discarded. Write-through is unpopular; write-back is the far more common choice. Writes have strong locality, so a block may be written many times while it sits in the cache; write-back turns all of those into one memory write at replacement, and memory is not swamped with write traffic.

**The pairing.** A write-back cache should also be write-allocate. Write-back saves memory traffic only for blocks that are in the cache. Without allocation, every write after a write miss would miss again and go to memory.

### Write-back caches and the dirty bit

When a write-back cache replaces a block, there are two cases:

- The block was written since it was fetched. Memory has a stale copy, so the block must be written to memory first.
- The block was only read since it was fetched. Memory already matches, so no write is needed.

A cache that cannot tell these apart has to write back every replaced block. That wastes memory writes on the large amount of read-only data. The fix is a **dirty bit**, one per block:

- 0 = clean: not written since it was brought in from memory.
- 1 = dirty: written since it was brought in, so it must be written back on replacement.

Note: one source's lead-in sentence says the dirty bit records whether the block "has been written to main memory" since being cached. That is backwards; the bit records whether the block was written in the cache, as its own 0/1 definitions say.

### Worked example: four-line direct-mapped cache

Each line holds a valid bit (V), a tag, a dirty bit (D) and data. No LRU counter is needed: in a direct-mapped cache each block has one possible line, so the victim is never a choice. All lines start with V = 0. WR X is a write to block X and RD X a read; a line entry such as "V1, A, D1" means V = 1, tag A, D = 1. A, B and C map to different lines (0, 1, 2); E maps to line 0 and F to line 1.

| Access | Result | Line changed | Memory write? |
|---|---|---|---|
| WR A | miss | line 0: V1, A, D1 (a write sets D) | no |
| RD A | hit (tag A, V1); D does not matter for a read | none | no |
| RD B | miss | line 1: V1, B, D0 | no |
| RD C | miss | line 2: V1, C, D0 | no |
| WR C | hit | line 2: D becomes 1 | no |
| RD E | miss, evicts A | line 0: V1, E, D0 | yes, A is dirty |
| RD F | miss, evicts B | line 1: V1, F, D0 | no, B is clean |

After WR C the state is A (D1), B (D0), C (D1), line 3 invalid. The final state is E (D0), F (D0), C (D1), line 3 invalid.

Note: the source says the WR A miss "results in" all valid bits being 0. The all-zero table is just the empty starting state. It also says "E maps to the same line as B" for RD F; it means F.

**Quiz:** One entry of a direct-mapped cache starts with V = 0, D = 1, tag A. Every access maps to this entry: RD A, RD B, WR B, RD C, RD D, WR D. What is the final state, how many misses occur, and how many write-backs?

**Answer:** Final state V = 1, D = 1, tag D; 4 misses; 1 write-back. Step by step:

| Access | Result | Misses so far | Write-backs so far | Entry after |
|---|---|---|---|---|
| RD A | miss (V was 0) | 1 | 0 | V1, A, D0 |
| RD B | miss, A clean | 2 | 0 | V1, B, D0 |
| WR B | hit | 2 | 0 | V1, B, D1 |
| RD C | miss, B dirty | 3 | 1 | V1, C, D0 |
| RD D | miss, C clean | 4 | 1 | V1, D, D0 |
| WR D | hit | 4 | 1 | V1, D, D1 |

The starting D = 1 is irrelevant: with V = 0 the entry holds nothing to write back.

Note: the source says the first RD A miss results "in a setting of 0 for the valid bit". The valid bit was already 0 and becomes 1 once the block is filled.

## Cache summary: worked example cache and summary quizzes

This topic puts the earlier pieces together in one realistic cache, then checks the result with two quizzes.

### The example cache

The lecture's summary figure describes this cache:

| Parameter | Value |
|---|---|
| Total size (data) | 4 KB = 2^12 bytes |
| Associativity | four-way set-associative |
| Line (block) size | 64 bytes = 2^6 bytes |
| Write policy | write-back, write-allocate |
| Address width | 64 bits |

The address splits into three fields, from least to most significant bit:

- **Offset**, bits 0 to 5. It picks a byte within the block: log2(64) = 6 bits.
- **Index**, bits 6 to 9. The cache holds 2^12 / 2^6 = 2^6 = 64 blocks. With 4 = 2^2 ways per set, that is 2^6 / 2^2 = 2^4 = 16 sets, so the index needs 4 bits.
- **Tag**, bits 10 to 63: whatever is left, 64 - 6 - 4 = 54 bits.

Note: the source says the lines of a set are "specified uniquely via 4 = 2^2 bits" forming the index. The 2^2 is the associativity, not index bits; the 16-set, 4-bit result stands.

Each line stores more than its data:

| Field | Size | Why it is there |
|---|---|---|
| Valid bit | 1 bit | marks whether the line holds real data |
| Dirty bit | 1 bit | needed because the cache is write-back |
| Tag | 54 bits | identifies which block is in the line |
| LRU counter | 2 bits | four ways need log2(4) = 2 bits to rank each line |
| Data | 64 bytes | the block itself |

The metadata is 1 + 1 + 54 + 2 = 58 bits per line on top of 64 bytes of data. A cache's quoted size counts only data, so the physical array is larger than "4 KB" suggests.

### Accessing the cache

The second figure draws each set as a row of four lines, sets 0 to 15 stacked vertically. Every access runs the same steps, with the hit and miss paths as alternatives:

1. The index bits select one set.
2. The stored tag and valid bit of all four lines in that set are read and compared with the address tag, in parallel.
3. A line hits when its valid bit is 1 AND its tag matches. The set hits if any line hits (an OR across the ways).
4. On a hit, the 64-byte block is read out and the offset selects the requested data. On a write, the offset says where to write and the dirty bit is set to 1. The hardware does not check the dirty bit first, since the write sets it to 1 either way. The LRU counters of the set are updated.
5. On a miss, the LRU counters choose the victim line. A clean victim (dirty = 0) is replaced directly; a dirty one is written to memory first. The new block is brought in, the LRU counters are updated, and the access completes as a hit would: a load returns the data, a store writes it and sets the dirty bit.

Note: the source says the tag is read "for corresponding invalid bits" and calls the hit test an "OR" comparison. It means valid bits, and the per-line test is an AND; the OR only combines the ways.

### Quizzes

**Quiz:** A cache is 256 bytes, with 32-byte lines, two-way set-associative, write-back and write-allocate. Addresses are 32 bits, numbered 0 to 31. Which bits are the tag, the index and the offset?

**Answer:** Tag bits 7 to 31, index bits 5 to 6, offset bits 0 to 4. The offset needs log2(32) = 5 bits. There are 256 / 32 = 8 lines; at two lines per set that is 8 / 2 = 4 sets, so the index needs log2(4) = 2 bits. The tag gets the remaining 32 - 5 - 2 = 25 bits.

**Quiz:** Using the same cache, initially empty (all valid bits 0), run this sequence of LW and SW instructions. How many misses occur, and how many blocks are written back to memory?

```
LW 0xBCDE0000
LW 0xCDEF0000
SW 0xBCDE0000
SW 0xCDEF0004
SW 0xBCDE0000
```

**Answer:** 2 misses and 0 write-backs. The low byte of every address is 0x00 or 0x04, so bits 5 and 6 are 0 everywhere: all five accesses map to set 0, and only its two lines matter. Call the blocks A (0xBCDE0000) and B (0xCDEF0000). In the table, V is the valid bit and D the dirty bit.

| Access | Result | Line 0 (V, D, block) | Line 1 (V, D, block) |
|---|---|---|---|
| LW 0xBCDE0000 | miss 1 | 1, 0, A | 0, -, - |
| LW 0xCDEF0000 | miss 2 | 1, 0, A | 1, 0, B |
| SW 0xBCDE0000 | hit | 1, 1, A | 1, 0, B |
| SW 0xCDEF0004 | hit (offset 4 in B) | 1, 1, A | 1, 1, B |
| SW 0xBCDE0000 | hit | 1, 1, A | 1, 1, B |

The loads fill the two empty lines as clean. The stores all hit, so nothing is filled; each writes its line and sets the dirty bit. Both lines end dirty, but nothing is evicted, so nothing is written back. That would happen only when a later miss evicts one of them.

Note: the source says the first miss sets the valid bit to 0; a fill sets it to 1, as its own table shows. It also says store hits "populate" the cache; they only write the existing line.

Note: the source's tables give the tags as 0xBCDE00 and 0xCDEF00, dropping the low 8 bits. With the tag in bits 7 to 31, the real 25-bit tags are 0xBCDE0000 >> 7 = 0x179BC00 and 0xCDEF0000 >> 7 = 0x19BDE00. The counts are unaffected.

This cache review underpins most of the course, starting with virtual memory (Lesson 13) and advanced caches (Lesson 14), and the course projects.
