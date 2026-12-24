# Lesson 16 - Storage

## Storage: roles, performance, reliability, types

This lesson covers storage systems such as hard drives and how they connect to the rest of the computer. The point is to understand why storage is far slower than main memory, and also why it holds far more data.

### What storage is for

Storage has two main roles in a computer system. The lesson's opening figure (Figure 16-001) shows storage in the system serving both of them, summarized here:

| Role | What storage does |
|---|---|
| Files | Holds every file: programs, data, settings, and the operating system itself |
| Virtual memory | Backs the pages that do not fit in physical memory. The data of all running applications cannot sit in main memory at once, so many pages live on disk and are loaded into memory when a program touches them |

### Performance

Two metrics matter for storage performance:

- **Throughput** is the number of bytes delivered per unit time. It improves over time, but more slowly than processor speed has.
- **Latency** is the response time: how long the device takes to return a requested page of data. It improves too, but very slowly, and even more slowly than the latency of dynamic random access memory (DRAM).

Storage throughput therefore falls further behind processor speed over time, and storage latency falls further behind DRAM latency.

Note: one source writes latency as "improving (very slowly, more so than DRAM)", which can be read either way. The intended meaning is that storage latency improves more slowly than DRAM latency, not that it improves faster.

### Reliability

Reliability matters more for storage than for most other components. When a processor fails, the machine is out of service until someone replaces it; after that it reboots and returns to its normal state. When a disk fails, the programs, data and settings on it are gone. That loss is catastrophic in a way that a processor failure is not.

### Types of storage

The devices used for storage are diverse:

- magnetic disks (traditional hard drives)
- optical disks, such as compact discs (CDs) and digital video discs (DVDs)
- magnetic tape, used mostly for backup
- flash drives
- and others

The rest of the lesson takes these in turn, starting with magnetic disks.

## Magnetic disk geometry, sectors and capacity

A magnetic disk, today usually called a hard disk, stores bits as magnetized regions on spinning surfaces. Older floppy disks are magnetic disks too and work the same way; hard disks are simply the ones still in common use.

### The parts

- **Spindle**: a shaft turned by a motor. Every platter is fixed to the same spindle, so all platters rotate together at one uniform speed.
- **Platter**: a disk coated with magnetic material on both sides. Each of the two surfaces holds data bits.
- **Magnetic head**: reads one surface. There is one head per surface.
- **Head assembly**: the arm structure that carries all the heads. It moves them in unison, so every head is always at the same radial distance from the spindle.

### Tracks and cylinders

Hold the head assembly still while the platters spin, and each head traces a circle on its surface. That circle, at a fixed radial distance from the spindle, is a **track**. To reach a different track, the assembly changes the heads' radial distance. Because of this geometry, data is naturally laid out track by track.

Since all heads move together, at any position each head sits over one track on its own surface, and all of those tracks share the same radius. That set of same-radius tracks across every surface is a **cylinder**. All tracks in a cylinder are under their heads at the same time, so they can all be accessed without moving the assembly.

### Sectors

A track holds far too many bits to treat as one unit, so it is divided into **sectors**. A sector is the smallest unit the disk can read. As it passes under the head, a sector presents three parts in order:

| Part | Content | Purpose |
|---|---|---|
| Preamble | A recognizable bit pattern | Marks the start of the sector and tells the head which sector it is |
| Data | The stored bits | The payload |
| Checksum / error-correction code | Redundant bits | Detects and corrects read errors |

When the assembly arrives at a cylinder, the heads do not yet know where they are along the track. They watch for a preamble; once they find one and see which sector it is, they know their position within the track and can tell whether it is the target sector.

### Capacity

Capacity is the product of the geometry:

```
capacity = (# platters) x (2 surfaces per platter) x (# tracks per surface)
           x (# sectors per track) x (# bytes per sector)
```

The number of tracks per surface equals the number of cylinders, since each cylinder takes exactly one track from each surface.

