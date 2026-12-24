# Lesson 15 - Memory

## How memory works: lesson questions

Memory designers face a familiar constraint: a memory can be large, fast or cheap, but not all three at once. This lesson explains why that holds, starting from the circuit that stores a single bit and working up to the chip and its connection to the processor. Along the way it shows how a memory chip fits so many bits into a small physical area.

The lesson outline (Figure 15-001) is a list of questions:

| # | Question |
|---|---|
| 1 | What are the two memory technologies, static random access memory (SRAM) and dynamic random access memory (DRAM), and how does each one store a bit? |
| 2 | Why is main memory slow? |
| 3 | Why not build main memory the way caches are built, to make it faster? |
| 4 | What happens when a cache miss forces an access to main memory? |
| 5 | How can main memory be made faster, that is, how can the latency of a cache miss be cut? |

The questions build on each other. The answer to the third depends on the first: cache-like memory (SRAM) needs more transistors per bit than DRAM, so a main memory built from it would be much more expensive for the same capacity. The fourth and fifth questions are where the detail of chip organization, the row buffer and the path to the processor matters, because those set how long a miss takes and which accesses can be made cheaper.

The later topics take these questions roughly in order: the two cell technologies first, then the internal organization of a memory chip, then reads, writes and refresh, and finally the path between the DRAM and the processor.

## SRAM and DRAM technology

Two memory technologies matter here: SRAM and DRAM. The lecture introduces them side by side (Figure 15-002), and the rest of the lesson builds on the contrast.

### What "random access" means

Both are random access memories: any location can be reached directly by its address. The alternative is sequential access, as on a tape, where reaching an address means scanning past everything before it. "Random" here means arbitrary: any address can come next without scanning past the others. It does not mean every access takes the same time; fast page mode, later in this lesson, makes some DRAM accesses much faster than others.

### How they differ

The words "static" and "dynamic" describe how each one holds its data.

| Property | SRAM | DRAM |
|---|---|---|
| Data retention while powered | Kept as long as power is supplied | Lost over time unless refreshed |
| Transistors per bit | Several | One |
| Speed | Faster | Slower |
| Cost and complexity | Higher | Lower |

Refresh, for DRAM, means periodically reading each bit out and writing it back in. Without it the stored value fades even with the power on. SRAM needs no such upkeep.

Of the two cell properties in the table, retention and transistor count, each technology gets one good and one bad. SRAM holds data without refresh but needs several transistors per bit. DRAM is the mirror image: one transistor per bit is cheap, and the need for refresh is the price.

### Neither one keeps data without power

"Static" does not mean non-volatile. Both SRAM and DRAM are volatile: cut the power and both lose their contents. The static/dynamic distinction only concerns what happens while power is on.

### The trade-off

SRAM costs more and is harder to build, but it is fast. DRAM is cheaper and simpler per bit, but slower. This is the reason caches are built from SRAM and main memory from DRAM, and part of the answer to why main memory is not simply built like a cache. The cell-level reasons for the transistor counts, the speed gap and the refresh requirement come in the next topics, which look at one SRAM bit and one DRAM bit in turn.

## One memory bit: the SRAM cell

### The wordline and bitline matrix

A memory array is a grid. Horizontal wordlines each run across many bits, vertical bitlines each run down many bits, and one bit cell sits at every crossing. Raising a wordline selects every cell on that row; each selected cell then talks to its own bitline. SRAM and DRAM both use this matrix; they differ in what sits inside the cell.

The figure for one SRAM bit shows a single cell at the crossing of a wordline and its bitlines, with the rest of the matrix implied around it.

### The access transistor

The wordline does not touch the stored value directly. It drives the gate of an access transistor, which acts as a switch between the bitline and the storage part of the cell. With the wordline high the switch is closed and the cell is connected to the bitline; with the wordline low the cell is isolated.

