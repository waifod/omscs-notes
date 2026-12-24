# Lesson 13 - Virtual Memory

## Why virtual memory

Virtual memory reconciles two views of memory: the one the programmer writes code against and the one the hardware actually has. Architectures support it because it makes modern operating systems considerably more efficient.

### Two views of the same memory

The lesson's opening figure puts the two views side by side.

| View | What memory looks like | Example in the figure |
|---|---|---|
| Hardware | A few memory modules with a finite total size, addressed by the real processor | Two 2 gigabyte (GB) modules, 4 GB total, addresses 0 GB to 4 GB |
| Programmer | One large array starting at address 0 | Addresses 0 to 2^64 - 1 (2^64 bytes) on a 64-bit machine |

The programmer's array is far larger than anything installed: 2^64 bytes is much more than 4 GB. Within it, the program organizes memory into regions:

- **system**: reserved for the system.
- **code**: the program's instructions.
- **data**: static data.
- **heap**: data allocated at run time, for example with `malloc()`. It grows toward larger addresses.
- **stack**: placed at large addresses and grows toward smaller addresses, so heap and stack grow toward each other.

The programmer does not track how much room is left between heap and stack. They call `malloc()` and push onto the stack as needed and expect it to work. In a 64-bit address space, actually running out of addresses is unlikely. The problem is elsewhere: physical memory is much smaller than the address space the program believes it has. For a small program the mismatch runs the other way, and physical memory can be far larger than what the program needs.

### Many programs at once

A machine runs many programs simultaneously: a file browser, a media player, a word processor. Each one sees its own address space from 0 to 2^64 - 1. Programs should not have to run in any particular order, and each program's view should be isolated from the others. That creates a conflict: every program assumes it owns the whole address space. All of them place their code region at the same addresses, yet each needs different instructions there.

Virtual memory is the mechanism that lets each program keep its private, oversized view while the hardware supplies a smaller, shared physical memory. The next sections explain how.

**Quiz:** A computer runs 16 applications. Each generates 32-bit addresses, so each has a 2^32 = 4 GB address space. Which physical memory configurations could this system have? (Select all that apply.)
(a) Two 2 GB modules
(b) Four 4 GB modules
(c) Eight 8 GB modules
(d) One 16 GB module

**Answer:** All four. With virtual memory, the size of the address space an application sees is decoupled from the amount of physical memory installed. The 16 applications together could address 16 x 4 GB = 64 GB, but nothing requires that much to be present: 4 GB (a), 16 GB (b and d) and 64 GB (c) all work.

## Physical memory, virtual memory, and sharing

The processor and the program see two different memories. Virtual memory exists to make both views true at once.

### The processor's view: physical memory

**Physical memory** is the address space of the memory modules actually installed in the machine. This is what the processor sees and what its load and store operations ultimately reach.

Compared with what programs can address, the installed amount is:

- Sometimes less than 4 GB in total.
- Almost never a full 4 GB per process, because a modern operating system (OS) runs tens to hundreds of processes at once.
- In practice never 16 exabytes (EB, binary units), which is 2^64 bytes, per process. Building that much memory for even one process is not realistic.

The conclusion: physical memory is usually smaller than what the running programs could address. If every program used everything it can address, the total would far exceed the installed memory.

Physical addresses have a **one-to-one mapping** to the bytes or words of physical memory. The mapping holds in both directions:

- a given physical address always reaches the same location, and
- a given location always has the same physical address.

### The program's view: virtual memory

**Virtual memory** is the large address space a program sees, for example 2^64 bytes on a 64-bit machine. The program "virtually" has all of it, but only a small fraction exists as physical memory at any moment.

Figure 13-005 shows two programs side by side, each with its own address space:

| | Program 1 (larger) | Program 2 (smaller) |
|---|---|---|
| Address space | 0 to 2^64 | 0 to 2^64, its own |
| Used regions | a few contiguous regions at low and high addresses | the same pattern, with a larger share in the heap |
| Middle gap | large, unused, between heap and stack | large, unused |
| Program's belief | it can always use more | it can always use more |

The opposing green arrows in the figure mark the unused gap between heap and stack described in the first section. Most of the space is never touched.

### One virtual address, two programs

Each program has its own address space, so the same virtual address in two programs is two separate questions. In Figure 13-006 the address in question is marked in purple. Figures 13-006 to 13-008 walk through the three possible outcomes:

| Figure | Program 1 address | Program 2 address | Physical location |
|---|---|---|---|
| 13-006 | A | A | different locations; the programs are independent |
| 13-007 | A | A | the same location; the programs share data |
| 13-008 | A | B (different) | the same location; the programs share data |

The first case is the ordinary one: two unrelated programs both use address A, and each must get its own data. The second is sharing at matching addresses. The third shows that sharing does not require matching virtual addresses. Program 2 can place the shared data anywhere in its own space and still reach the same physical bytes.

This is where the processor's view and the program's view diverge. Physical addresses are one-to-one with locations, but virtual addresses are not: one virtual address can lead to different locations depending on the program, and different virtual addresses can lead to one location. Something has to sit between them and decide, per program, where each virtual address goes. The page and page-table machinery in the next section does that job.

## Pages, frames, and page tables

When a program issues a load or store, the address it uses is a virtual address. The processor has to turn it into a physical address before it can touch memory. The obvious general scheme, letting any byte of virtual memory map to any byte of physical memory, would need one mapping per byte. Each entry would need a full physical address, several bytes, for every byte of virtual memory, so the table would be several times larger than the memory it maps.

### Pages and frames

