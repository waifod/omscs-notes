# Lesson 17 - Fault Tolerance

## Dependability: specified vs delivered service

This lesson is about fault tolerance. It covers reliability and availability, how a fault in one device can turn into a failure of the whole system, and how to keep a computer doing useful work when some of its parts fail.

### Dependability

Dependability is a property of the delivered service. It is the quality of that service which justifies relying on the system to provide it. A dependable system delivers its service correctly, meaning as expected.

Two terms make "as expected" precise:

| Term | Meaning |
|---|---|
| Specified service | The behavior the service should have: the expected behavior |
| Delivered service | The behavior the service actually has: the observed behavior |

Dependability is then how well the delivered service matches the specified service.

### Systems are built from modules

The lecture diagram (17-001) shows the specified service, the delivered service, and the system's components, also called modules. Each module has its own ideal, specified behavior. A real module departs from that ideal to some degree, and the size of those departures describes how dependable the module is. How a module's departure spreads into the system's delivered service is the subject of the next topic on faults, errors and failures.

"Component" here means a part at the scale of the computer system, such as the processor or the memory. It does not mean a sub-component such as a single transistor.

## Faults, errors and failures

"Deviation from specified behavior" covers three distinct events, which differ in where the deviation shows up. The lecture diagram draws them as three levels: a module, the internal state of the system, and the system as seen from outside.

| Term | Where the deviation is | Definition |
|---|---|---|
| Fault | A module | A module deviates from its specified behavior |
| Error | Inside the system | The actual behavior somewhere within the system differs from the specified behavior |
| Failure | The whole system | The system deviates from its specified behavior |

### The add(5, 3) example

A second diagram walks through one chain from fault to failure, using a programming mistake.

1. **Fault.** An `add()` function returns the right sum for every input except `add(5, 3)`, which returns 7 instead of 8. As long as nobody calls `add(5, 3)`, the fault sits there doing nothing. A fault in this state is called a **latent error**: it is only a matter of time until the right input activates it.
2. **Error.** A program calls `add(5, 3)`, gets 7, and stores it in a variable. The fault is now **activated**, and the wrong value inside the system is an **effective error**, as opposed to the latent one.
3. **Failure.** The program uses that value to schedule a meeting, which lands at 7 AM instead of 8 AM. The user sees the system misbehave, so this is a failure.

### Each step is necessary but not sufficient

- Every error starts from a fault, but not every fault becomes an error. The fault must be activated first; an `add()` that is never called with 5 and 3 produces no error.
- Every failure starts from an error, but not every error becomes a failure. Two ways the chain stops at the error:
  - The wrong 7 is stored but never used for scheduling or anything else visible.
  - The value is only tested, as in `if (add(5, 3) > 0)`. The fault is activated and 7 is computed, which is an error, but 7 > 0 and 8 > 0 give the same branch, so the system's behavior is unchanged and there is no failure.

Note: one source writes this test as `if(add(5, 3))>0)`, which has an extra closing parenthesis and does not parse; the intended code is `if (add(5, 3) > 0)`.

### Quiz: a laptop falls down

The quiz slide lists six events, and the pavement is the system under study:

1. The laptop falls out of my bag.
2. It hits the pavement.
3. The pavement develops a crack.
4. The crack expands during winter.
5. The pavement breaks.
6. The pavement must be replaced.

**Quiz:** With the pavement as the system, which step is the fault, which is the first error, and which is the failure?

**Answer:** Fault = 2, first error = 3, failure = 5. Work backward: the failure is the first point where the pavement stops doing its job, the first error is the first change in its internal state, and the fault is the event that caused that change. The impact in step 2 is where something deviates from what the pavement is specified to handle; step 1 happens to the laptop and the bag, not to the pavement, so it is outside the system. The crack in step 3 is the first deviation in the pavement's internal state, and step 4 is the same error growing. The pavement only stops doing its job, carrying traffic, when it breaks in step 5. Step 6 is the repair, which belongs to the next topic's mean time to repair rather than to this chain.

## Reliability, MTTF, MTTR and availability

Dependability describes how well delivered service matches specified service, but it is not a number. Reliability and availability are the measurable properties built on top of it.

### Two service states

To measure anything, treat the system as being in exactly one of two states at any moment:

| State | Meaning |
|---|---|
| Service accomplishment | The normal state: the system delivers the specified service |
| Service interruption | The service is not being delivered |

The lecture figure draws these as two boxes. A failure moves the system from accomplishment to interruption; a repair (restoration) moves it back.

### Reliability and MTTF

Reliability measures continuous service accomplishment: how long the system stays in the accomplishment state before an interruption. Its usual metric is the mean time to failure (MTTF), the average length of an accomplishment period.

Example: system A runs for one year, is down for one year, and repeats. System B runs for one month, is down for one month, and repeats. Both are in service accomplishment half the time, so both have 50% availability. System A has MTTF = 1 year and system B has MTTF = 1 month, so A is far more reliable. Availability is the fraction of time in service; reliability is how long each stretch of service lasts before an interruption.

### Availability and MTTR

Availability is the fraction of total time the system spends in service accomplishment. Reliability alone cannot give this, because it says nothing about how long an interruption lasts. That needs the mean time to repair (MTTR), the average time to get from interruption back to accomplishment.

```
availability = MTTF / (MTTF + MTTR)
```

One cycle is MTTF of useful time followed by MTTR of downtime, so the ratio is useful time over cycle time. It follows that a system can have poor reliability and good availability if it fails often but recovers almost instantly.

### Worked example: a hard disk

The quiz figure is a timeline for one hard disk:

| Period | Duration | What happens |
|---|---|---|
| Works | 12 months | then the motor fails (cannot spin) |
| Repair | 1 month | motor replaced |
| Works | 4 months | then the heads stick |
| Repair | 2 months | diagnose and unstick the heads |
| Works | 14 months | then a head breaks |
| Repair | 3 months | the fix would take 3 months, so the disk is thrown away and a new one bought |

**Quiz:** What are the MTTF, the MTTR and the availability of this system?

**Answer:** MTTF = 10 months, MTTR = 2 months, availability = 83.33%. The steps:

1. Total working time is 12 + 4 + 14 = 30 months over 3 failures, so MTTF = 30 / 3 = 10 months per failure.
2. Total repair time is 1 + 2 + 3 = 6 months over 3 repairs, so MTTR = 6 / 3 = 2 months per repair.
3. Availability = 10 / (10 + 2) = 10 / 12 = 0.8333.
4. Check with totals instead of means: (3 × 10) / (3 × 10 + 3 × 2) = 30 / 36 = 0.8333. The means and the totals give the same ratio because both totals are 3 times their mean, and the 3 cancels.

The third repair is counted like the other two: the quiz has three working periods and three repair periods of 1, 2 and 3 months, so 3 failures and 3 repairs. Using only the first two repairs would give a different ratio (30 / (30 + 3) = 0.909 on totals, or 10 / 11.5 = 0.8696 with MTTR = 1.5, which averages over different counts than the formula assumes) and is not what the quiz intends.

## Kinds of faults by cause and duration

Faults can be sorted two ways: by what caused them and by how long they last. The lesson's diagram shows these as two independent lists, so every fault gets one label from each.

| By cause | By duration |
|---|---|
| hardware | permanent |
| design | intermittent |
| operation | transient |
| environmental | |

### By cause

- **Hardware fault**: the hardware does not do what it was designed to do. The design is fine; the physical part is not.
- **Design fault**: the design itself is wrong. This covers software bugs and hardware design mistakes. The standard example is the floating-point divide (FDIV) bug in the original Intel Pentium, where the divider was built to the design and the design gave wrong quotients for some inputs.
- **Operation fault**: a mistake by an operator or a user.
- **Environmental fault**: something outside the system, such as fire, a power failure or sabotage.

All of these are faults, but none has to become a failure. The fault, error and failure chain from the earlier topic on faults, errors and failures still applies:

- The FDIV bug causes a failure only when a program actually divides one of the affected operand pairs.
- An operator who shuts down a system nobody is using has made an operation fault without interrupting any service.
- A backup battery or generator can cover a power failure, so the environmental fault never reaches the system's behavior.

### By duration

- **Permanent**: once the fault appears, it is never corrected. The sources give two versions of the same example: opening a processor to look inside in a way that cannot be undone, which in one telling leaves it in four pieces.
- **Intermittent**: the fault lasts for a while, goes away, and comes back. An overclocked system that crashes, works again after a reboot, and later crashes again behaves this way.
- **Transient**: the fault happens, then goes away and does not come back. An alpha particle striking a chip can flip some state; the system recovers, for example after a reboot, and the fault does not recur.

The two sources describe transient faults a little differently. One says the system "fixes itself eventually"; the other gives a reboot as the fix. Both agree on the defining property: the fault does not persist and does not repeat.

### Quiz: the wet phone

**Quiz:** A phone gets wet. When the owner tries to use it, it heats up, and then it explodes. The phone was supposed to refuse to operate while wet. Classify (a) the phone getting wet and (b) the phone heating up, each by duration and by cause.

**Answer:**

| Event | By duration | By cause |
|---|---|---|
| (a) phone gets wet | transient | environmental |
| (b) phone heats up | permanent | design |

Getting wet comes from outside the system, so it is environmental, and it is transient because the phone eventually dries. Heating up is a design fault: the phone was meant to block operation when wet and its design failed to. Design faults are typically permanent, since every phone built to that design carries the flaw until the design changes.

Two details are easy to mix up. The explosion itself would be a permanent fault, but the wetting on its own is only transient. The design fault also sat latent for the phone's whole life before this event: it did no harm until the wet condition activated it. This is the latent-error idea again, a fault that exists without producing an error until the right input or condition arrives.

## Fault avoidance, fault tolerance, faster repair, and tolerance techniques

### Three ways to improve reliability and availability

The lecture diagram for this part lists three approaches side by side. They act at different points in the chain from fault to failure.

| Approach | What it does | Example | Improves |
|---|---|---|---|
| Fault avoidance | Stops faults from happening at all | A "no coffee in the server room" rule, so nobody spills a drink on a machine | Reliability and availability |
| Fault tolerance | Lets faults happen but stops them from turning into failures | Redundancy, such as an error-correcting code (ECC) that checks memory data on each read | Reliability and availability |
| Faster repair | Lowers the MTTR | A spare hard disk kept in a drawer, ready to swap in | Availability only |

The last row needs a short explanation. Reliability is measured by the MTTF, and a spare disk in a drawer does not make the original disk last any longer. The failure still happens on schedule. What changes is how long the system stays down afterwards. Availability is MTTF / (MTTF + MTTR), so a smaller MTTR raises it while MTTF stays where it was.

The rest of the lesson deals with fault tolerance, mostly for memory and storage.

### Fault tolerance techniques

A second diagram shows three techniques. Each one either detects errors, recovers from them, or does both, and the distinction matters because a technique that does only one has to be paired with another that does the other.

**Checkpointing (recovery).** The system saves its state at regular intervals while it is working correctly. When an error is detected, it restores the last saved state and continues from there. This suits systems that see many transient and intermittent faults: a transient fault does not recur after the restore, and an intermittent one can be handled by restoring again each time it shows up. There are two caveats:

- Saving and restoring must be quick. If recovery takes too long, users see it as a service interruption, and the point of tolerating the fault is lost. "Too long" is judged against what the service can afford to be down for. For example, if the service promises an answer to every web query within one second and recovery finishes inside that second, no service interruption happens at all.
- Checkpointing only recovers. It cannot tell that something went wrong, so it needs a separate detection technique, such as two-way redundancy.

**Two-way redundancy (detection).** Two modules do the same work and their results are compared. If they disagree, the system rolls back. This only detects the error. A mismatch says that one of the two is wrong, not which one, so a recovery technique such as checkpointing has to supply the rollback point.

**Three-way redundancy (detection and recovery).** Three or more modules do the same work and vote, and the majority result is used. A fault in one module is outvoted, so it never becomes an error at the system level. This technique handles both detection and recovery on its own. With three modules it tolerates any fault confined to one module, and this holds for any behavior of that module, even a module built to be malicious, since the other two outvote it. It is not guaranteed to survive faults in two modules at once; more modules tolerate more, as the next topic shows. The cost is at least three times the hardware of an unprotected system, plus the voter.