Typical values:

| Factor | Typical value |
|---|---|
| Platters | 1 to 4 |
| Tracks per surface (cylinders) | thousands |
| Sectors per track | tens to hundreds |
| Bytes per sector | 0.5 to 1 kilobyte (KB) |

As an illustration with values inside these ranges (not from the lecture): 4 platters give 4 x 2 = 8 surfaces; 8 x 2,000 tracks = 16,000 tracks; 16,000 x 100 sectors = 1,600,000 sectors; 1,600,000 x 512 bytes = 819,200,000 bytes, about 0.82 gigabytes (GB), or 0.76 gibibytes (GiB) in binary units.

Fitting a large capacity into a small drive is a mechanical problem. The platters and the head assembly between them must be thin and closely spaced; the lecture gives a typical total width of about 2.5 inches for this stack, with tracks packed tightly. The head assembly must then position itself precisely enough to land on one of those tightly packed tracks.

### Figures

The lecture figures build the picture up one piece at a time:

| Figure | Shows |
|---|---|
| 16-002 | A complete magnetic hard disk |
| 16-003 | A spindle with several platters attached |
| 16-004 | One platter, both surfaces coated with magnetic material |
| 16-005 | Heads on a common head assembly, one over each surface |
| 16-006 | Top view of a platter: concentric tracks cut into sectors, each sector drawn as a black preamble dot, a blue data run and a red checksum |

## Components of disk access time

A disk access is a sequence of mechanical and electronic steps, each with its own delay. Their sum is the access time for a spinning disk; the last term is the input/output (I/O) bus time:

```
access time = seek time + rotational latency + data read time + controller time + I/O bus time
```

Figure 16-007 in the lecture shows the components of a disk access. The table below lists them in the order of the formula, which is also the order in which they occur.

| Component | What happens | What sets its length |
|---|---|---|
| Seek time | The head assembly moves the heads radially to the cylinder that holds the target data | Distance in cylinders and head movement speed |
| Rotational latency | With the heads on the right cylinder, the disk waits for the preamble of the target sector to rotate under the head | Rotation speed and where the sector happens to be |
| Data read | The head reads from the preamble through the end of the sector | Rotation speed and sectors per track |
| Controller time | The disk controller checks the checksum and confirms the sector is correct | Controller speed |
| I/O bus time | The verified data is sent over the I/O bus to main memory | Bus speed |

### Data read and sectors per track

Reading one sector takes the fraction of a rotation that the sector occupies. If a track holds a single sector, the read takes a full rotation. If it holds 10 sectors, the read takes 1/10 of a rotation. In general:

```
data read time = (1 / sectors per track) x (time per rotation)
```

### The spinning assumption

The formula assumes the platters are already rotating. A stopped disk first has to spin up, which adds several seconds. In practice a disk that is accessed often stays spinning, so the spin-up cost is paid rarely. Several seconds is a few hundred times a disk access of about 10 milliseconds (ms), such as the 11 ms in the disk access time quiz below.

### One access at a time, and queuing delay

A cache or DRAM can have several accesses in flight at once. A disk cannot. All heads sit on one assembly, so while it seeks to or reads one cylinder it cannot reach any other. Accesses are served strictly one after another.

The time the operating system (OS) sees for a request adds one more term to the access time: queuing delay, the time the request waits for earlier accesses to finish before the head can move for it. The disk access time above does not include it, and under load it is a large part of the total:

```
request time seen by the OS = queuing delay + access time
```

The next section, the disk access time quiz, works through a numeric example of these components.

## Disk access time quiz

This quiz applies the access-time components from the previous topic (seek time, rotational latency, data read, controller time, I/O bus time, queuing delay) to one concrete disk. The quiz figure (Figure 16-009A) lists the disk parameters and the answer; the table below carries the same setup.