The fix is to map in fixed-size chunks. Virtual memory is cut into equal, aligned pieces called **pages**. A typical page size is 4 kilobytes (KB), so Page 0 covers virtual addresses 0 KB to 4 KB, Page 1 covers 4 KB to 8 KB, and so on. Physical memory is cut into slots of the same size called **frames**, and each frame can hold one page. The mapping is then decided per page rather than per byte. The figure for this shows virtual memory as a column of numbered 4 KB pages.

This mirrors the cache organization from Lesson 12. Physical memory acts as a cache for virtual memory: frames play the role of cache lines, and pages play the role of memory blocks. The difference is that in a cache, the blocks being cached all exist in main memory. Virtual memory is only perceived to exist; most of it is never backed by anything until it is used.

### The OS decides the mapping

The OS chooses which page goes into which frame. Two processes normally have their pages placed in different frames. When they need to share memory, the OS maps a page from each process to the same frame.

The figure for this shows two processes side by side, each with numbered pages, and a column of physical frames between them:

| Process | Page | Frame |
|---|---|---|
| Process 1 | Page 1 | Frame 2 |
| Process 2 | Page 1 | Frame 2 |
| Process 1 | other pages | separate frames |
| Process 2 | other pages | separate frames |

Because both Page 1 entries point to Frame 2, reads and writes by either process to that page land on the same physical bytes. The pages need not have the same number in the two processes; sharing only requires that both map to one frame.

The record of these choices is the **page table**. It lists, for every page of a process, the frame that holds it. Each process has its own page table, which is how two processes can use the same virtual address and still reach different physical locations. A second figure shows the OS deciding the mapping between the processes and physical memory, with one page table per process.

### Page size quiz

**Quiz:** A system has 2 GB of physical memory, a 4 GB virtual address space per process, and 4 KB pages. (a) How many page frames does the system have? (b) How many entries does each page table have?

**Answer:** (a) 2^19 frames. Frames come from physical memory divided by page size:

```
2 GB / 4 KB = (2 x 2^30) / (4 x 2^10)
            = 2^31 / 2^12
            = 2^19 frames
```

(b) 2^20 entries. A page table has one entry per virtual page, so it comes from virtual memory divided by page size:

```
4 GB / 4 KB = (4 x 2^30) / (4 x 2^10)
            = 2^32 / 2^12
            = 2^20 entries   (about one million, "1 M entries")
```

The page table size depends on virtual memory, not physical memory. Physical memory only sets how many distinct frame numbers an entry might hold.

Every process needs its own table of this size; the section "Size of a flat page table" below works out what that costs.

Note: one source gives the table as about 1 megabyte (MB), which would mean 1-byte entries. An entry must hold a frame number (19 bits here) plus status bits, so it needs more than one byte and 1 MB is too small. The quiz gives no entry size; with the usual 4-byte entries the table is 4 MB. The same source also labels the divisor in part (b) "4 KB per entry"; it is 4 KB per page.

## Where the missing memory goes

Each process believes it has a huge virtual address space, and several processes run at once. Physical memory is much smaller than the sum of what they think they have. The pages that do not fit have to live somewhere.

### A small example

The lecture figure uses two applications with four pages each, and a physical memory of four frames. Both applications use all four of their pages, so there are eight pages in use and only four frames to put them in.

| | Pages in use | Frames available |
|---|---|---|
| Application 1 | 4 | |
| Application 2 | 4 | |
| Physical memory | | 4 |
| Total | 8 | 4 |

As the OS maps pages to frames, the frames fill up after four pages. The other four pages have no frame. Since virtual memory almost always exceeds physical memory, this is the normal case, not an edge case.

### The disk holds the rest

The pages that do not fit in physical memory are kept on the hard disk. At any moment, part of what a program regards as its memory is in physical memory and part is on disk.

The OS chooses which pages go to disk. It pages out the ones that have not been accessed recently, so the heavily used pages stay resident in physical memory. When a program later asks for a page that is on disk, the OS brings it back. This is the same idea as a cache: physical memory holds the recently used pages, and the disk plays the role of the larger, slower level behind it.

### The processor cannot use disk pages directly

Loads and stores reach only physical memory. The processor has no way to read or write a page while it sits on disk. A page on disk must first be copied into a frame in physical memory, and only then can the access proceed. This lesson does not cover how that copy is triggered.

Note: one source says the disk-resident part of a program's memory is on the hard disk "rather than in virtual memory". It should say "rather than in physical memory"; those pages are still part of the program's virtual memory, they just have no frame.

## Virtual-to-physical translation

Programs generate virtual addresses (VAs), but memory is accessed with physical addresses (PAs). Every load and store therefore needs a translation from one to the other. The processor does it by splitting the VA into two fields.

### Splitting the virtual address

A VA has two fields:

- **Page offset**: the low bits, giving the location inside the page.
- **Virtual page number (VPN)**: the remaining high bits, naming which page of the process is meant. It is used as the index into the page table.

If the page size is 2^N bytes, the offset is the low N bits:

```
offset bits = log2(page size)
4 KB = 4 x 2^10 = 2^12  ->  12 offset bits
```

The lecture figure shows a load producing a VA, with the VA drawn as a VPN field on the left and an offset field on the right.

### The translation steps

1. Take the low N bits as the offset.
2. Use the VPN to index the process's page table.
3. The page table entry gives a physical frame number.
4. Concatenate the frame number with the unchanged offset. The result is the PA, which is sent to memory.

The offset is copied straight from the VA into the PA. Only the VPN is translated, into the frame number.

### Worked example: 0xFC51908B

32-bit VAs, 4 KB pages, so 12 offset bits and 20 VPN bits.