Two figures build this up. The first shows the wordline driving the gate of a single access transistor. The second adds the memory cell on the far side of that transistor, so the transistor sits between the cell and the bitline.

- Write: raise the wordline, then drive the bitline to the value b. The value flows through the transistor into the cell.
- Read: raise the wordline and release the bitline (stop driving it). The cell now drives the bitline, and circuitry at the end of the bitline senses the value.

Note: one source says the transistor connects "the bitline to the wordline". It connects the bitline to the memory cell; the wordline only controls the transistor's gate, as the same source says a paragraph later.

### Storage: two cross-coupled inverters

The storage element in SRAM is a pair of inverters wired in a loop: the output of each feeds the input of the other. An inverter takes two transistors to build. If the loop holds 1 at one node, the first inverter turns it into 0 and the second turns that 0 back into 1, which is where it started. The loop is stable and keeps restoring its own value, so once the access transistor turns off, the cell keeps the bit for as long as it has power. No refresh is needed.

Note: one source lists this retention behaviour under the heading "reading". It describes the loop holding a value, not a read operation; reads go through the access transistor and bitline as described above.

Writing has to beat this loop. When the bitline tries to put a new value into the cell, one of the inverters is pushing the opposite way. The inverter transistors are deliberately small and weak, while the bitline driver is strong, so the bitline overpowers the loop and forces it into the new state. The loop then holds that state.

### Two access transistors and complementary bitlines

A real SRAM cell uses two access transistors, one on each side of the inverter loop, and two bitlines per column: b and its complement, b-bar (not-b). Both access transistors share the same wordline. The figure shows the loop in the middle, an access transistor on each side, and b on one side with b-bar on the other.

- Write: drive b = 1 and b-bar = 0 (or the reverse for a 0). Both sides of the loop are pushed in agreeing directions at once, which flips it more easily than pushing from one side.
- Read: the cell places its value on b and the complement on b-bar. The reader looks at the difference between the two lines, which is both faster and more reliable than judging one line alone.

### Differential sensing

Before a read, both bitlines are precharged to roughly the midpoint between the voltage for 1 and the voltage for 0. When the wordline rises, the cell pulls one bitline up and the other down. A single-ended reader would have to wait for one line to swing past a logic threshold. A differential reader only needs to see which way the gap between b and b-bar is opening, and that direction appears early, while the swing is still small. The weak cell does not need to drive a long, heavily loaded bitline all the way to a full 0 or 1.

### Transistor count

The full cell has six transistors; the breakdown and its cost are in the cell-size section.

## One memory bit: the DRAM cell, leakage and destructive reads

### Structure

A DRAM cell sits in the same wordline and bitline matrix as an SRAM cell. The figure for this cell (Figure 15-007) shows one transistor, whose gate is driven by the wordline, connecting a capacitor to the bitline. That transistor is the only one in the cell. Where SRAM stores the bit in a loop of two cross-coupled inverters, DRAM stores it as charge on the capacitor:

- a charged capacitor holds a `1`;
- an empty capacitor holds a `0`.

### Write

Raise the wordline to turn the access transistor on, connecting the capacitor to the bitline. Then:

- to write `1`, drive the bitline high; current flows into the capacitor and charges it;
- to write `0`, hold the bitline low; the capacitor discharges into the bitline.

When the wordline drops, the transistor turns off and the capacitor is isolated. It keeps whatever charge it had at that moment, so the value stays stored after the access ends.

### Leakage and the need for refresh

The access transistor is not a perfect switch. When it is off, a small current still leaks through it, and the capacitor slowly loses its charge. A stored `1` decays until it can no longer be told apart from a `0`.

SRAM has leaky transistors too, but there it does not matter. The two inverters in the SRAM cell are powered and actively drive each other, so they keep restoring the stored value. A DRAM capacitor has nothing pushing charge back in.