| Technique | Detects | Recovers | Main cost or limit |
|---|---|---|---|
| Checkpointing | No | Yes | Must be fast; needs a detector |
| Two-way redundancy | Yes | No | 2x work; needs a recovery method |
| Three-way redundancy | Yes | Yes | 3x hardware plus voter; with 3 modules, tolerates one faulty module |

The general form, N modules with voting, and what each value of N buys, is the next topic.

## N-module redundancy and voting

N-module redundancy generalizes the two-way and three-way schemes from the previous topic: N identical modules do the same work, and their results go to a comparator or voter that decides what the system outputs. The lecture diagram (slide 17-014) shows N-module redundancy with a voter; the text covers the cases N = 2, N = 3 and N = 5. What each case guarantees depends on how many modules can disagree before the vote stops meaning anything.

| N | Name | Guarantee | Limit |
|---|---|---|---|
| 2 | dual-module redundancy (DMR) | detects one faulty module | cannot tell which module is right, so it cannot correct |
| 3 | triple-module redundancy (TMR) | corrects one faulty module | two faulty modules can outvote the good one |
| 5 | (space shuttle example) | corrects up to two faulty modules | three faulty modules leave no correct majority |

### Dual-module redundancy

With two modules, a mismatch says something went wrong but not which result to trust. DMR therefore detects; recovery needs something else, such as rolling back to a checkpoint. The guarantee counts faulty modules, not faults: any number of faults inside the same module still produce one mismatch and are detected. If both modules are faulty, the comparison still catches faults that affect different results, and misses them only when both modules produce the same wrong answer for the same result.

### Triple-module redundancy

With three modules, the two that agree outvote the third. TMR corrects one faulty module, and with it every fault inside that module, however many there are. It can sometimes survive two faulty modules, but only if their faults do not corrupt the same result. If module A is wrong on one computation and module B on another, each vote still has two correct inputs. If both are wrong on the same computation, the vote can go to the wrong answer. Correction is guaranteed only for one faulty module.

### N = 5: the space shuttle

The space shuttle ran five computers on the same tasks and voted on the results. The response depended on how many results were wrong in a vote:

1. One wrong result: four correct results win, and operation continues normally. A mission is expensive, so one failed computer must not end it.
2. Two wrong results: the three correct results still win, so there is no failure yet. The mission is aborted anyway. With three good computers left, there is still time to land safely.
3. Three wrong results: the correct results no longer form a majority, so the vote can return a wrong answer or none, and the failure can be catastrophic.

The abort at two wrong results is the point of the design. Two faulty computers leave a margin of exactly one; the crew abandons the mission while the vote still produces correct answers, so the third case should never happen in flight. This is a reasonable thing to want from a spacecraft.

### Quiz: three computers on one desk

The quiz slide (17-016A) shows three identical computers placed side by side on one desk, running the same computation and taking the result that at least two agree on.

**Quiz:** You want fault tolerance for one computer, so you buy two more identical computers, put all three on the same desk, run every computation on all three, and keep the result that two or more agree on. Which single events does this tolerate? (Select all that apply.)

- An alpha particle strikes a processor
- The building collapses
- An earthquake
- A mistake in the processor design

**Answer:** Only the alpha particle strike. It flips state in one processor, the other two still agree, and they outvote it. The other three events hit all three computers at once. A collapse or an earthquake damages everything on the desk, and a design mistake is present in every copy of the same processor, so all three can return the same wrong answer and the vote confirms it.

Voting assumes the copies fail independently. Events that hit every copy together (common-mode faults) defeat it, however many copies there are. Placing the computers in different locations handles the building collapse and the earthquake. The design mistake needs more: the three computers must use different processor designs, so that a single design mistake affects only one of them and the other two still agree. Three copies of the same design carry the same bug and agree with each other.

## Parity, ECC/SECDED and Reed-Solomon for memory and storage

### Why not just replicate

DMR and TMR would work for memory and storage, but they are overkill there. Keeping two or three full copies of every stored bit is expensive, and storage has cheaper options. Replication is better spent on the hardware that does the computation, which the cheaper techniques below cannot protect.

### Error detection and correction codes

The main tool for memory and storage is the error detection and correction code. The idea is to store the data bits together with a small amount of extra information computed from them. When bits flip, up to the number the code is built for, the extra information no longer agrees with the data, which detects the error and, for stronger codes, says which bits to fix. This avoids storing all of the data twice or more just to catch a single error.

The lecture slide for this part (17-017) summarizes four techniques: parity; ECC, such as single error correction, double error detection (SECDED); Reed-Solomon; and redundant array of independent disks (RAID). The table below, in rough order of strength, is a summary of the text that follows, not a copy of the slide:

| Technique | Detects | Corrects |
|---|---|---|
| Parity | any single bit flip | nothing |
| ECC, e.g. SECDED | any 1 or 2 bit flips | any 1 bit flip |
| Reed-Solomon | multiple bit errors, including streaks | multiple bit errors, including streaks |
| RAID | relies on each disk's codes to find the bad disk | the lost data from a bad sector or a failed disk |

### Parity

A parity bit is one extra bit equal to the exclusive OR (XOR) of all the data bits. If any single bit flips, including the parity bit itself, recomputing the XOR of the data no longer matches the stored parity, and the error is detected. Parity cannot say which bit flipped, so it cannot correct anything.

A small example: data bits 1011 have parity 1 XOR 0 XOR 1 XOR 1 = 1. If the second bit flips, the data reads 1111, whose XOR is 0, which does not match the stored 1. If two bits flip, say to 0111, the XOR is 1 again and the error goes unnoticed. Parity catches any odd number of flips and misses any even number.

### ECC and SECDED

An ECC adds enough check bits to locate a flipped bit, not just notice it. The common one is SECDED. It behaves in one of two ways:

- one bit flipped: the code detects it, identifies the bit, and fixes it;
- two bits flipped: the code detects that something is wrong but cannot fix either bit.

With one flipped bit in a protected module the system keeps going and nobody notices. With two, the system is told about the error but cannot continue normally, because the data cannot be corrected.

Dynamic random access memory (DRAM) modules sold as "ECC DRAM" use such a code on every stored word, so single-bit flips are corrected silently during reads.

### Reed-Solomon