| step | value |
|---|---|
| VA | 0xFC51908B |
| offset = low 12 bits (last 3 hex digits) | 0x08B |
| VPN = upper 20 bits | 0xFC519 (the source writes 0x0FC519, same value) |
| page table lookup of VPN 0xFC519 | frame number 0x00152 |
| PA = frame number followed by offset | 0x00152 then 0x08B = 0x0015208B |

The lecture figures show these three stages in turn: the split of 0xFC51908B into VPN and offset, the VPN indexing the page table to reach frame 00152, and frame 00152 joined with offset 0x08B to form 0x0015208B, which then accesses physical memory.

### Quiz: four-entry page table

The quiz slide shows a four-entry page table and two VAs to translate. A process has this page table. The machine has a 16-bit virtual address space and a 20-bit physical address space.

| VPN (binary) | entry (frame number) |
|---|---|
| 00 | 0x1F |
| 01 | 0x3F |
| 10 | 0x23 |
| 11 | 0x17 |

**Quiz:** What PAs do the VAs 0xF0F0 and 0x001F translate to?

**Answer:** 0x5F0F0 and 0x7C01F. Four entries need a 2-bit VPN, so the top 2 bits of each 16-bit VA are the VPN and the low 14 bits are the offset. The frame number takes the remaining 20 - 14 = 6 bits of the PA.

For 0xF0F0:

```
VA      = 1111 0000 1111 0000
VPN     = 11                    -> entry 0x17 = 0001 0111
offset  =   11 0000 1111 0000   (0x30F0)
PA      = 0x17 x 2^14 + 0x30F0
        = 0x5C000 + 0x30F0
        = 0x5F0F0
bits    = 01 0111 | 11 0000 1111 0000 = 0101 1111 0000 1111 0000
```

For 0x001F:

```
VA      = 0000 0000 0001 1111
VPN     = 00                    -> entry 0x1F = 0001 1111
offset  =   00 0000 0001 1111   (0x001F)
PA      = 0x1F x 2^14 + 0x001F
        = 0x7C000 + 0x001F
        = 0x7C01F
bits    = 01 1111 | 00 0000 0001 1111 = 0111 1100 0000 0001 1111
```

Caveat: the entries are written as 8-bit values, and 8 bits plus a 14-bit offset is 22 bits, two more than the PA holds. The source concatenates all 22 bits and keeps the low 20 without saying why (0x17 joined with 0x30F0 gives 00 0101 1111 0000 1111 0000; 0x1F joined with 0x001F gives 00 0111 1100 0000 0001 1111; dropping the leading 00 leaves 0x5F0F0 and 0x7C01F). The reason is that a frame number here only needs 6 bits, and every entry in the table (0x1F, 0x3F, 0x23, 0x17) has 00 in its top two bits. Writing them as two hex digits is only notation.

## Size of a flat page table

So far every page table in this lesson has been a flat page table: one entry for every page number. That design has a cost worth measuring, because the cost turns out to be the reason page tables are organized differently in practice.

### What the table holds

A flat page table has one entry per page of the entire virtual address space. That includes pages the program never touches, such as the large unused stretch between the heap and the stack. The lecture figure for this part (Figure 13-021) shows a flat page table with one entry per virtual page.

Each entry holds the physical frame number plus a few extra bits that say whether and how the page may be accessed, for example protection bits and a present/not-present bit. The frame number accounts for most of a physical address (everything except the page offset), and the extra bits roughly fill the space the offset would have taken. An entry is therefore about the size of a physical address:

| Physical address size | Typical entry size |
|---|---|
| 32 bits | 32 bits (4 bytes) |
| 64 bits | 64 bits (8 bytes) |

### The formula

```
page table size = (virtual memory of the process / page size) x size of one entry
```

The first factor is the number of entries, one per virtual page.

### Worked example: 32-bit virtual addresses

Take 4 GB of virtual memory, 4 KB pages and 4-byte entries.

1. Number of entries: 4 GB / 4 KB = 2^32 / 2^12 = 2^20 = 1,048,576.
2. Size: 2^20 x 4 bytes = 2^22 bytes = 4 MB.

That is 4 MB per process. The figure does not shrink if the process uses only a small part of its 4 GB virtual address space; most of the entries simply describe pages nobody uses, and the flat table pays for them anyway.

This exposes two problems:

- The table is large relative to the memory a typical process actually uses.
- It does not scale to 64-bit virtual addresses. With a 2^64-byte virtual space and the same 4 KB pages and 4-byte entries, the table has 2^64 / 2^12 = 2^52 entries, and 2^52 x 4 bytes = 2^54 bytes, which is 4 MB x 2^32 per process (16 petabytes, PB). No machine has that much memory for one process's page table, let alone several.

Modern processors do use 64-bit virtual address spaces, so the page table has to be reorganized to fit in memory. That reorganization is the multi-level page table in the next section.

### Quiz

The quiz slide lists a flat page table system and asks for the total page table size.

**Quiz:** A system uses flat page tables with 8-byte entries (64-bit physical addresses) and 4 KB pages. It has 2 GB of physical memory and runs two processes that generate 32-bit virtual addresses. The first process uses 1 MB of its virtual address space; the second uses 1 GB. What is the total size of the two page tables?

**Answer:** 16 MB.

1. Entries per process: 2^32 / (4 x 2^10) = 2^32 / 2^12 = 2^20.
2. Size per process: 2^20 x 8 bytes = 8 x 2^20 bytes = 8 MB. (One source writes this as "8 x 2^20" with no unit; it means bytes, so 8 MB.)
3. Two processes: 2 x 8 MB = 16 MB.