DRAM therefore needs periodic refresh: each bit is read out and written back at full voltage before too much charge has leaked away. This is where the "dynamic" in the name comes from. How the chip schedules refresh is covered in the read-then-write and refresh section.

### Destructive read

Reading has a second problem that SRAM does not share. When the wordline is raised for a read, the capacitor is connected to the bitline and its charge flows out onto the bitline. The bitline sees a small voltage change and the value can be sensed, but the capacitor is now largely drained. The read has destroyed the stored value.

This is a destructive read. Every read must be followed by writing the value back into the cell, or the bit is lost. The read-then-write and refresh section shows how the sense amplifiers do this for a whole row, which turns every DRAM read into a read-then-write.

### SRAM and DRAM cells compared

| Property | SRAM cell | DRAM cell |
|---|---|---|
| Storage element | two cross-coupled inverters | one capacitor |
| Transistors | six | one |
| Effect of transistor leakage | value kept; inverters restore it | charge drains; needs refresh |
| Effect of a read | value unchanged | value drained; must be written back |

The DRAM cell pays for its simplicity twice: it forgets on its own over time, and it forgets when you look at it. The cell-size consequences of the one-transistor design, and the trench cell, are in the next section.

## Cell size, the trench cell and the trench-cell quiz

### Counting transistors: 6T versus 1T

An SRAM bit is called a 6T cell, meaning six transistors:

| Part of the SRAM cell | Transistors |
|---|---|
| Access transistors, one per bitline (b and b-bar) | 2 |
| Cross-coupled inverters, 2 inverters x 2 transistors each | 4 |
| Total | 6 |

A DRAM bit is a 1T cell: one access transistor that connects a capacitor to the bitline.

The area of an SRAM cell is therefore roughly the area of six transistors. A first guess for the DRAM cell is the area of one transistor plus the area of a capacitor. That guess hides a tension. A capacitor that holds more charge keeps its value longer before leakage makes it unreadable, so a designer wants the capacitor as large as possible, and a large capacitor eats the area the 1T design was supposed to save.

### Why capacitor size costs area

A capacitor can be pictured as two metal plates placed close together with nothing conducting between them. Capacitance, the ability to hold charge, is proportional to the area over which the plates overlap, for a fixed gap between them:

```
C ∝ A_overlap
```

On a flat chip, doubling the plate overlap doubles the footprint the capacitor occupies. A planar DRAM cell with a generous capacitor would lose much of its size advantage over SRAM.

### The trench cell

DRAM avoids this with the trench cell. Instead of spreading the capacitor out across the surface, the manufacturer etches a deep trench into the silicon substrate and forms the capacitor inside it, underneath the access transistor. Transistor and capacitor become one structure. The plates get a large overlap area because the trench is deep, while the footprint on the chip surface stays about the size of one transistor.

Note: one source says the trench cell buries "one end of the transistor" in the substrate to isolate the transistor. That misses the point: the part formed in the trench is the capacitor, and the reason is to give it a large plate area in a small footprint, not isolation. The other source states this correctly.

### The second reason DRAM is denser: one bitline

SRAM reads and writes through a complementary pair of bitlines, b and b-bar. A DRAM cell connects to a single bitline. Fewer bitlines mean less wiring per cell, so even apart from the transistor count, a DRAM cell takes less room. Put together, one transistor, a capacitor hidden underneath it, and half the bitlines make DRAM much denser and much cheaper per bit than SRAM.

### Quiz

**Quiz:** Why does DRAM use a trench cell instead of a normal transistor next to a normal capacitor?
- (a) The trench cell is easier to make.
- (b) The trench cell is more reliable.
- (c) The trench cell lets DRAM chips be made more cheaply.

**Answer:** (c). Option (a) is wrong: etching a trench and building the capacitor inside the substrate is a harder manufacturing step than placing a flat transistor and capacitor side by side. Option (b) is also marked wrong; the lecture gives no separate reason, and the point of the trench cell is area, not reliability. The answer looks paradoxical, since a harder process should cost more. The resolution is that chip cost grows quickly with die area, as covered in Lesson 1. The trench cell takes far less area per bit, and across billions of cells that saving outweighs the extra process complexity.