Hard disks use stronger codes such as Reed-Solomon, which detect and correct multiple bit errors. Disks need this because their errors tend to come in streaks: a magnetic head that oscillates, or another read anomaly, corrupts a run of adjacent bits rather than one isolated bit. Reed-Solomon codes are designed for exactly that burst pattern.

### Beyond codes: RAID

Codes handle flipped bits inside a sector. They cannot recover a whole sector that becomes unreadable or an entire disk that dies. For that, hard disks are grouped into a RAID, which the rest of the lesson covers starting with the RAID goals topic.

## RAID goals

A RAID is a set of several physical disks that the rest of the system sees as one disk. Depending on how the data is laid out, that one logical disk can be larger than a single disk, more reliable than a single disk, or both.

The lecture slide for this part shows exactly that picture: a group of disks drawn together and presented as a single, bigger and/or sturdier disk.

### Error codes still matter

RAID does not replace the per-disk error codes from the previous topic. Each disk keeps checking its own sectors with those codes. The practical consequence is that when something goes wrong, the array knows which disk holds the bad data. This matters later: a mirror or a parity scheme only has to repair data, because locating the error is already done by the disk itself.

### What an ideal RAID delivers

An ideal RAID has two properties:

| Goal | Meaning |
|---|---|
| Better performance | More throughput than one disk, for example by reading several disks in parallel |
| Normal service despite faults | Reads and writes keep working when a disk has a bad sector, or when an entire disk fails |

The second goal covers events that per-disk error codes cannot handle. A code can fix a few flipped bits; it cannot recover a sector that is unreadable, much less a disk that has stopped working. RAID handles those cases by storing redundant information on other disks, either a full copy or parity.

### Not every level does both

The techniques are numbered RAID 0, RAID 1, RAID 4, RAID 5, RAID 6 and so on, and the rest of the lesson goes through them in turn. The numbers are names, not a ranking. Some levels improve only performance, some improve only reliability, and some improve both. RAID 0, the next topic, is the first example of the trade: it buys throughput and gives up reliability.

**Self-check (not from the lecture):** A disk's built-in error-correcting code already detects and corrects bit errors. Which of these does RAID add on top? (a) Detecting which disk has an error; (b) Continuing to serve reads and writes after a whole disk fails; (c) Correcting a single flipped bit in a sector.

**Answer:** (b). Locating the faulty disk (a) and fixing a single flipped bit (c) are already done by each disk's own error code. Surviving the loss of a whole disk is beyond any per-disk code, and is one of the two RAID goals.

## RAID 0 striping, reliability and quiz

RAID 0 is the RAID level that improves performance and gives up reliability to get it. It has no redundancy at all, which makes the "R" in its name aspirational.

### Striping for performance

Picture one disk whose tracks are numbered 0, 1, 2, and so on. When the head sits over track 0 it cannot read track 1 at the same moment, and it is far from the other tracks. Consecutive tracks are therefore read one after another, and that serial access caps how fast the disk can deliver data.

RAID 0 replaces the single disk with two disks that together look like one. It alternates the tracks between them: track 0 goes to disk 0, track 1 to disk 1, track 2 back to disk 0, and so on. The interleaved units are called stripes. The figure compares the two layouts:

| Logical track | One disk | RAID 0, disk 0 | RAID 0, disk 1 |
|---|---|---|---|
| 0 | track 0 | stripe 0 | |
| 1 | track 1 | | stripe 1 |
| 2 | track 2 | stripe 2 | |
| 3 | track 3 | | stripe 3 |

Because consecutive stripes sit on different disks, they can be read in parallel. Two effects follow:

- Throughput roughly doubles on average. The buses and controllers are faster than the disks, so they do not become the new bottleneck. The doubling needs the requested stripes to be spread over both disks. If every requested stripe happens to sit on the same disk, the array delivers only one disk's throughput. On average the requests are spread well enough to get close to 2x.
- Latency drops, because requests spend less time queued behind each other.

### Reliability

The cost is that RAID 0 is less reliable than the single disk it imitates. Losing any one disk loses data, since each disk holds stripes that are stored nowhere else.

Let f be the failure rate of one disk: failures per disk per unit time (for example, failures per disk per second), assumed constant over time. For one disk, the MTTF is

```
MTTF_1 = 1 / f
```

For disks, MTTF is also called the mean time to data loss (MTTDL), the expected time until some data is lost. For a single disk the two are the same: MTTDL_1 = MTTF_1.

With N disks in RAID 0, any of the N failing counts as a failure of the array, so the failure rates add:

```
f_N = N × f_1
MTTF_N = MTTDL_N = 1 / f_N = MTTF_1 / N
```

The reason is counting. If one disk has a failure rate of one millionth per second, its MTTF is 1 million seconds, and a million working disks lose about one disk per second. Half a million lose about half a disk per second. So N working disks fail N times as often as one.

For two disks, MTTF_2 = MTTF_1 / 2. A single disk typically has MTTF_1 of 10 to 100 years, so a two-disk array lands at 5 to 50 years. At the low end that is not comfortable. Disks are typically used for 5 or 6 years, and a two-disk array of 10-year disks has an MTTF of 5 years, so with two, three or four disks in RAID 0 the array can be expected to fail at least once before it is retired. The MTTF keeps shrinking as disks are added.

Note: one source gives the two-disk range as "5 to 10 years"; halving 10 to 100 years gives 5 to 50 years.

### Quiz

A RAID 0 array has four disks. Each disk has 200 GB of capacity, 10 MB/s of throughput and MTTF_1 = 100,000 hours.

**Quiz:** What is the total storage of the array?

**Answer:** 800 GB. Striping stores no redundant data, so capacity is the sum: 4 × 200 GB = 800 GB.

**Quiz:** What is the total data throughput?

**Answer:** 40 MB/s. All four disks transfer in parallel: 4 × 10 MB/s = 40 MB/s.

**Quiz:** What is MTTF_4?

**Answer:** 25,000 hours. MTTF_4 = MTTF_1 / 4 = 100,000 / 4 = 25,000 hours. In years, using 8,760 hours per year: 100,000 / 8,760 = 11.4 years for one disk, and 25,000 / 8,760 = 2.9 years for the array. Four times the speed, one quarter of the life.

Compared with a planned service life of 5 to 6 years, one disk (11.4 years on average) will usually outlast it, but the four-disk array (2.9 years on average) will usually fail first. With that MTTF, four disks in RAID 0 should not have been used.