Why: the 1 MB and 1 GB usage figures are distractors, because a flat table has an entry for every possible page whatever the process uses. The 2 GB of physical memory does not matter either, since pages beyond it live on disk. Besides the 32-bit virtual addresses and the 4 KB page size, the number that matters is the entry size, 8 bytes, which follows from the 64-bit physical address the system is built to support.

## Multi-level page table structure

### The problem with flat tables

The previous section showed the flat table's problem: its size tracks the virtual address space, not the memory the program uses. At 32 bits that is several MB even for a program that touches a few KB; at 64 bits it is 16 PB with 4 KB pages, and the four-level quiz later in this lesson gets 2 PB with 64 KB pages.

Multi-level page tables aim for two things:

- The total table size should be proportional to the memory the program uses at run time.
- The scheme should work for 64-bit virtual addresses, provided the program does not use the whole space. No real program does.

### Why this can work

The premise comes from how programs use their address space. From the program's point of view, it has 2^64 addresses. As the first section of this lesson showed, it uses only a few regions: code, data and heap at the low ("early") addresses, the stack at the high ("late") addresses, and a large unused gap between them.

Even if each region is several GB, a 64-bit space still leaves many terabytes (TB) unused. A flat table carries an entry for every page of that gap anyway.

The multi-level design keeps one good property of the flat table and drops the bad one. It still indexes tables with bits taken straight from the virtual address, which hardware does cheaply as an array lookup. It avoids allocating table entries for the large regions nobody uses.

### Structure

The virtual address still splits into a page number and a page offset, and the offset is used exactly as before. The change is that the page number is itself split into two fields:

| Field | Role |
|---|---|
| Outer page number (high bits of the page number) | Indexes the outer page table. The selected entry says where to find an inner page table. |
| Inner page number (low bits of the page number) | Indexes that inner page table. The selected entry holds the frame number. |
| Page offset | Unchanged; combined with the frame number to form the physical address. |

The figures walk through this in steps. First the address is shown divided into outer number, inner number and offset. Then the outer number selects an outer-table entry, which points to one inner page table, and the inner number selects the entry in that inner table holding the frame number. A last figure shows that a different outer entry points to a different inner table. The outer number picks the inner table; the inner number picks the entry within it.

At this point the scheme looks like a more complicated way to read the same flat table. If every inner table exists, the inner tables together hold exactly as many entries as the flat table, one per page, and the outer table is added on top as overhead. The savings come from somewhere else, shown next.

### Two-level example

Take a toy virtual address of 8 bits: a 4-bit page number and a 4-bit offset. A flat table needs 2^4 = 16 entries, numbered 0 to 15, and the page number indexes it directly to get the frame number. The figure for this example shows the 8-bit address with its 4-bit page number pointing into a 16-entry flat page table.

As a two-level table, split the 4-bit page number into 2 + 2 bits:

- The 2 outer bits index an outer table of 2^2 = 4 entries.
- Each outer entry points to an inner table of 2^2 = 4 entries.
- The 2 inner bits select the entry in that inner table, which gives the frame number.

The figures show the 4-entry outer table with an arrow from each entry to its own 4-entry inner table, and the inner bits selecting the frame.

Count the entries with every inner table present: 4 inner tables x 4 entries = 16 inner entries, the same as the flat table, plus 4 outer entries, for 20 in total. That is more space than the flat table, not less.

The saving comes from unused ranges. If no page in the range covered by an outer entry is in use, that outer entry is marked invalid and its inner table is never allocated. The last figure shows this: some outer entries are marked unused and their inner tables are gone. The used outer entries tend to be few, and contiguous within each region, because programs use a few compact regions (for example one run at the low end for code, data and heap, and one at the high end for the stack). In a large address space the result is one outer table of reasonable size, most of whose entries are invalid, and a small number of inner tables. The next section puts numbers on this for a 32-bit address space.

## Two-level page table size

The structure of a two-level table (outer table, inner tables, invalid outer entries) is covered in the previous section. This section puts numbers on it: how big the table actually gets for a program that uses a small part of its address space.

### General procedure

1. Offset bits: N, where 2^N = page size.
2. Page-number bits: X outer bits and Y inner bits, where 2^X = entries in the outer table and 2^Y = entries in each inner table. N + X + Y equals the virtual address width.
3. Outer table size = 2^X x entry size.
4. Inner table size = 2^Y x entry size.
5. Number of inner tables used: split the address ranges the program uses by their outer bits. Each distinct outer-bit value needs one inner table. Usually only a few outer entries are in use.
6. Total size = outer table size + (inner tables used) x (inner table size).

The outer table is always allocated in full. Inner tables exist only for outer entries that cover used memory.

### Worked example

Setup:

| parameter | value |
|---|---|
| virtual address | 32 bits |
| page size | 4 KB |
| outer table | 1024 entries |
| inner tables | 1024 entries each, up to 1024 of them |
| entry size | 8 bytes |
| used regions | 0x00000000 to 0x00010000, and 0xFFFF0000 to 0xFFFFFFFF |

**Flat table, for comparison.** One entry per virtual page:

- Pages = 2^32 bytes / (4 x 2^10 bytes per page) = 2^32 / 2^12 = 2^20 entries.
- Size = 2^20 x 8 bytes = 2^23 bytes = 8 MB.

This is the same formula as for flat tables in general: (virtual memory / page size) x entry size.

**Address split.**

| field | bits | why |
|---|---|---|
| outer page number | 10 (bits 31 to 22) | log2(1024) = 10 |
| inner page number | 10 (bits 21 to 12) | log2(1024) = 10 |
| page offset | 12 (bits 11 to 0) | 4 KB = 2^12 bytes |