## Memory chip organization: decoders, sense amplifiers, row buffer

The earlier topics built a single bit. A memory chip arranges many of those cells in a grid and adds four pieces of circuitry around the grid to pick out one bit: a row decoder, sense amplifiers, a row buffer and a column decoder.

### The chip diagram

The overview figure of a DRAM chip has these parts, in the order a read passes through them:

| Part | Input | Output |
|---|---|---|
| Row decoder | row address (some of the address bits) | exactly one active wordline |
| Cell array | the active wordline | small voltages on every bitline |
| Sense amplifiers | small bitline voltages | full 0 and 1 levels |
| Row buffer | full-level bits for the whole row | the latched row |
| Column decoder | column address (the rest of the address bits) and the row buffer | one bit |

The cell array is the wordline and bitline matrix from the SRAM cell section.

### Row decoder and wordlines

The chip has many wordlines, and only one may be active at a time. The row decoder takes the row-address bits and turns on the single wordline they name. It is a decoder in the strict sense: a number goes in and one selected output line comes out.

Activating a wordline connects every cell in that row to its own bitline. The wordline is the switch between a cell and its bitline.

The example figure is a 4x4 array holding 16 bits. Each bitline has four cells on it, one per row, and each wordline has four cells on it, one per column. Selecting one wordline puts four bits, one per bitline, onto the bitlines at the same time.

### Sense amplifiers

Bitlines are long, and the cells driving them are weak:

- An SRAM cell pulls the bitline slowly toward 0 or 1. Waiting for it to swing the whole line takes too long.
- A DRAM cell dumps a small capacitor onto the long bitline. The voltage moves, but only slightly, far short of a full 0 or 1.

The bitlines connect to sense amplifiers, which detect these small changes and amplify them to full logic levels. Each bitline gets powerful circuitry, so the sense amplifier block is larger than a whole row of cells. There is one sense amplifier at the end of each bitline, shared by every cell on that bitline, not one per cell, so the area is paid once per bitline.

### Row buffer and column decoder

The row buffer latches the corrected bits for the entire selected row. In the 4x4 example it holds 4 bits.

The column decoder takes the column address, which is a different part of the address than the row address, and selects one bit from the row buffer as the output.

### More than one bit per address

The arrangement above returns one bit per row and column address. To return more, replicate the whole array. Two arrays given the same row and column address return 2 bits, eight arrays return 8 bits, and so on.

What happens to the cells after a DRAM read drains them, and how the row gets restored, is covered in the next topic.

## DRAM read-then-write and refresh

### Reading a row

Take the small array from the chip-organization topic and assume it is DRAM. The selected row holds the bits `1 0 1 1`. When its wordline is activated, each cell drains its capacitor onto its bitline. The sense amplifiers turn those small voltage changes into full `0` and `1` levels, and the row buffer latches all four bits. The column address then picks one of them, here the `0`, as the output.

The cells are now empty, the destructive read from the DRAM cell section, so the row has to be put back.

### Read-then-write

After sensing, the sense amplifiers reverse direction. They drive each bitline to the value it just determined, which recharges every cell in the row. Every DRAM read is therefore a read followed by a write of the whole row.

The lesson's figure shows this as two phases on the same row:

| Phase | Bitlines carry | Cells after the phase |
|---|---|---|
| Sense | weak charge from the cells toward the sense amplifiers | drained, values lost |
| Restore | full levels from the sense amplifiers back to the cells | `1 0 1 1` again, fully charged |

This is one reason DRAM is slower than SRAM: a read must also wait for the restore. The other reason is that a DRAM cell pulls its bitline more weakly than an SRAM cell does, so the sense amplifiers need longer to decide each bit.