Note: one source rounds the single-disk figure to "approximately 12 years"; 11.4 years is closer to 11. Its array figure of about 3 years (2.9) is fine.

## RAID 1 mirroring, reliability with and without replacement, and quiz

### Mirroring

RAID 1 improves reliability by mirroring: both disks hold the same data. The figure shows two disks side by side with identical contents.

| Operation | What happens | Throughput versus one disk |
|---|---|---|
| Write | The data goes to each disk; the two writes happen at the same time | 1x |
| Read | Each read uses one disk, so reads (several independent ones, or the two halves of one large read) can be split between the two disks | 2x |

Unlike RAID 0, there is no unlucky access pattern. Every block is on both disks, so reads can always be split evenly and the 2x holds.

The array tolerates any fault confined to one disk. A bad sector on one disk is read from the other; if one disk dies entirely, the other carries on alone.

This seems to contradict the earlier point about dual-module redundancy, where two copies can detect a mismatch but cannot tell which copy is right. RAID 1 escapes the problem because each disk sector carries its own ECC. The ECC flags which disk's copy is bad, so the controller uses the other copy. Two copies plus a way to tell which one is lying is enough to correct.

### Reliability without replacement

As in RAID 0, f is the constant failure rate of one disk, MTTF_1 = 1/f and MTTDL_1 = MTTF_1.

With two disks the combined failure rate is f_2 = 2 × f_1, so the first failure arrives, on average, at MTTF_1/2. In RAID 0 that would be the moment data is lost. In RAID 1 it is not: the surviving disk still has a full copy. Because the failure rate is constant, the survivor's expected remaining life does not depend on how long it has already run, so it lasts another MTTF_1 on average. The timeline figure shows these two segments end to end:

```
MTTDL_RAID1,2 = MTTF_1/2 + MTTF_1 = 1.5 × MTTF_1
```

Note: one source writes this formula as MTTFF_1/2 + MTTF_1; MTTFF_1 is a typo for MTTF_1.

This is the worst case: the failed disk is never replaced. Capacity is that of one disk, since both disks store the same data. The only gain is the longer MTTDL.

### Reliability with replacement

In practice the failed disk is replaced, with repair starting as soon as it fails. The second timeline figure shows the cycle:

1. Both disks run for MTTF_1/2 on average, until one fails.
2. The survivor runs alone for MTTR_1, the time to replace and rebuild the failed disk.
3. Both disks run again for another MTTF_1/2, and the cycle repeats.

Data is lost only if the survivor also fails during a repair window. An exact answer needs the full failure and repair distributions. If repair is fast relative to failure (MTTR_1 ≪ MTTF_1: hours or days against years), the probability that the survivor fails during one repair window is about MTTR_1/MTTF_1. The reciprocal, MTTF_1/MTTR_1, is the expected number of failure-and-repair cycles before one goes wrong. Each cycle lasts about MTTF_1/2, so:

```
MTTDL_RAID1,2 = (MTTF_1 / 2) × (MTTF_1 / MTTR_1)
```

Since MTTF_1/MTTR_1 is far larger than 2, this MTTDL is far larger than MTTDL_1. Replacement turns a 1.5x improvement into a factor of (MTTF_1/MTTR_1)/2; for the quiz numbers below that is about 2,000x.

### Quiz

The quiz slide shows the questions with their answers. A RAID 1 array has two disks. Each disk holds 200 GB, delivers 10 MB/s, and has MTTF_1 = 100,000 hours. A failed disk is replaced within 24 hours, so MTTR_1 = 24 hours.

**Quiz:** What is the total storage?

**Answer:** 200 GB. Both disks hold the same data, so the array stores one disk's worth.

**Quiz:** What is the total throughput if half the operations are reads and half are writes?

**Answer:** 13.33 MB/s. Reads run at 2 × 10 = 20 MB/s; writes run at 1 × 10 = 10 MB/s. Take one read and one write of X MB each. The read, split across both disks, takes X/20 seconds and the write takes X/10 = 2X/20 seconds, so writes occupy 2/3 of the time and reads 1/3. Weighting by time:

```
(1/3) × 20 + (2/3) × 10 = 6.67 + 6.67 = 13.33 MB/s
```

Equivalently, 2X MB move in 3X/20 seconds, which is 40/3 = 13.33 MB/s. The plain average (1/2) × 20 + (1/2) × 10 = 15 MB/s is wrong: equal operation counts do not mean equal time, and the slower writes take up more of it.

**Quiz:** What is the array's mean time to data loss?

**Answer:** About 208,333,333 hours. Using the with-replacement formula:

```
MTTF_1 / 2      = 100,000 / 2  = 50,000 hours
MTTF_1 / MTTR_1 = 100,000 / 24 = 4,166.667
MTTDL_RAID1,2   = 50,000 × 4,166.667 = 208,333,333 hours
```

Dividing by 8,760 hours per year gives about 23,800 years, roughly 24,000, against about 11.4 years (100,000 / 8,760) for one disk.

Note: the quiz labels this result MTTF_RAID1,2, but it is computed with the MTTDL formula above; MTTDL is the right name, since the array as a whole only "fails" when data is lost. The quiz also describes 4,166.667 as the number of repairs "of the second disk while the first disk is still in operation". That reverses the roles: it counts repairs of whichever disk failed while the survivor keeps running.

## RAID 4 block-interleaved parity: layout, performance, reliability, writes

The course skips RAID 3, which is rarely used. RAID 4 is not common today either, but it is the basis for RAID 5.

### Layout

RAID 4 uses N disks. N - 1 of them hold data, striped across the disks as in RAID 0. The remaining disk, the parity disk, holds parity blocks. Each parity block is the XOR (written ⊕) of the corresponding stripes on all the data disks. This scheme is called block-interleaved parity.

A four-disk example:

| Disk 0 | Disk 1 | Disk 2 | Disk 3 (parity) |
|---|---|---|---|
| Stripe 0 | Stripe 1 | Stripe 2 | Parity 0,1,2 = S0 ⊕ S1 ⊕ S2 |
| Stripe 3 | Stripe 4 | Stripe 5 | Parity 3,4,5 = S3 ⊕ S4 ⊕ S5 |