10 + 10 + 12 = 32, which matches the address width. The lecture figure shows this split together with the two used regions, one at each end of the address space.

**Outer table.** 2^10 entries x 8 bytes = 2^13 bytes = 8 KB.

**Which outer entries are used.** Write the boundary addresses in binary, page number on the left of the bar, offset on the right:

```
low region
0000 0000 0000 0000 0000 | 0000 0000 0000   (0x00000000)
0000 0000 0000 0001 0000 | 0000 0000 0000   (0x00010000)

high region
1111 1111 1111 1111 0000 | 0000 0000 0000   (0xFFFF0000)
1111 1111 1111 1111 1111 | 1111 1111 1111   (0xFFFFFFFF)
```

The outer page number is the 10 most significant bits. Across the whole low region they stay 0000000000, so every page there falls under outer entry 0. Across the high region they stay 1111111111, so every page falls under outer entry 1023. Two of the 1024 outer entries are used; the other 1024 - 2 = 1022 are marked invalid and get no inner table.

For the curious, the inner indices: the low region covers inner entries 0 to 16 of the first inner table (page numbers 0x00000 to 0x00010, 17 pages), and the high region covers inner entries 1008 to 1023 of the last one (0x3F0 to 0x3FF, 16 pages). Only the count of inner tables matters for the size, and a partly filled inner table costs the same as a full one.

**Inner tables.** 2 tables x 2^10 entries x 8 bytes = 2^14 bytes = 16 KB.

**Total.** 8 KB (outer) + 16 KB (inner) = 24 KB, against 8 MB for the flat table. That is a factor of about 340 for this program.

| table | entries allocated | size |
|---|---|---|
| flat | 2^20 | 8 MB |
| two-level: outer | 2^10 | 8 KB |
| two-level: inner | 2 x 2^10 | 16 KB |
| two-level: total | 3 x 2^10 | 24 KB |

### Why this matters

The two-level table grows with the memory the program uses, while the flat table grows with the address space. The four-level quiz in the next section applies the same counting to a 64-bit address space.

Note: the source labels the flat-table division as "2^32 pages" over "bytes per page table entry". The terms are 2^32 bytes (addresses) and 4 KB (4 x 2^10 bytes) per page; the result, 2^20 entries, is correct.

Note: the source calls the outer bits the "highest 10 least significant bits". They are the 10 most significant bits of the address.

## Four-level page table quiz

This quiz applies the two-level sizing method from the previous section to a 64-bit machine with four levels, where the gap between flat and multi-level tables stops being large and becomes absurd.

### Setup

| Parameter | Value |
|---|---|
| Virtual address | 64 bits |
| Page size | 64 KB = 2^16 bytes |
| Page table entry (PTE) size | 8 bytes = 2^3 bytes |
| Memory the program uses | addresses 0 to 4 GB, that is 4 x 2^30 = 2^32 bytes |
| Levels | 4, with the page-number bits split into four equal groups |

The lecture figure shows this setup with, for each level, how many entries are in use out of how many are available. The same numbers appear in the table under step 3 below.

**Quiz:** (a) How large would a flat page table be? (b) How large is the four-level page table?

**Answer:** (a) 2^51 bytes, which is 2 PB. (b) 608 KB. The flat table needs an entry for every virtual page; the four-level table only allocates tables that cover the 4 GB in use. The working follows.

### Flat table

1. Offset bits: a 2^16-byte page needs a 16-bit offset.
2. Number of virtual pages: 2^64 / 2^16 = 2^48. The page number is therefore 64 - 16 = 48 bits.
3. Flat table size: 2^48 entries x 2^3 bytes = 2^51 bytes. Since 2^50 bytes is 1 PB (in binary units, as the source uses), this is 2 PB, or 2048 TB, per process.

### Four-level table

1. Bits per level: 48 page-number bits / 4 levels = 12 bits. Each table at every level has 2^12 = 4096 entries.
2. Size of one table: 2^12 entries x 2^3 bytes = 2^15 bytes = 32 KB.
3. Count the tables, starting from the innermost level, which is the easiest place to start:
   - Pages in use: 2^32 / 2^16 = 2^16 pages.
   - Each innermost table maps 2^12 pages, so the program needs 2^16 / 2^12 = 2^4 = 16 innermost tables.
   - The level above needs 16 entries to point to those 16 tables. One table of 4096 entries holds them easily, so this level has 1 table.
   - That single table needs 1 entry in the level above it, so the second level has 1 table with 1 entry used.
   - The outermost level is always 1 table; here 1 of its entries is used.

| Level | Tables | Entries used | Entries available |
|---|---|---|---|
| 1 (outermost) | 1 | 1 | 4096 |
| 2 | 1 | 1 | 4096 |
| 3 | 1 | 16 | 4096 |
| 4 (innermost) | 16 | 16 x 2^12 = 2^16 | 16 x 2^12 = 2^16 |

4. Total: (1 + 1 + 1 + 16) tables = 19 tables; 19 x 32 KB = 608 KB.

The comparison is 608 KB against 2 PB. The innermost level is fully used because the program's 4 GB is contiguous and starts at address 0, so it fills exactly 16 innermost tables of 256 MB each; the upper levels are almost entirely empty, and every empty entry means a whole subtree of tables below it is never allocated. This is why modern processors use multi-level page tables, typically with at least three levels.

### Caveats on the source

Note: the source's answer line gives the flat size as "2^51 entries"; its own working gives 2^48 entries and 2^51 bytes, and bytes is correct.