### Refresh

The restore step has a useful side effect. A cell whose charge has leaked to about 90% of full is written back at 100%, which buys it another stretch of leakage before the value becomes ambiguous. Reading a row refreshes it.

Let T be the time a cell can go without being rewritten before its value can no longer be recovered. Every row must be read and rewritten within T. The processor's own accesses cannot be relied on for this. The rows the processor uses most are the ones most likely to have their data in cache, so those accesses hit in cache and never reach the DRAM row at all. A row can be popular and still go unrefreshed.

The chip therefore refreshes itself. A refresh row counter starts at row 0 and steps through the rows in turn, read-then-writing one row each time. With refresh period T and N rows, the chip must refresh at least one row every T/N seconds on average, a rate of N/T row refreshes per second.

Note: one source calls T/N a "frequency". T/N is the interval between row refreshes, measured in seconds; the frequency is its reciprocal, N/T.

### Cost of refresh

Modern DRAM has many rows and a refresh period well under one second, so the chip performs many row refreshes every second. A refresh uses the row decoder, the sense amplifiers and the row buffer, the same parts a read needs, so no data read can proceed while it runs. Refresh is a steady deduction from the bandwidth available to the processor; the refresh quiz in the next topic puts a number on it.

## Memory refresh quiz

This quiz puts a number on the cost of refresh from the previous topic: every row refresh occupies the array for as long as a read, so refresh time comes straight out of the time left for data reads.

### Setup

The quiz figure shows a DRAM array and the steps of one read. In table form:

| Parameter | Value |
|---|---|
| Rows | 4096 |
| Columns | 2048 |
| Refresh period (each row) | 500 μs |
| Select a row | 4 ns |
| Sense amplifiers read the row | 10 ns |
| Place data in the row buffer | 2 ns |
| Column decoder | 4 ns |
| Sense amplifiers write the row back | 11 ns, overlapping the 2 ns and 4 ns steps |

**Quiz:** How many data (non-refresh) reads per second can this array support?

**Answer:** 31,808,000 reads/s. The working follows.

### Step 1: time for one read

Row select and sensing happen in sequence: 4 + 10 = 14 ns. After sensing, two things run in parallel. One path latches the row buffer and decodes the column, 2 + 4 = 6 ns. The other path writes the row back, 11 ns. The longer path sets the time, so the read takes

```
4 + 10 + max(2 + 4, 11) = 4 + 10 + 11 = 25 ns
```

Note: the source's note says the 11 ns write-back overlaps "column decoder operation and write back", which names the write-back twice. Its own explanation shows the intended overlap is with the 2 ns row-buffer step and the 4 ns column-decode step.

### Step 2: ceiling with no refresh

If the array did nothing but reads:

```
1 read / 25 ns = 1 / (25 x 10^-9 s) = 4 x 10^7 reads/s = 40,000,000 reads/s
```

Note: the source writes this ceiling as 4 x 10^10 reads/s. That is off by a factor of 1000; 10^9 ns per second divided by 25 ns is 4 x 10^7. The source's final subtraction uses the correct 40,000,000.

### Step 3: refresh load

Each row must be refreshed once per 500 μs:

```
1 / 500 μs = (10^6 μs/s) / (500 μs) = 2000 refreshes per second, per row
```

There are 4096 rows, and each row needs its own refresh:

```
2000 x 4096 = 8,192,000 = 8.192 x 10^6 row refreshes/s
```

Note: the source writes this product as 8.192 x 10^9. The correct value is 8.192 x 10^6, which is the 8,192,000 the source then subtracts.

A refresh is a read-then-write of one whole row, so it costs the same 25 ns as a read, and it cannot run while a read is in progress. The 2048 columns do not enter the calculation: refresh works one full row at a time, however wide the row is.

### Step 4: what is left for data

Each refresh takes one 25 ns slot that a read could have used:

```
40,000,000 slots/s - 8,192,000 refreshes/s = 31,808,000 data reads/s
```

The same result in time units: refresh uses 8,192,000 x 25 ns = 0.2048 s of every second. The remaining 0.7952 s holds 0.7952 / 25 ns = 31,808,000 reads.

Refresh takes about 20% of the array's time here. That is the steady deduction from the previous section in concrete form, and with a 500 μs period it is not a rounding error.

## DRAM write

### Why a single cell cannot be written directly

In DRAM, the row address does not pick a cell. It picks a whole row: the row decoder raises one wordline, and every cell on that wordline connects to its bitline at once. The column decoder can be given the new bit (say a `1`) and the column address of the target cell, but driving that value toward the array would disturb the entire row, since all of its cells are connected to the bitlines at that moment. The chip has no way to drive one cell's bitline value without the rest of the row being affected.

### The write sequence

The chip works around this by going through the row buffer, the latch that holds one full row after sensing. Writing a `1` into one cell of a row takes four steps:

1. Row select: the row address goes to the row decoder, which activates the row's wordline.
2. Read: the cells drain onto the bitlines, the sense amplifiers turn the small voltage changes into full `0`/`1` levels, and the row buffer latches every bit of the row.
3. Update: the column decoder uses the column address to steer the new value into the matching position of the row buffer. Only that one bit changes; the rest of the buffer still holds the old row.
4. Write back: the sense amplifiers drive the whole row buffer back onto the bitlines, recharging every cell in the row, including the one that now holds the `1`.

The lecture's figure sequence walks through these four stages. As a table:

| Stage | Row in the array | Row buffer |
|---|---|---|
| 1. Row select | old values, wordline on | not yet loaded |
| 2. Read | drained (destroyed) | old values |
| 3. Update | drained | old values with one bit changed |
| 4. Write back | new row restored | new row |

### A write is a read-then-write

Step 4 is not an extra cost peculiar to writes. Step 2 is a normal DRAM read. Because the read is destructive, after step 2 the row in the array no longer holds valid data. The row has to be written back regardless. A write only differs from a read in that one bit of the row buffer is changed before the write-back. Like a read, then, every DRAM write is a read-then-write of a full row, and like a read it refreshes all the cells in that row as a side effect.

This is also why the row buffer matters beyond writes: since a full row sits in it after step 2, further reads or writes to the same row can be served from the buffer before writing back, which is the idea behind fast page mode in the next topic.

## Fast page mode

### Why ordinary accesses are slow

Every access to DRAM, as described so far, walks the full row path: the row decoder selects a wordline, the cells in that row dump their charge onto the long bitlines, the sense amplifiers resolve the small voltage changes into full 0s and 1s, and the row buffer latches the result. Only then does the column decoder pick out the requested bit. Most of that time is spent on the row, not on the bit the processor wanted.

Not every access has to pay this. Fast page mode is a technique that makes some DRAM accesses much faster than others.

### The idea

Once the row buffer holds a row, it can keep holding it. A later access to a different bit in the same row does not need to repeat the row decode, bitline transfer and sensing. The controller changes only the column address, and the column decoder reads (or writes) the new bit straight from the row buffer.

The figure for this part shows the DRAM array with the row buffer holding an open page.

A "page" here is the set of bits read out by selecting one row, that is, one bit per bitline. A real DRAM row is thousands of bits long. The term has nothing to do with virtual-memory pages from Lesson 13; it just means "a row's worth of many bits." The name "fast page mode" was chosen over "fast row mode" because DRAM rows are conventionally called pages.

### The sequence

1. Open the page:
   1. Supply the row address.
   2. Select the row (activate its wordline).
   3. Sense-amplify the bitlines to recover the cell values.
   4. Latch the values into the row buffer.
2. Do any number of reads and writes on the page, each by supplying a column address and working in the row buffer.
3. Close the page: the sense amplifiers write the row buffer contents back into the row, which frees the array for an access to a different row.