If any one disk fails, its contents are rebuilt by XOR-ing the corresponding blocks of all the surviving disks, parity included. Each disk's own error-detecting codes say which disk is bad, so one parity block is enough to reconstruct it.

This tolerates one disk failure without the 2x storage cost of mirroring. In the four-disk example only a quarter of the capacity goes to parity; three disks' worth holds data. RAID 4 is a generalization of mirroring: with two disks, one data disk and one parity disk, the parity block equals the data block, which is RAID 1.

### Performance

- Read throughput averages that of N - 1 disks, since reads spread over all the data disks. A read touches only the one data disk that holds the block; the parity disk is read only to reconstruct data after a failed read.
- Write throughput is 1/2 that of a single disk. Data writes spread over the data disks, but every write also needs two accesses on the one parity disk, so that disk caps the array at half a disk's write rate. The subsection on updating parity on a write, below, shows why each write needs those two accesses.

### Reliability

As with RAID 1, the analysis starts with all N disks working. The first of N disks fails after MTTF_1/N on average, where MTTF_1 is the MTTF of one disk. What happens next depends on repair. As in RAID 1, the array-level figure below is really a mean time to data loss; the sources call it MTTF for RAID 4 and RAID 5, and these notes keep their label.

No repair. The array runs on N - 1 disks, and the next failure loses data after another MTTF_1/(N - 1):

```
MTTF = MTTF_1/N + MTTF_1/(N - 1)
```

For N = 5 this is MTTF_1 × (0.20 + 0.25) = 0.45 MTTF_1. For any N of 3 or more the array is less reliable than one disk; N = 2 gives 1.5 MTTF_1, which is the RAID 1 result. RAID 4 without planned repairs is a bad idea.

With repair. The failed disk is replaced within MTTR_1, the MTTR of one disk. Data is lost only if one of the other N - 1 disks fails during that window. Those disks fail at a combined mean interval of MTTF_1/(N - 1), so the probability is MTTR_1 / (MTTF_1/(N - 1)), assuming MTTR_1 ≪ MTTF_1. The expected number of first failures before one of them turns fatal is the reciprocal, so:

```
MTTF = (MTTF_1/N) × (MTTF_1/(N - 1)) / MTTR_1 = MTTF_1^2 / (N × (N - 1) × MTTR_1)
```

Because MTTR_1 is much smaller than MTTF_1, the factor MTTF_1/MTTR_1 makes this far larger than MTTF_1. The RAID 4 quiz that follows works through numbers.

Note: one source calls MTTF_1/(N - 1) "the chance of another failing during repair". That quantity is a time, not a probability; the probability is MTTR_1/(MTTF_1/(N - 1)). Both sources reach the same final formula.

### Updating parity on a write

Take a five-disk RAID 4 (four data disks D0 to D3, one parity disk P) and a write to D0. Two ways to compute the new parity:

| Approach | Reads | Writes | Grows with disk count |
|---|---|---|---|
| 1: read D1, D2, D3; new parity = new D0 ⊕ D1 ⊕ D2 ⊕ D3 | 3 | 2 (new D0, new P) | yes, reads = data disks - 1 |
| 2: read old D0 and old P; new parity = old P ⊕ old D0 ⊕ new D0 | 2 | 2 (new D0, new P) | no, always 2 + 2 |

The read of old D0 is needed only if the old value is not already known.

Approach 2 works because old D0 ⊕ new D0 marks exactly the bits the write flips. XOR-ing that mask into the old parity flips the same bits in the parity. A 4-bit example: old D0 = 1010, new D0 = 1100, old P = 0110. The mask is 1010 ⊕ 1100 = 0110. New P = 0110 ⊕ 0110 = 0000. Approach 1 agrees: D1 ⊕ D2 ⊕ D3 = old P ⊕ old D0 = 1100, and 1100 ⊕ new D0 = 0000.

Note: the lecture says approach 1 costs "three reads and a write", counting only the parity write. The new data also has to be written in both approaches, so the full count is 3 reads and 2 writes against 2 reads and 2 writes.

Approach 2 is the one used, but it still puts a read and a write on the parity disk for every write in the array, whichever data disk is targeted. The parity disk is the write bottleneck. RAID 5 removes it by spreading parity over all disks.

## RAID 4 quiz: capacity, throughput, MTTF

The quiz applies the RAID 4 formulas to a concrete array. The slide lists the three questions with their answers; the working is below.

Setup: five disks, so four data disks and one parity disk. Each disk has:

| Property | Value |
|---|---|
| Capacity | 200 GB |
| Throughput | 10 MB/s |
| MTTF_1 | 100,000 h |
| MTTR_1 (failed disk replaced after) | 24 h |

Note: the quiz text says "for this RAID 5 array". The array is RAID 4, and every answer below uses the RAID 4 formulas.

### Total storage

**Quiz:** What is the total usable storage of the array?

**Answer:** 800 GB. Only the four data disks hold data: 4 × 200 GB = 800 GB. The parity disk's 200 GB holds parity and does not count.

### Throughput with 50% reads and 50% writes

**Quiz:** If half the operations are reads and half are writes, what is the total data throughput?

**Answer:** 8.89 MB/s.

The two rates come from the RAID 4 performance analysis:

- Reads spread over the four data disks: 4 × 10 = 40 MB/s.
- Every write must read and then write the parity disk, so writes run at half of one disk: 10 / 2 = 5 MB/s.

Equal amounts of reading and writing do not take equal time. Move D megabytes each way:

1. Read time: D / 40.
2. Write time: D / 5 = 8D / 40.
3. Total time: D/40 + 8D/40 = 9D/40.
4. Fraction of time spent reading: (D/40) / (9D/40) = 1/9. Writing: 8/9.
5. Throughput: (1/9)(40) + (8/9)(5) = 4.44 + 4.44 = 8.89 MB/s. Equivalently, 2D / (9D/40) = 80/9 = 8.89 MB/s.

The tempting answer, the plain average (1/2)(40) + (1/2)(5) = 22.5 MB/s, is wrong. It weights the rates by operation count, but throughput has to be weighted by time, and the slow writes occupy eight ninths of it. The parity disk sets the pace.

### MTTF of the array

**Quiz:** What is the MTTF of the array, with failed disks replaced after 24 hours?