| Parameter | Value |
|---|---|
| Cylinders | 1000, numbered 0 through 999 |
| Sectors per track | 10 |
| Starting head position | cylinder 0 |
| Head assembly speed | 10 microseconds (µs) per cylinder of radial movement |
| Rotation speed | 100 rotations per second |
| Controller and I/O bus | ideal, effectively zero time |
| Earlier requests | none, so no queuing delay |

**Quiz:** Every byte on the disk is equally likely to be requested. What is the average time to read one randomly chosen byte?

**Answer:** 11 ms. With an ideal controller and bus and no queue, only three components remain: seek time, rotational latency and data read. The working follows.

### Seek time

The head starts at cylinder 0 and the target cylinder is uniformly random over 1000 cylinders. On average the head travels half the disk:

- average distance = 0.5 x 1000 = 500 cylinders
- seek time = 500 cylinders x 10 µs per cylinder = 5000 µs = 5 ms

Strictly, the mean of a uniform choice over 0 to 999 is 499.5 cylinders, or 4.995 ms. The quiz rounds to 500 cylinders, and the difference does not matter here.

### Rotational latency

Once the head is on the right cylinder, it waits for the target sector's preamble to come around. The sector may be just arriving (no wait) or may have just passed (almost a full rotation of wait). For a random sector the average is half a rotation:

- one rotation = 1 s / 100 = 10 ms
- rotational latency = 0.5 x 10 ms = 5 ms

### Data read

The byte sits somewhere in a sector, and the smallest unit the disk can read is a whole sector. With 10 sectors per track, reading one sector takes a tenth of a rotation:

- data read = 0.1 x 10 ms = 1 ms

### Total

| Component | Time |
|---|---|
| Seek time | 5 ms |
| Rotational latency | 5 ms |
| Data read | 1 ms |
| Controller and bus | 0 ms |
| Queuing delay | 0 ms |
| Total | 11 ms |

Seek time and rotational latency account for 10 of the 11 ms. The actual transfer of data is the cheap part; getting the head to the right place is the expensive part.

Note: the source says the cylinders are numbered 0 through 9999, which would be 10,000 cylinders. The stated count is 1000, so the range is 0 through 999, and the 500-cylinder average seek uses 1000.

Note: the source explains rotational latency as the head landing "directly on the correct track" or "a full rotation away from the correct track". The track is already reached at that point; it means the correct sector.

## Trends for magnetic disks

Disk capacity and each component of a disk access improve at their own pace, and most of the access components improve slowly. The lecture's trend figure (Figure 16-010) covers capacity, seek time, rotation speed, and the controller and bus; the table below summarizes the trend for each, as the lecture describes it.

| Component | Recent values | Rate of improvement | Main limit |
|---|---|---|---|
| Capacity | doubles every 1 to 2 years | exponential | not discussed |
| Seek time | 5 to 10 ms | slow, slight | head mechanics, platter diameter |
| Rotation speed | 5,000, then 10,000, then 15,000 rotations per minute (RPM) | slow, steady | platter materials, noise |
| Controller and bus | small share of access time | modest | not discussed |

### Capacity

Capacity, the amount of data one disk holds, has grown exponentially for years, roughly doubling every 1 to 2 years. It is the only trend in the table that improves quickly.

### Seek time

Seek time has sat at about 5 to 10 ms for years, with only slight gains. There are two ways to shorten it:

- Move the head assembly faster. The head must still stop precisely on a closely spaced track, so speed and precision pull against each other, and this is hard.
- Shrink the platters, so the head travels a shorter radial distance. Diameters went from 5 inches to 3.5 inches to 2.5 inches, and smaller since.

Most of the recent improvement came from the second option. Neither option moves fast, so seek time improves slowly.

### Rotation speed

Rotation speed has gone from 5,000 RPM to 10,000 RPM to 15,000 RPM. Two things hold it back. Spinning a platter faster needs better platter materials. Faster disks are also louder and higher pitched, which customers do not enjoy. The result is slow, incremental gains.