Step 3 is not optional. The earlier topics wrote the row back right after sensing. Fast page mode delays that write-back: while the page is open, the row buffer holds the only valid copy of the row, including any writes made in step 2. The close writes it back, and it must happen before another row can use the array.

### What it buys

A single isolated access pays all three steps, which is exactly the slow read-then-write described in the earlier topics. The gain comes from repeating step 2: each extra access to the open row costs only a column decode, while the open and close costs are paid once and spread over all of them. The practical rule is to open a page, do as many accesses to it as possible, and only then close it. The next section, the DRAM access scheduling quiz, works through how much reordering accesses to exploit this saves.

## DRAM access scheduling quiz

This quiz asks how much time the order of pending cache misses costs a DRAM, and how much a smarter order saves.

### Setup

The memory is built from 32 arrays (chips), each holding one bit per word. Each array stores 16M bits, laid out as 2^12 rows of 2^12 bits each. The physical address is 24 bits wide, split evenly: the upper 12 bits select the row and the lower 12 bits select the column.

The setup figure shows this split: a 24-bit address divided into a 12-bit row field and a 12-bit column field, applied to 32 one-bit arrays.

When the processor reads a 32-bit word, every chip receives the same 24-bit address and returns one bit of the result. One chip might hold bit 7 of all 16M words, another bit 8, and so on. Because every array sees the identical sequence of row and column addresses, the timing analysis only has to be done once; it applies to the whole memory.

Pending misses, written as row and column in hexadecimal:

| # | row | column |
|---|---|---|
| 1 | F00 | F00 |
| 2 | E00 | F00 |
| 3 | F00 | E04 |
| 4 | E04 | F00 |
| 5 | E00 | E00 |
| 6 | F00 | 123 |
| 7 | 123 | F00 |

Operation times:

| operation | time |
|---|---|
| page (row) open | 10 ns |
| read from row buffer | 2 ns |
| page close | 5 ns |

**Quiz:** How long does it take to serve these seven accesses (a) in the given order, and (b) in the best possible order?

**Answer:** (a) 119 ns; (b) 74 ns. The derivation follows.

### In the given order

The row sequence is F00, E00, F00, E04, E00, F00, 123. No two consecutive accesses share a row, so every access pays for a fresh page open and a page close:

- one access = open + read + close = 10 + 2 + 5 = 17 ns
- seven accesses = 7 x 17 = 119 ns

The timeline figure for this case is seven identical blocks stacked end to end, each an open, one read and a close.

The waste is that row F00 is opened three times and row E00 twice, each time closed again before its next use.

### Reordered by row

Group the misses by row, so each row is opened once, read as many times as needed from the row buffer, then closed. This is fast page mode doing what it was built for.

Count accesses per row:

| row | accesses | columns |
|---|---|---|
| F00 | 3 | F00, E04, 123 |
| E00 | 2 | F00, E00 |
| E04 | 1 | F00 |
| 123 | 1 | F00 |

Time per group:

- row F00: 10 + 3 x 2 + 5 = 10 + 6 + 5 = 21 ns
- row E00: 10 + 2 x 2 + 5 = 10 + 4 + 5 = 19 ns
- row E04: 10 + 2 + 5 = 17 ns
- row 123: 10 + 2 + 5 = 17 ns

Total: 21 + 19 + 17 + 17 = 74 ns.

The reordered timeline appears as three figures: the F00 group (one open, three reads, one close), the E00 group (one open, two reads, one close), and the two single accesses to rows E04 and 123 at 17 ns each.

The order of the groups does not matter; any order that keeps same-row accesses together gives 74 ns. The saving is 119 - 74 = 45 ns, which is exactly the three page open/close pairs avoided (3 x 15 ns): two for the extra F00 opens and one for the extra E00 open.

### Takeaway