**Answer:** about 20,833,333 h. Use the with-repair formula from the RAID 4 reliability analysis:

```
MTTF = MTTF_1^2 / (N × (N - 1) × MTTR_1)
     = (100,000 × 100,000) / (5 × 4 × 24)
     = 10,000,000,000 / 480
     = 20,833,333 h
```

The formula splits into two factors with a meaning each:

- First failure: all five disks run until one fails, MTTF_1 / N = 100,000 / 5 = 20,000 h.
- Second factor: the four survivors fail at a combined rate giving 100,000 / 4 = 25,000 h between failures. Divided by the 24 h repair window, that is 25,000 / 24 = 1,041.67. It is the expected number of first failures, each repaired, before a second disk fails inside a repair window and data is lost.
- Product: 20,000 × 1,041.67 = 20,833,333 h.

Note: the source writes the product as (20,000 h) × (416.667) and calls 416.667 the number of repair attempts on the remaining four disks. That does not multiply out: 20,000 × 416.667 = 8,333,340 h. The second factor is 100,000 / (4 × 24) = 1,041.67, and the repair-attempt reading applies to that number.

### Putting the number in context

20,833,333 h is about 2,400 years (20,833,333 / 8,760 h per year ≈ 2,378). One disk's 100,000 h is about 11 years. Parity plus prompt repair improves reliability by roughly a factor of 200.

Against two-disk RAID 1 mirroring with the same disks and repair time, RAID 4 is 10 times worse: RAID 1 gives 100,000² / (2 × 24) = 208,333,333 h. In exchange, RAID 4 gives up one fifth of raw capacity to parity, where RAID 1 gives up one half. Ten times less reliable than a number measured in millennia is still far more reliable than one disk, and it keeps four fifths of raw capacity for data.

## DRAM parity layout quiz

Before moving on to RAID 5, the lesson takes a short detour to ask where parity bits should physically live. The setting is DRAM used with parity to detect bit flips.

### Setup

The unprotected memory is built from eight 1-bit arrays (teal in the figure). Each array holds 1024 × 1024 bits. All eight share the same row and column address, and each array supplies one bit of every 8-bit value read or written. The figure shows the two ways to add protection:

| Option | What is added | Shape |
|---|---|---|
| A (green in the figure) | Two extra 1-bit arrays, each 1024 × 1024 | 10 identical arrays side by side |
| B (blue in the figure) | Extra parity bits inside each of the eight existing arrays, with protection done per row | 8 wider arrays |

The goal in both cases is one parity bit for every 4 data bits.

### Counting the bits

Both options add the same total storage, which is what makes the question about layout rather than cost.

- Data: 8 arrays × 1024 × 1024 bits = 8,388,608 bits (8M bits).
- One parity bit per 4 data bits: 8M / 4 = 2M bits of parity.
- Option A: 2 arrays × 1024 × 1024 = 2,097,152 bits = 2M bits.
- Option B: the same 2M bits spread over 8 arrays is 2M / 8 = 262,144 bits (256K bits) per array. Each array has 1024 rows, so that is 256K / 1024 = 256 extra bits per row. A 1024-bit row with 256 parity bits gets one parity bit per 4 bits of that row.

Note: the source says each array gains "256 bits (log2(256) = 8)". The 256 is per row, not per array; per array it is 256K bits. The log2 aside does not correspond to anything in the calculation.

### Quiz

**Quiz:** To add one parity bit per 4 data bits to this eight-array DRAM, which is better? (a) Add two extra 1-bit arrays. (b) Keep the eight arrays and add parity bits to each one, protecting each row on its own.

**Answer:** (a). Both add 2M bits, so storage cost is not the tiebreaker. Option (a) wins on design and on fault coverage:

1. **One array design for both products.** With separate parity arrays, the data array is the same part whether the memory is protected or not. A protected memory is the unprotected one plus two more of the same arrays. Option (b) forces a wider, protected-only array design, so the choice of protection is baked into every chip.
2. **Whole-array failures stay visible.** In option (a), each parity bit covers bits taken from four different data arrays: bits 0 to 3 of a word go to the first parity array and bits 4 to 7 to the second. Now suppose one data array fails as a unit, for example its row decoder selects the wrong row, or the array returns zeros for a whole row. With option (b), the wrong row still carries its own parity bits, which match its own data, so the check passes and nothing is reported. With option (a), the parity bits live in other arrays that read the correct row. The failed array returns a wrong bit in every 8-bit word, the parity in the other arrays no longer matches, and the error is detected. The same holds in general: the further the protection bits are from the data they protect, the more likely they survive a large failure in a single component. This is the same reasoning as spreading the three computers of the N-module quiz over different locations.

This is the same idea as RAID 4 at a smaller scale: keep the check information in its own unit, computed across the data units, rather than inside each one.

## RAID 5 distributed parity and quiz

### Layout

RAID 5 uses distributed block-interleaved parity. It computes parity exactly as RAID 4 does, one parity block per row of data blocks, formed by XOR of the data blocks in that row. The difference is placement: RAID 4 puts every parity block on one dedicated disk, while RAID 5 rotates the parity block from disk to disk, row by row. Every disk therefore holds both data blocks and parity blocks.

A four-disk example, with the parity block moving one disk to the right on each row (wrapping around):

| Row | Disk 0 | Disk 1 | Disk 2 | Disk 3 |
|---|---|---|---|---|
| 0 | Stripe 0 | Stripe 1 | Stripe 2 | Parity 0,1,2 |
| 1 | Parity 3,4,5 | Stripe 3 | Stripe 4 | Stripe 5 |
| 2 | Stripe 6 | Parity 6,7,8 | Stripe 7 | Stripe 8 |
| 3 | Stripe 9 | Stripe 10 | Parity 9,10,11 | Stripe 11 |
| 4 | Stripe 12 | Stripe 13 | Stripe 14 | Parity 12,13,14 |

### Performance

- Reads: every disk holds data, so with N disks in the array, read throughput is N times one disk. RAID 4 gets only N - 1, because its parity disk holds no data.
- Writes: a small write still needs 4 accesses: read and write the data block, read and write the parity block. In RAID 4 every write hits the same parity disk, so a RAID 4 array writes at 1/2 the rate of one disk whatever its size and however many writes are waiting. In RAID 5 different writes usually touch different parity disks, so the 4 accesses spread across the array and write throughput becomes N/4 times one disk. With 8 disks, RAID 5 writes at 8/4 = 2x one disk; RAID 4 still writes at 1/2x.