To see what these speeds buy, convert them to rotational latency (this conversion is not in the sources, but follows from the rotational-latency definition in Components of disk access time and the half-rotation average used in the disk access time quiz). The average rotational latency is half a rotation:

| RPM | Time per rotation | Average rotational latency |
|---|---|---|
| 5,000 | 60 s / 5,000 = 12 ms | 6 ms |
| 10,000 | 60 s / 10,000 = 6 ms | 3 ms |
| 15,000 | 60 s / 15,000 = 4 ms | 2 ms |

Tripling the rotation speed, from 5,000 to 15,000 RPM, saved 4 ms of average rotational latency per access.

### Controller and bus

Disk controllers and the I/O bus improve at a modest, acceptable rate. They are now a small and shrinking fraction of total access time. What is left is mechanical: access time is increasingly dominated by seek time, and to a lesser extent by rotational latency.

### Why disks lag

Taken together, disk performance improves more slowly than processors or main memory. Processors and DRAM are built from transistors and benefit from Moore's law, the steady doubling of transistors per chip. A disk's speed is bound by moving parts and by the materials they are made of, and neither follows Moore's law. Capacity grows quickly; the time to reach any particular byte improves slowly.

## Optical disks

### How an optical disk works

An optical disk has the same basic layout as a magnetic disk: a rotating platter with data bits on its surface, organized into tracks much as on a hard disk. The difference is how the bits are read. A magnetic disk uses a head that flies close to the surface. An optical disk instead aims a laser at the surface; the surface material reflects the beam, and a detector turns the reflected light into a 0 or a 1.

The lesson's figure (Figure 16-011) shows an optical disk being read by a laser.

### Why optical disks are portable

A magnetic head sits so close to the platter that a speck of dust can scratch it, or stick to it, and then the head no longer works, so a hard drive must be a sealed enclosure, installed once and left inside the computer. An optical drive has no head near the surface, and the laser makes no mechanical contact, so dust, smudges and similar surface flaws cause fewer problems. That tolerance lets the disk be removed and carried around, and a standard disk format lets any drive read it. CDs and DVDs are the familiar examples. Optical disks are used mostly to carry data around and to store music and movies.

### Why optical disks improve slowly

Portability has a cost. A disk written in one drive must be readable in any other drive, so the disk format has to be standardized. That slows improvement in two stages:

1. A better technology must first go through a standards process, where companies agree that it will be a standard.
2. Only then does it make it into products.

So even when the underlying optics improve, none of that progress shows until a new standard is decided on and products are released.

Hard drives face a much lighter constraint, as the comparison below shows.

| | Magnetic hard drive | Optical disk |
|---|---|---|
| What is standardized | How the enclosure connects to the rest of the computer | The media itself, so any drive can read any disk |
| Freedom to change | Internals can change with each new technology | The media format cannot change without a new standard |
| Effect on improvement | Tracks the pace of the technology | Waits for the standards process, then for products |

A hard drive maker can redesign everything inside the box as long as it still plugs into the same connector. An optical disk maker cannot change the disk without everyone else's drives agreeing to it.

## Magnetic tape and the disk vs tape quiz

### What tape is for

The lecture's magnetic tape slide covers four points: tape is for backup, it has large capacity and replaceable media, its access is sequential, and it is dying out. The rest of this section expands those points.

Magnetic tape is backup storage, also called secondary storage. It is not where the system first looks for data; the hard drive fills that role. Tape keeps a copy that you go to when the primary copy is lost or needs restoring. It is also where data ends up when it has not been used for a long time and was moved off the disk and stored away.

Tape has two practical strengths:

- **Large capacity.** A single tape holds a lot of data.
- **Replaceable media.** The tape cartridge is separate from the tape machine. When one fills up, you swap in another, so capacity is not limited to one tape.

### Sequential access

Tape access is sequential. To reach a piece of data, the drive winds the tape along its length until the target position passes under the head. There is no way to jump directly to an arbitrary spot, as a disk head can by moving to a cylinder.