Note: the source's per-level list says 2^12 = 1024 available entries; 2^12 = 4096 (1024 is 2^10, probably carried over from the 32-bit example). The 608 KB total is unaffected because the size step uses 2^12 directly.

The source also mislabels a few units without changing any result: it splits "48 pages" into four, where it means 48 bits; it divides "2^32 entries" by the page size, where it means 2^32 bytes; and it divides by "entries per page" where it means entries per page table.

## Choosing the page size

The page size is a design parameter of the processor, and it sets the balance between two costs: how big the page tables get, and how much allocated memory goes unused.

### The tradeoff

| Page size | Benefit | Drawback |
|---|---|---|
| Smaller | Less internal fragmentation | Larger page tables, in particular the innermost tables of a multi-level page table |
| Larger | Smaller innermost page table; the tables above it often need only one entry, pointing to the next level down | More internal fragmentation |

Small pages mean more pages cover the same virtual address space, so there are more page table entries. Large pages mean fewer entries, but each allocation wastes more space at its end (internal fragmentation, defined next).

### Internal fragmentation

The OS gives memory to an application only in whole pages. If a request is not an integer multiple of the page size, the last page is only partly used. The rest of that page is allocated to the application but holds nothing. This leftover space is **internal fragmentation**: waste inside an allocation, as opposed to gaps between allocations.

The lesson's figure (13-035) shows this. An application's request spans several consecutive pages. The request ends partway through the last page, and the unused tail of that page is marked with a red bracket and blue shading. The larger the page, the larger that tail can be: with 4 KB pages a request wastes at most just under 4 KB; with 1 MB pages it can waste just under 1 MB.

Two consequences follow:
- The wasted space is real physical memory, held by an application that does not use it.
- When the page is evicted to disk, the whole page goes to disk, unused part included. This matters less, because disk is much larger than main memory.

### The compromise

This is the same kind of decision as choosing the cache block size in Lesson 12: neither extreme wins, so designers pick a middle value. In practice page sizes range from a few KB to a few MB.

Two data points:
- x86 processors typically use 4 KB pages. When x86 was designed, the concern about wasted memory pushed designers toward small pages.
- For 64-bit processors in the 2010s and later, with memories of GB to TB, a page of around 1 MB is still small relative to memory, and the waste from internal fragmentation stays modest.

Note: one passage of the awpala notes says page sizes are "typically on the order of 4 KB to 64 KB". That range describes the sizes used in the lesson's own examples, not the design range. The same notes, and the drharris notes, give the general answer as a few KB to a few MB, which also covers the 1 MB example above.

## Memory access time with translation

Paging works. The next question is what it costs on every load and store.

### Steps of a load

Take `LOAD R1 = 4(R2)`. The processor adds the constant 4 to the contents of `R2`; the result is the VA the program wants.

Without translation, a load or store takes three steps:

1. Compute the VA. Fast: an addition of two values already in the processor (the instruction's constant and a register).
2. Compute the page number. Fast: it is just a bit field of the VA.
3. Access the cache. Fast, except on the occasional miss that goes to memory.

With translation, steps 1 and 2 stay, and three more come before the data access:

3. Compute the physical address of the PTE: the page table's base address plus the page number scaled by the entry size. Fast.
4. Read the PTE. Fast only if the page table sits inside the processor; slow if it is in memory, slower still if it is on disk.
5. Form the physical address from the frame number in the PTE and the page offset from the VA. Fast.

Then the cache is accessed with the physical address, sometimes going on to memory. The lecture figure for this part shows the two step lists side by side, with and without translation.

With a multi-level page table, steps 3 to 5 repeat once per level: compute the PTE address for that level, read the PTE, and use what it returns to find the next level's table or, at the last level, the frame.

### Why the PTE read is slow

A page table cannot be guaranteed to fit in the processor. A multi-level table for one process is usually modest, but nothing bounds it in general, so the PTE read normally goes to memory. When it does, every load or store pays at least one PTE read about as slow as a cache miss, which is the cost caches exist to avoid. Caching PTEs lowers this cost, as the second quiz below shows, but does not remove it. A four-level table pays four of them, one per level. One data access can turn into several memory accesses.

Note: the source says a multi-level table is "on the order of 1 MB". That is a rough ballpark, not a computed value; the worked examples in this lesson come to 24 KB (two-level) and 608 KB (four-level), both below it. The point stands either way: the size is not bounded by anything the processor can hold.

Note: the source attributes the slow access to "the third" operation, but in its own list the slow one is the fourth, reading the PTE. It also calls steps 3 and 5 "simple addition". The PTE address needs the page number multiplied by the entry size before the add, and the physical address is the frame number concatenated with the offset (frame number x page size + offset), not a sum of the two fields.

### Translation quizzes

Each quiz has its own setup figure. Both quizzes use the processor below with a three-level page table, and the second quiz changes only whether PTEs are cached.

| Parameter | Value |
|---|---|
| VA computation | 1 cycle |
| Cache hit | 1 cycle |
| Memory access | 10 cycles |
| Data hit rate | 90% |
| Page table levels | 3 |

**Quiz:** With PTEs not cached (every PTE read goes to memory), how many cycles does a load such as `LW R1, 4(R2)` take?

**Answer:** 33 cycles. Step by step:
- VA computation: 1.
- Three PTE reads from memory: 3 x 10 = 30.
- Data cache access: 1.
- Expected miss penalty: (1 - 0.90) x 10 = 0.1 x 10 = 1.
- Total: 1 + 30 + 1 + 1 = 33.

Of the 33 cycles, 30 go to the page table walk.

**Quiz:** Same processor, but PTEs are cached like data, with the same 90% hit rate. How many cycles does the load take?

**Answer:** 9 cycles. Each PTE read now costs a cache access plus the expected miss penalty, 1 + 0.1 x 10 = 2 cycles.
- VA computation: 1.
- Three PTE reads: 3 x 2 = 6.
- Data cache access: 1.
- Expected miss penalty: 1.
- Total: 1 + 6 + 1 + 1 = 9.

The translation part drops from 30 cycles to 6. That is still six cycles of overhead on an access whose data part costs two, so translation stays expensive even with cached page tables. The next section's translation look-aside buffer (TLB) addresses this.

## Translation look-aside buffer

Programs issue virtual addresses, and every one of them has to be translated to a physical address before the data can be fetched. Walking the page table for each load and store is slow. To speed this up, the processor has a dedicated structure, the TLB: a cache that holds only virtual-to-physical translations. The lecture's introductory figure shows the TLB as a structure inside the processor.

### Why not keep translations in the data cache

Page table entries can already sit in the ordinary data cache, so the TLB needs a reason to exist. There are two.

First, size. The data cache is large, but almost all of it holds program data. One translation covers a whole page of that data, so a small number of translations covers a lot of cache contents. A structure that stores only translations can therefore be small, and a small structure is fast.

Worked example:

1. A program touches 16 KB of data. To hold it, the cache needs 16 KB.
2. With 4 KB pages, 16 KB / 4 KB = 4 pages.
3. Four pages need four translations, so a 4-entry TLB covers the same data as the 16 KB cache.

A 4-entry structure can be looked up quickly; one source describes the cost as much less than one cycle per translation.

Second, depth. With a multi-level page table, translating through the cache means one cache access per level, because each level's entry points to the next table. The TLB stores only the final result of the walk, the frame number. A 4-level page table therefore costs 4 cache accesses per translation, but 1 TLB access, and the TLB cost stays at 1 however many levels the page table has.

| Translation path | Accesses for a 4-level page table |
|---|---|
| Page table entries read through the data cache | 4 (one per level) |
| TLB | 1 (final frame number only) |

### A load or store with a TLB

1. Form the virtual address.
2. Look up the translation in the TLB.
3. Use the resulting physical address to access the cache for the data.

When both the TLB and the cache hit, the whole sequence takes one to two cycles.

### TLB miss

The second lecture figure shows the miss path. If the translation is not in the TLB:

1. Translate the address by walking the page table or tables.
2. Insert the resulting translation into the TLB, so later accesses to the same page can hit while the entry remains.

Which party performs the walk, the operating system or the processor, is the subject of the next section.

## Who handles a TLB miss

When the TLB misses, something has to walk the page tables, find the translation, and put it into the TLB. The lecture poses this as a quiz, though the content is really exposition.

**Quiz:** Who handles a TLB miss: the OS or the processor?

**Answer:** Either one. Both designs exist and both work. The OS can find the translation in software and write it into the TLB, or the processor can read the page tables itself and fill the TLB with no OS involvement.

The quiz figures show the question with the two candidates listed, the OS and the processor; in the answer figure both are marked as acceptable.

### Software TLB miss handling

The OS handles the miss by running a small routine whose only job is to fill the TLB with the right translation. The hardware never reads the page table; all it uses is the TLB.

The advantage is freedom of layout. Since no hardware has to understand the page table, the OS can store translations however it likes. It need not use a table at all: a binary tree or a hash table works just as well, as long as the routine can produce the right entry.

### Hardware TLB miss handling

The processor walks the page table itself, much as it handles a cache miss in hardware. This has two consequences:

- The page tables must be in a form the hardware can read directly, which means the flat or multi-level tables described earlier in this lesson.
- The processor needs extra hardware to read the table and step through its levels in order.

The payoff is speed. A hardware walk behaves like a hardware cache-miss path, so it is faster than software handling.

### Which one processors use

| Approach | Who walks the table | Page table form | Cost | Speed | Typical users |
|---|---|---|---|---|---|
| Software | OS routine | Anything (table, tree, hash table) | Less hardware | Slower | Some embedded processors |
| Hardware | Processor | Flat or multi-level, hardware-readable | Extra hardware | Faster | Most high-performance processors, such as x86 |

Hardware handling wins in high-performance processors because it is faster and the extra hardware is cheap by modern standards. Some embedded processors use software handling to save that hardware. Their simpler workloads also miss in the TLB less often, so the slower path runs less often.

Note: the source calls the two approaches "software TLB mishandling" and "hardware TLB mishandling." The standard term is TLB miss handling; nothing is being handled badly.

## TLB size and organization

A TLB is a cache whose contents happen to be translations, so the usual cache questions apply to it: how many entries, and how associative.

### How many entries: the TLB size quiz

The figure for this quiz shows the setup and four answer ranges.

**Quiz:** A processor has a 32 KB cache with 64-byte blocks and uses 4 KB pages. How many TLB entries give the TLB a miss rate similar to the cache's? Choose the best option.

- 8 to 512
- 64 to 32768
- fewer than 64
- more than 256

**Answer:** 8 to 512. The TLB has to cover the same memory the cache holds, and the number of pages that takes depends on how the cached data is spread over pages.

The two bounds come from the two extremes of that spread:

| Case | Calculation | TLB entries |
|---|---|---|
| Lower bound: every cached page is fully used | 32 KB / 4 KB per page = 8 pages | 8 |
| Upper bound: every cached block is in a different page | 32 KB / 64 bytes per block = 32768 bytes / 64 bytes = 512 blocks, so up to 512 distinct pages | 512 |

For the lower bound, 32 KB of cached data packed into whole pages fills 8 pages, and 8 entries cover it. For the upper bound, the cache holds 512 blocks (32 KB = 2^15 = 32768 bytes, divided by 64 bytes per block). Nothing forces those blocks to share pages. In the worst case each one sits in its own page, and an 8-entry TLB would then cover only 8 of the 512 cached blocks at a time. Matching the cache's hit rate in that case takes 512 entries. Real programs land between the two, hence the range.

The other options fail on one bound or the other. "Fewer than 64" ignores the scattered case, "more than 256" ignores the packed case, and 32768 is the cache size in bytes, not a count of pages.

Note: the awpala explanation first calls "fewer than 64" the most appropriate choice before working out the scattered case and settling on 8 to 512. The stated correct answer, and the arithmetic above, is 8 to 512.

### Associativity

The organization diagram lists three cache-like properties of a TLB: its associativity, its size, and the option of a second level. A TLB is small, and small structures are fast. That speed is already in hand, so there is no reason to buy more of it with a direct-mapped design, which would give up hit rate to gain speed the TLB does not need. TLBs are therefore fully associative or highly set-associative. A direct-mapped TLB is unusual.

### Size in practice

The TLB should hit at least as often as the cache. Because one cached block can need its own page, this means the TLB has to cover more memory than the cache holds. Typical TLBs have 64 to 512 entries, the upper part of the quiz's 8-to-512 range. The top end equals the quiz's scattered case of 512; the bottom end sits well above its packed case of 8.

When a target hit rate needs more entries than that, a single larger TLB would start to lose its speed. The alternative is a two-level TLB:

| Level | Size | Hit time |
|---|---|---|
| Level 1 (L1) TLB | small | 1 cycle |
| Level 2 (L2) TLB | larger, several thousand entries | several cycles |

The L2 TLB is checked only when the L1 TLB misses. Several cycles is slow by L1 standards but still far faster than walking the page table in memory, and the L2's larger size gives a high overall hit rate. The next section works through hit and miss counts for this arrangement.

## TLB performance quiz and outro

This quiz counts hits and misses in a two-level TLB for a simple, regular access pattern.

### Setup

The lecture figure (13-050A) poses the quiz: a 1 MB array read through an L1 and an L2 TLB. The parameters are below.

| Parameter | Value |
|---|---|
| Data | one 1 MB array, page-aligned (it starts at the beginning of a page) |
| Access pattern | read 1 byte at a time, start to end, and repeat the full sweep 10 times |
| Other memory accesses | none |
| Page size | 4 KB |
| L1 TLB | 128 entries, direct-mapped |
| L2 TLB | 1024 entries, direct-mapped |
| Initial state | both TLBs empty |

**Quiz:** How many hits and misses occur in the L1 TLB, and how many in the L2 TLB?

**Answer:** L1: 10,483,200 hits and 2560 misses. L2: 2304 hits and 256 misses. The L2 TLB is only consulted when the L1 TLB misses, so its total accesses equal the L1 misses: 2304 + 256 = 2560. The derivation follows.

### Step 1: number of pages

The array is 1 MB = 2^20 bytes and a page is 4 KB = 4 x 2^10 = 2^12 bytes.

```
2^20 / 2^12 = 2^8 = 256 pages
```

Because the array is page-aligned, it covers exactly 256 pages with no partial page at either end.

### Step 2: one sweep through the L1 TLB

The first byte of each page needs a translation that is not yet in the TLB, so it misses. The other 4096 - 1 = 4095 bytes of that page use the same translation and hit.

```
L1 misses per sweep = 256              (one per page)
L1 hits per sweep   = 4095 x 256 = 1,048,320
check: 1,048,320 + 256 = 1,048,576 = 2^20 accesses
```

On the very first access both TLBs are empty, so it misses in L1 and in L2. The translation is then placed in both levels.

### Step 3: why L1 misses every page on every sweep

The L1 TLB has 128 entries and the array needs 256. Direct-mapped, a page's entry is its virtual page number mod 128, so array pages i and i + 128 always share an entry: page 128 overwrites page 0, page 129 overwrites page 1, and so on. At the end of a sweep the L1 TLB holds pages 128 to 255, the second half of the array. The next sweep starts at page 0, finds page 128 in its entry, and misses; the same happens for every page after it. Each of the 10 sweeps therefore produces 256 L1 misses and 1,048,320 L1 hits. (Full associativity with least-recently-used replacement would not help: a cyclic sweep over 256 pages through 128 slots evicts each page just before it is needed again.)

### Step 4: the L2 TLB

The L2 TLB has 1024 entries, enough for all 256 pages, and consecutive pages land in distinct entries, so nothing is evicted. In sweep 1 every L1 miss is also an L2 miss, because L2 is still being filled: 0 hits and 256 misses. In each of the 9 later sweeps, all 256 L1 misses hit in L2.

| Sweeps | L1 hits | L1 misses | L2 hits | L2 misses |
|---|---|---|---|---|
| Sweep 1 | 4095 x 256 = 1,048,320 | 256 | 0 | 256 |
| Sweeps 1 to 10 total | 10 x 4095 x 256 = 10,483,200 | 10 x 256 = 2560 | 9 x 256 = 2304 | 256 + 9 x 0 = 256 |

The L2 TLB's zero hits in sweep 1 are not a failure. That sweep is simply when it is populated; afterwards it absorbs every L1 miss, which costs several cycles instead of a page-table walk in memory.

### Lesson outro

Virtual memory matters on its own, and the next lesson, on advanced cache optimizations, builds on it directly.