### Reliability and capacity

Both are the same as RAID 4. One disk's worth of capacity goes to parity, and the array survives any single disk failure but loses data if a second disk fails before the first is repaired. Spreading the parity around changes where it lives, not how much of it there is. Each disk holds data in some rows and parity in others, so after one disk fails every row can still be read or rebuilt; after two fail, some rows lose two blocks and cannot be rebuilt.

The takeaway: always pick RAID 5 over RAID 4. It has the same capacity and the same MTTF, more throughput, and needs no extra hardware.

### Quiz

Five disks in RAID 5. Each disk: 200 GB, 10 MB/s, MTTF_1 = 100,000 hours. A failed disk is replaced within 24 hours, so MTTR_1 = 24 hours.

**Quiz:** What is the total storage?

**Answer:** 800 GB. Five disks hold 5 × 200 = 1,000 GB raw; one disk's worth, 200 GB, is parity spread over all five, leaving 4 × 200 = 800 GB for data.

**Quiz:** What is the total throughput with 50% reads and 50% writes?

**Answer:** 20 MB/s.

- Read throughput: N × 10 = 5 × 10 = 50 MB/s.
- Write throughput: (N/4) × 10 = (5/4) × 10 = 12.5 MB/s, which is 2.5 MB/s per disk times 5 disks.
- Take 1 MB read and 1 MB written. The read takes 1/50 s = 0.02 s; the write takes 1/12.5 s = 0.08 s. Total: 2 MB in 0.10 s, which is 20 MB/s.
- Equivalently, reads take 0.02/0.10 = 1/5 of the time and writes 4/5, so (1/5)(50) + (4/5)(12.5) = 10 + 10 = 20 MB/s.

The plain average, 31.25 MB/s, is wrong for the same reason as in the RAID 1 and RAID 4 quizzes.

The same five disks in RAID 4 give 8.89 MB/s (RAID 4 quiz), so RAID 5 more than doubles the throughput.

**Quiz:** What is the MTTF of the array?

**Answer:** 20,833,333 hours. RAID 5 fails under the same condition as RAID 4, so it uses the same formula:

```
MTTF_RAID5 = MTTF_1^2 / (N × (N - 1) × MTTR_1)
           = (100,000 × 100,000) / (5 × 4 × 24)
           = 10,000,000,000 / 480
           = 20,833,333 hours
```

The breakdown into first-failure time (20,000 hours) and survived first failures (1,041.67), the correction to the source's 416.667, and the comparison with RAID 1 are the same as in the RAID 4 quiz. The source labels the result MTTF_RAID4,5 in the question and MTTF_RAID5,5 in the explanation; the values are equal.

## RAID 6 and whether it is overkill; lesson outro

### Two check blocks per group

RAID 6 takes the RAID 5 layout and gives each group of blocks two redundant blocks instead of one. The figure shows this layout. The two blocks must be of different types: two ordinary parity blocks would give the same equation twice and could not recover two lost blocks.

| Block | Role |
|---|---|
| Parity block | Ordinary XOR parity, as in RAID 5. Enough to rebuild the contents of one failed disk. |
| Check block | A second, different kind of redundancy. With two disks lost, the surviving data, the parity block and the check block give a set of equations that are solved to recover both missing blocks. |

The array therefore keeps working with two failed disks, where RAID 5 survives only one.

### Cost relative to RAID 5

| | RAID 5 | RAID 6 |
|---|---|---|
| Redundant blocks per group | 1 | 2 (2x the overhead) |
| Accesses per small write | 4: read and write the data block and the parity block | 6: read and write the data block and both redundant blocks |
| Failures survived | 1 disk | 2 disks |

The extra protection only pays off in one case: a second disk fails before the first failed disk has been replaced. With independent failures this is unlikely. One source puts the MTTDL of RAID 5 in the thousands of years, which matches the roughly 2,400 years computed in the RAID 4 quiz; the five-disk RAID 5 array in the previous topic has the same MTTF. The normal practice is to replace a failed disk promptly and restore redundancy, so RAID 6 makes sense when a second failure is expected soon after the first.

### Is RAID 6 overkill?

The argument for overkill: a failed RAID 5 disk is replaced in, say, 3 days. A disk has an MTTF of years, so the chance that a second, independent disk fails inside that 3-day window is small. The repair time, MTTR, is short compared with the time to the next failure. With a spare disk on site, which a data center usually has, replacement takes under an hour, and the chance of a second failure in that hour is smaller still.

The weak point is the word "independent". Failures can be correlated, and the lecture's example is an operator:

1. A five-disk RAID 5 array numbers its disks 0, 1, 2, 3, 4. Disk 2 fails, and the array keeps running on the other four.
2. The system reports "replace disk 2".
3. The operator opens the case, counts from 1, and pulls the second disk, which is disk 1.
4. Disk 2 is still in the machine and still dead, and a healthy disk has just been removed. Two disks are now out, one by hardware failure and one by operator error. RAID 5 cannot serve data with two disks missing; RAID 6 keeps running.

The scenario sounds silly. It is less silly once you notice that a long MTTF makes disk replacement a rare chore, and rare chores are where people make mistakes.

Note: one source says the operator pulls disk 1; the other says only that the operator inserts the new disk in "spot 2" and pulls the wrong one. Under zero-based numbering the second physical slot is disk 1, so the two accounts agree.

One set of notes adds a first-hand case. While hot-swapping a disk in a RAID 5 array, the author was not properly grounded and, by the author's own theory, discharged static electricity into the disk below the one being replaced. The rebuild then failed on an error from that neighbouring disk. Moving its platters into a new drive saved the array and avoided restoring from week-old backups, at the cost of a lot of downtime. RAID 6 is a bit of overkill, but it could have prevented this one.

### Lesson outro

The lesson covered how faults, errors and failures relate, and how redundancy (voting, error-correcting codes, RAID) stops a fault from turning into a failure. It also closes the second part of the course (CS 6290, High-Performance Computer Architecture), which covered the memory hierarchy. The third and final part covers what an architecture needs for correct and efficient execution on multi-threaded and multi-core processors.