This makes tape a good fit for work that is sequential anyway:

- writing a backup, which streams a large amount of data onto the tape for a long time;
- restoring a backup, which streams it back off in the same order.

It makes tape a poor fit for anything that needs random access. Virtual memory is the standard example: pages are read and written in an order set by the running program, and each access would mean winding the tape to a new position. A disk handles that pattern; a tape does not.

### Why tape is dying out

Two economic reasons:

1. **Low production volume.** Few people buy tape, so it is made in small numbers and its cost per unit does not fall the way disk cost does. Disks are mass-produced, and mass production keeps pushing their price down.
2. **A whole hard drive is now cheaper than tape.** A complete hard drive, with its motor, head assembly and electronics, costs less than some tape plus the machine that reads it. A universal serial bus (USB) drive is just a hard disk with a USB interface, and people use it for backup.

The two reasons feed each other: low demand keeps volume low, and the price gap keeps demand low.

### Quiz: disk or tape

**Quiz:** For each application, mark whether disk, tape, or both are a good choice for performance.

1. Read an entire 1 GB file from start to end.
2. Read only the first and the last byte of a 1 GB file.
3. Make a cat happy.

**Answer:**

| Application | Disk | Tape | Why |
|---|---|---|---|
| Read an entire 1 GB file, start to end | yes | yes | The access is sequential. Disk handles it fine, and sequential reading is exactly what tape does well. |
| Read only the first and last byte of a 1 GB file | yes | no | Disk has random access, so it seeks to the first byte, then to the last. Tape must wind through the whole 1 GB to get from one end to the other, all to read two bytes. |
| Make a cat happy | no | yes | A joke item. A long, string-like tape entertains a cat; a sealed disk does not. |

The second row is the one that matters: the same file, read two different ways, changes the right answer. Tape is only as good as the access pattern is sequential.

## DRAM and flash as storage (SSDs)

### Why not store everything in DRAM

Magnetic disk performance is held back by mechanics and materials, not by Moore's law (see Trends for magnetic disks). DRAM is built from transistors, so its capacity does track Moore's law, and it is far faster. An obvious question follows: why not use DRAM as storage?

The speed gap is large. A disk access takes about 10 ms. A DRAM access takes well under 1 µs. That is a difference of at least three orders of magnitude, so DRAM has at least 1,000 times lower latency (10 ms / 1 µs is already 10,000). Cost points the other way: per GB, disk is about 100x cheaper. A factor of 100 in price is enough to keep bulk storage on disk, even with a factor of at least 1,000 against it in latency.

Note: one source says disks do not follow Moore's law and, in the next sentence, that DRAM capacity grows "at a comparable rate" to disks, which reads as a contradiction. Disk capacity in fact doubles every 1 to 2 years (Trends for magnetic disks), so the capacities do grow at comparable rates; the part of the disk that misses Moore's law is its speed (seek and rotation), not its capacity. Read that way, the two sentences agree.

### Solid-state disks

A solid-state disk (SSD) is storage made only of solid-state electronic parts, with nothing that spins. It is not a disk at all. The name stuck because it is intended as a replacement for a disk.

The lecture slide (Figure 16-015) lists two ways to build one, summarized here:

| | DRAM + battery SSD | Flash SSD |
|---|---|---|
| Speed | Very fast | Fast, much faster than disk but slower than DRAM |
| Reliability | High, more so than a hard drive | More resistant to impact than disk: no moving parts (see the hybrid section) |
| Cost | Very expensive | Higher per GB than disk (see the hybrid section) |
| Capacity | Not given in the lecture | Smaller than disk: GB vs terabytes (TB) |
| Power | Must stay powered | Low; no moving parts, long idle periods |
| Archiving | Poor (data lost when the battery runs out) | Not rated; keeps data with no power |