Misses that reach memory do not have to be served in arrival order. The memory side should reorder pending misses so that accesses to the same page are served together, turning repeat page opens into cheap row-buffer hits. In this example that cuts total time by more than a third.

## Connecting DRAM to the processor, and lesson outro

The earlier topics treat a DRAM chip in isolation. A real request has to travel some distance before it reaches one, and the trip costs time.

### The path of a memory request

The processor and its level 1, level 2 and level 3 caches (L1, L2, L3) sit on one chip. A request that misses in L1 goes to L2, then to L3. Each level forwards its misses and its write-backs (dirty blocks being evicted) to the next level down.

When L3, the last-level cache, misses or writes back, the request has to leave the chip. It goes out through the processor's pins onto the front-side bus (FSB).

- **Front-side bus (FSB):** the external connection from the processor's pins that carries last-level cache misses and write-backs off chip.
- **Memory controller:** a separate chip on the other end of the FSB. It translates generic processor requests into DRAM-specific operations such as sending a row address and a column address. This keeps the processor itself independent of the memory type, so one processor design works with many kinds of DRAM.
- **Memory channels:** the links from the memory controller to the DRAM modules. Several channels hang off one controller, and the controller routes each request to one of them. The channels carry the actual DRAM operations: open a row, send or receive data, close the row, open another row.

The lecture figure is a block diagram of this layout. Its stages, in order from the processor outward:

| Stage | Location |
|---|---|
| Processor core, L1, L2, L3 | processor chip |
| Front-side bus | off chip, from the processor pins |
| Memory controller | separate chip |
| Memory channels | from the controller to the modules |
| DRAM modules | at the end of the memory channels, off the processor chip |

A red box in the same figure marks the memory controller moved onto the processor chip, which is the integrated design described below.

### What the latency includes

The memory latency L3 sees is the sum of every step on the round trip: sending the request over the FSB; the controller working out what to do; sending the page open to the right DRAM module, then the read and the column address; and moving the data back over the memory channel. An L3 miss asks for a whole cache line, so the data transfer itself takes a while. The controller then reads the data at the channel's bus frequency and sends it to the processor over the FSB at a different data rate, and the processor chip puts the line together and fills L3. The DRAM access itself is only part of this; the rest is a significant share of the total.

### Integrating the memory controller

More recent processors put the memory controller on the processor chip. The FSB disappears, replaced by on-chip wiring, and requests go straight from the integrated controller through the memory channels to the DRAM modules. The whole chip is about 2 cm by 2 cm, and on-chip wiring is plentiful, so the link between the cores and the controller is short and has high bandwidth. Because the processor now speaks to DRAM directly, the controller can also be made smart, for example by reordering requests as in the access scheduling quiz.

The saving is a latency reduction of roughly 10 to 30% in practice.

The cost is coupling. With the controller on the processor, the processor is tied to whatever DRAM module type that controller speaks. A new memory type would mean redesigning the processor chip. This pushed the industry to standardize the protocols between DRAM and the processor, so a processor with an integrated controller can work with many modules without a full chip redesign. For example, moving from 2 gigabyte to 4 gigabyte modules should not require redesigning the processor. Flexibility was traded for access time, and the trade has generally been considered worth it.

Note: one source says integration ends up "reducing the bandwidth". Removing the FSB cuts latency (and if anything raises bandwidth); the other source and the 10 to 30% figure both describe a latency saving, so "bandwidth" there is a slip.

Note: one source writes the chip size as "2 x 2 cm^2", which mixes units. The chip is 2 cm x 2 cm, an area of 4 cm^2.

### Lesson outro

This lesson covered how DRAM and SRAM store bits, how a DRAM chip is organized and accessed, and when each technology is the right choice: SRAM for small, fast structures such as caches, DRAM for large main memory. The next lesson covers disks, which are cheaper per bit than DRAM and much slower.

Note: one source expands SRAM as "static dynamic random access memory". It is static random access memory.