**DRAM plus battery.** The SSD holds data in DRAM, adds a controller that keeps refreshing the DRAM, and adds a battery so the contents survive when the computer is off. It is fast and reliable and costs a great deal. It is a poor archive: once the battery runs down, the data is gone. A magnetic disk, by contrast, keeps its data for a very long time as long as the hardware does not wear out.

**Flash.** Flash memory is made with transistor technology similar to that of DRAM and processors, so it also improves with Moore's law. It uses little power because nothing spins, and it is fast: much faster than disk, slower than DRAM. Its capacity is smaller, in GB where disks reach TB. Its main advantage over the DRAM-plus-battery design is that it keeps data without any power, which is what storage is supposed to do. Data left in flash for several years will probably still be readable; the battery of a DRAM SSD will almost certainly be dead after a couple of years.

Flash wins on speed and power, disk wins on capacity and cost per GB. The next topic combines the two.

## Hybrid magnetic-flash and the flash vs disk quiz

### Why combine the two

A popular design pairs a magnetic disk with flash memory. The lecture slide shows a magnetic disk combined with flash. Each medium covers the other's weaknesses:

| Property | Magnetic disk | Flash |
|---|---|---|
| Cost per GB | Low | Higher |
| Capacity | Large, terabytes in a small package | Smaller, gigabytes |
| Power | High: the platters spin constantly, even when no data is being accessed | Low: no moving parts |
| Speed | Slow, limited by mechanical movement | Fast |
| Shock | Sensitive to impacts while spinning: a fall can make the heads scratch the surface, permanently damaging tracks and possibly the head | More resistant to impacts: no moving parts |

The idea is to use flash as a cache for the disk:

- Bulk data lives on the disk, which supplies the capacity.
- Frequently accessed data is kept on the flash, which supplies the speed.
- If the flash is large enough to hold what the user is working with, the disk can be spun down and powered off. It is spun up only on a "flash miss", when the requested data is not in the flash.
- Both media are non-volatile: they keep data without power. Turning the machine off loses nothing on either one. A disk plus DRAM hybrid would not have this property, because DRAM needs power to hold its contents.

### Quiz: flash vs disk vs both

**Quiz:** A user repeats this sequence 4 times:

1. Play a game for 2 hours: read 2 GB, then write 10 megabytes (MB).
2. Watch a movie for 2 hours: read 1 GB of sequential data.

The game read and the movie read are sequential; the 10 MB game write is random. The devices:

- Disk: 100 MB/s for sequential reads and writes, 1 MB/s for random reads and writes.
- Flash: 1 GB/s for reads and writes, sequential or random.

What is the total access time for (a) disk only, (b) flash only, and (c) disk with a 4 GB flash cache that starts empty? Take 1 GB = 1000 MB.

**Answer:** (a) 160 s, (b) 12.04 s, (c) 52.04 s. The answer slide lists these three totals against the three configurations.

Disk only. Each round:

- Game read: 2 GB / 100 MB/s = 2000 MB / 100 MB/s = 20 s.
- Game write: 10 MB / 1 MB/s = 10 s (random, so the slow rate applies).
- Movie read: 1 GB / 100 MB/s = 1000 MB / 100 MB/s = 10 s.
- Round total: 20 + 10 + 10 = 40 s.
- Four rounds: 4 x 40 = 160 s.

Flash only. Each round:

- Game read: 2 GB / 1 GB/s = 2 s.
- Game write: 10 MB / 1 GB/s = 10 MB / 1000 MB/s = 0.01 s.
- Movie read: 1 GB / 1 GB/s = 1 s.
- Round total: 2 + 0.01 + 1 = 3.01 s.
- Four rounds: 4 x 3.01 = 12.04 s.

Disk with 4 GB flash. The working set (2 GB game, 10 MB of game data written, 1 GB movie) is about 3 GB and fits in the 4 GB cache.

- Round 1 runs from disk because the cache is empty: 20 + 10 + 10 = 40 s.
- Copying that data into the flash costs one round of flash time: 2 + 0.01 + 1 = 3.01 s.
- Rounds 2 to 4 hit in the flash: 3 x 3.01 = 9.03 s.
- Total: 40 + 3.01 + 9.03 = 52.04 s.

The hybrid is about 4.3 times slower than flash alone (52.04 / 12.04) but about 3 times faster than disk alone (160 / 52.04). Pure flash is the fastest, but holding all the data in flash means buying a lot of it, which probably costs thousands of dollars. The hybrid gets most of the speed at close to the price of a disk. Its cost stays close to that of the plain disk, because 4 GB of flash is cheap. Most of its time goes to the one cold round from disk; after that it behaves like a flash drive.

Note: the source gives the flash write as 10 MB / 1 GB/s = 0.1 s and writes the sums as 2 + 0.1 + 1. The correct value is 0.01 s. Its totals of 12.04 s and 52.04 s and its copy cost of 3.01 s only work with 0.01 s; with 0.1 s they would be 12.4 s, 52.4 s and 3.1 s.

Note: the source says the hybrid comes at "a comparable price to manufacture the former", which would be the pure flash drive. The point being made is that its price is comparable to the pure magnetic disk, so the disk is what is meant.

## Connecting I/O devices: the bus hierarchy

The earlier topics covered what storage devices are. This one covers how they, and other I/O devices, attach to the rest of the computer.

### Standardized I/O buses

I/O devices plug into the system through a standardized I/O bus. The standard lets a hard drive from one vendor work in a computer built by another, lets you replace a drive with one from a different vendor, and lets you move an existing drive to a new computer and read its data without copying it. That interoperability has the same cost as the optical disk format: the bus improves only when a new version of the standard is agreed and adopted. The underlying technology may get better smoothly, but the bus that exposes it gets better in steps, and the steps lag the technology.

### The hierarchy

A system does not use one bus for every device. It uses a hierarchy of buses, each tuned to the devices hanging off it. The lecture figure shows the processor at the top (the table after it spells out each bus name), connected to a fast bus, with slower buses branching off below it through controllers:

```
Processor
  |
Mezzanine bus (PCIe)  ---- Graphics
  |                \
SATA / SCSI         USB hub
controller            |
  |                 USB devices
Storage bus (SATA / SCSI)
  |
Disks
```

| Level | Example | Connects | Speed | How often the standard changes |
|---|---|---|---|---|
| Mezzanine bus | Peripheral Component Interconnect Express (PCIe) | Processor to fast devices such as graphics, and to the controllers of lower buses | Fastest; short connections help | Most often, by implication: it must keep improving speed |
| Storage bus | Serial Advanced Technology Attachment (SATA), Small Computer System Interface (SCSI, said "scuzzy") | Hard drives and other storage | Slower | Less often; the devices are slow, so a faster bus would add little |
| Peripheral bus | USB hub | Slow, cheap, widespread peripherals | Slowest | Rarely; long-stable standards |

The levels are linked through controllers. A SATA controller is itself a PCIe device on the mezzanine bus, and it in turn drives its own SATA bus where the disks sit. The USB hub hangs off the mezzanine bus in the same way. Because each controller translates between two buses, a new PCIe version does not break SATA disks, and a new SATA version does not require a new PCIe. Each standard can move at its own pace.

### Why the split makes sense

The general rule: the closer a bus is to the processor and other high-performance parts (graphics, bus controllers), the more it needs to keep getting faster, because those devices can use the full bandwidth. Devices farther down, or slow by nature, such as storage and USB peripherals, cannot use that much speed anyway. For them, a slower sub-bus ("sub-busing") still delivers acceptable performance, and what they need is a stable, widely adopted standard. Stability is what allows mass production, cheap parts and easy swapping of devices between machines. The trade is deliberate: the top of the hierarchy chases speed, the bottom chases compatibility.

### What comes next

This lesson covered how storage devices work and how they connect to the processor. The next lesson covers how those devices fail and how to avoid the consequences of failure.
