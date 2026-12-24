# Lesson 01 - Introduction

## What computer architecture is and why we need it

The course covers three things: how a modern processor core works, how cores reach memory, and how several cores are put together on one multi-core chip. Before any of that, it helps to pin down what the field is.

### Definition

In the ordinary sense, architecture is designing a building that suits its purpose. An apartment block, a family house and an office building have different needs, so they get different designs.

**Computer architecture** is the same idea applied to computers: designing a computer that suits its purpose. A desktop, a laptop and a phone have different purposes, so each needs a different architecture. A desktop has room for more power, a laptop gets some computing power in a constrained space, and a phone favors battery life and light weight while still being able to browse the web.

The lecture's opening figure illustrates the analogy, with building types (apartment building, house, office building) on one side and computer types (desktop, laptop, mobile device) on the other. The examples are parallel lists, not one-to-one pairs.

### Why we need it

Computer architecture serves two goals.

1. **Improve performance**, measured in whatever way matters for the device: speed of computation, battery life, size, weight, energy efficiency and so on. This goal makes computers faster, smaller and cheaper.
2. **Improve abilities**, meaning add functionality that was not there before: 3D graphics support, debugging support, security and the like. This goal makes new things possible.

The architect does not invent the underlying hardware. Advances in fabrication technology and circuit design arrive from elsewhere, and architecture turns them into devices that are faster, lighter, cheaper or more secure. The lecture's second figure summarizes the two goals: faster, smaller and cheaper computers on one hand, new abilities on the other.

**Quiz:** Computer architecture is about: (select all that apply)
- (a) How to build faster transistors
- (b) How to build faster computers
- (c) How to build larger buildings
- (d) How to design energy-efficient computers
- (e) How to build buildings that fit more computers
- (f) How to build computers that fit better into buildings

**Answer:** (b), (d) and (f). A faster computer and a more energy-efficient computer are both "better" computers, which is the architect's job. Fitting better into buildings is a size criterion, also an architecture concern. Faster transistors (a) are something architects use, not something they design; that belongs to device and fabrication engineering. Options (c) and (e) are about buildings, which is the other kind of architecture.

## Designing for future technology

Computer architecture is about building future computers, and that creates a timing problem. Manufacturing technology improves quickly, and designing a new computer takes long enough for that to matter. If the designer picks the parts and technology available on the day the project starts, the finished machine is already obsolete on the day it is done: it is built from components that are already out of date.

The fix is to design for what will exist when the computer ships, not for what exists now. The architect anticipates which technology will be available at completion and builds around it, so the finished design uses the most advanced technology of its own time rather than of the project's start. This only works if the architect tracks **technology trends**: how technology is expected to change, and what parts are expected to be available when the design is finished.

The lecture figure on this point (designing with current vs. anticipated future technology) reduces to two approaches:

| Approach | Technology used | State of the result at completion |
|---|---|---|
| Design with current parts | What is available when design starts | Obsolete |
| Design for anticipated technology | What is expected when design ends | Current |

The best-known of these trends, Moore's Law, is the subject of the next section; it is a good starting point for such predictions.

## Moore's Law and the speed doubling quiz

### The trend

Stated roughly, Moore's Law says that every 1.5 to 2 years (18 to 24 months), twice as many transistors fit on the same chip area. It is a statement about manufacturing, and the architect's job is to turn it into something users notice.

Architects translate each doubling period into three targets:

| Quantity | Change every 18 to 24 months |
|---|---|
| Processor speed | 2x |
| Energy per operation, same work | 0.5x |
| Memory capacity (for a memory chip) | 2x |

The lecture's summary figure shows the transistor doubling on one side and these three consequences on the other.

Caveat: Moore's Law is an observed trend, not a physical law. One source links a 2013 article on how much longer Moore's Law will hold; the article's title has Intel's former chief architect predicting its end within a decade. Treat the rate as a planning assumption that may not hold.

### Speed doubling quiz

The lecture asks what doubling at processor rates would look like if applied to something else, and compares maximum train speed with processor speed in 1971 and 2007. The figure is a small table: rows for 1971 and 2007, columns for train speed and processor speed.

**Quiz:** In 1971 the train speed record was 380 kilometers per hour (km/h), held by the French TGV (Train à Grande Vitesse, a high-speed train). If maximum train speed had doubled at the same rate as processor speed between 1971 and 2007, how fast would trains go? How does that compare with the Voyager-1 probe, the fastest human-built object, at about 62,000 km/h? How much did train speed actually improve?

**Answer:** Work it step by step.

1. Elapsed time: 2007 - 1971 = 36 years.
2. Doublings at one per two years: 36 / 2 = 18.
3. Growth factor: 2^18 = 262,144.
4. Starting speed: 380 km/h, given in the lecture.
5. Result: 380 km/h x 262,144 = 99,614,720 km/h, which reproduces the source's answer.
6. Against Voyager-1: 99,614,720 / 62,000 is about 1,607, so the hypothetical train would be roughly 1,600 times faster than the fastest probe ever built.
7. Reality: over those 36 years maximum train speed did not even double, a factor below 2^1.

The point is that sustained doubling compounds into numbers no other technology comes close to. Processors managed it; trains did not.

The lecture also says that a train doubling its speed like a processor since 1971 would have reached Voyager-1's speed by 1996. The arithmetic gives about 1986: 62,000 / 380 is about 163, which is about 7.35 doublings, or about 15 years at one doubling per two years.

Note: the source writes "2^18 km/h" as the answer, but 2^18 is only the growth factor (262,144); the 99,614,720 km/h figure is that factor times the 380 km/h starting speed.

Note: the source says the doubling ran "for 18 years" and calls 1971 to 2007 an 18-year period. The span is 36 years; 18 is the number of doublings. Its phrase "twice every two years" should read "doubling every two years".

## The memory wall and caches

The memory wall is a side effect of Moore's Law. Transistor scaling helps the processor and the capacity of memory, but it does little for the time a single memory access takes.

### Three trends that diverge

| Quantity | What it measures | Improvement every two years |
|---|---|---|
| Processor speed | instructions per second (IPS) | about 2x |
| Memory capacity | gigabytes in a module of the same size | about 2x |
| Memory latency | time to complete one memory operation | about 1.1x |

The processor and memory capacity both follow the doubling that Moore's Law predicts. Latency does not. Each two-year period the processor asks for data roughly twice as fast, while memory answers only about 10% faster. The gap between processor speed and memory latency therefore widens every period, and it compounds. That widening gap is the memory wall. The gap matters because the processor must access memory every so many instructions, so a processor that is much faster than memory spends more and more of its time waiting.

To give the numbers a sense of scale (this calculation is an illustration, not from the lecture): over 10 years there are five two-year periods. Processor speed grows by 2^5 = 32x. Latency improves by 1.1^5 = 1.61x. The processor is then about 32 / 1.61 = 19.9 times faster relative to memory than it was at the start.

### Caches as stairs

Caches are how processors cope with the wall. A cache is a small, fast memory close to the processor that holds recently used data. Most accesses find their data in the cache (a hit) and never wait for main memory. Only the misses go to the slow main memory.

The lecture calls caches stairs over the memory wall. The processor mostly talks to fast caches, and only the rare accesses that miss in the cache go to slow main memory. The lecture figure shows two curves over time: one for processor speed and memory capacity, rising steeply, and one for memory latency improvement, rising slowly, with the space between them growing.

The stairs have to keep growing. If memory latency keeps improving at 1.1x while the processor doubles, cache performance must improve every generation just to hold the effective gap steady. Cache design is therefore a standing part of processor design, and later lessons treat it in detail.

## Speed, cost and power tradeoffs

### Three goals, not one

The first section used performance in a broad sense that includes battery life and size. In the narrower, everyday sense, processor performance means speed: how many instructions the processor completes per second. Speed is only one of three things an architect has to weigh. The other two are fabrication cost and power consumption.

- **Cost.** A cheaper processor can go into devices that cannot carry an expensive part, such as a refrigerator or a watch. Lower cost widens the set of products a processor can live in.
- **Power.** Lower power means a smaller electricity bill, but it also means longer battery life and smaller form factors. Smartphones are the usual example.

A figure in the lecture shows the processor as a balance of these three goals: speed, cost and power.

### Two ways to spend an improvement

The lecture compares two designs that a new technology generation might offer, each measured relative to the old design:

| Option | Speed | Cost | Power |
|---|---|---|---|
| A | 2x | 1x | 1x |
| B | 1.1x | 0.5x | 0.5x |

Option A doubles speed and leaves cost and power where they were. Option B gives up almost all of the speed gain, only 10% faster, but halves both cost and power. Neither is better in general. For example, a desktop built for raw speed might favor A, while a phone or an embedded device might favor B. Improvement does not always mean "faster". Even when a full 2x speedup is not available, a smaller speed gain combined with lower cost and power is still a real improvement. The right mix depends on the kind of computer being designed. Options A and B are two points; many in-between mixes are possible.

### The laptop processor quiz

The quiz lists six hypothetical laptop processors, from slowest to fastest: Crawlium, Slowium, Laptium, Fastium, Hotium and Burnium. A figure gives each one a relative speed, expected battery life, weight and cost. Moving down the table, speed rises while battery life gets shorter and weight and cost go up.

- Crawlium: very little performance, very long battery life, extremely light, dirt cheap.
- Slowium: much more performance, half the battery life of Crawlium, four times as heavy as Crawlium, about three times the cost.
- Laptium: twice the performance of Slowium, 5 hours of battery life, twice as heavy as Slowium, about $100. A laptop built with it would cost about $1,000, so this is reasonable.
- Fastium: faster still, much shorter battery life (likely kept plugged in), about 1 pound, $200. Heavy, but not unreasonable.
- Hotium: faster again, 15 minutes of battery, 3 pounds, $500.
- Burnium: twice the performance of Hotium (about four times Laptium), 2 minutes of battery, 20 pounds including the heat sink, $5,000. Not portable; a dropped laptop loses about $15,000.

**Quiz:** Of Crawlium, Slowium, Laptium, Fastium, Hotium and Burnium, which laptop processor is the worst?

**Answer:** Burnium. It has the highest speed, but it buys that speed with the worst battery life, weight and cost in the table, so the extra speed is not worth what it gives up. The middle designs beat both extremes, so the lecture eliminates them first. Laptium and Slowium are reasonable, and Fastium is not an unreasonable laptop. That leaves the two extremes. Crawlium has about one tenth of Laptium's performance, but it has long battery life, small size and low cost, so some people would want it, and it has uses in embedded or simple handheld devices where speed matters little. Burnium is unusable as a laptop. The fastest processor in the table is also the worst one, which is the point of the exercise.

## Dynamic vs. static power and the active power formula

### Two kinds of power

A processor draws power in two ways:

- **Dynamic power**, also called active power, is consumed by activity in the circuit: transistors switching from one state to another.
- **Static power** is consumed while the chip is powered on but idle, doing no useful switching.

A lecture figure introduces the two kinds side by side. This section covers dynamic power. Static power, and why it stops voltage from falling indefinitely, is the next section.

### The active power formula

Dynamic power is computed as

```
P = 1/2 * C * V^2 * f * alpha
```

| Symbol | Meaning | Notes |
|---|---|---|
| C | capacitance | roughly proportional to chip area; a larger chip has more capacitance |
| V | power supply voltage | enters squared, so it has the largest effect |
| f | clock frequency | typically in GHz |
| alpha | activity factor | fraction of the transistors that switch in a given clock cycle |

The activity factor runs from 0 to 1. With alpha = 1 every transistor switches every cycle, which is the extreme case. With alpha = 0.1 only 10% of them switch in a cycle.

Note: one source lists the supply voltage as "P" in its variable list; the formula itself uses V, and V is correct.

### Worked example: shrinking the processor

Two years on, Moore's Law lets the same processor be built at half the area. Track what happens to P one factor at a time, holding everything else fixed.

**Capacitance.** One core now has 0.5x the capacitance. But the point of the shrink is a more capable chip, so two cores go on the same die. Total capacitance is 2 x 0.5 = 1.0x the old value. With no other change, power is unchanged and the chip does twice the computation, since each core runs at the old frequency.

**Frequency.** Smaller transistors switch faster, so the clock can go up. Raising f by 1.25x raises P by 1.25x, because P is linear in f.

**Voltage.** Smaller transistors can also hold the old speed at a lower supply voltage. Lowering V to 0.8x lowers P to 0.8^2 = 0.64x.

These two levers pull against each other. A large frequency increase needs the voltage kept at its old level, or even raised slightly, and a deep voltage cut makes a faster clock difficult. A realistic design splits the difference: it lowers V only a little and raises f only a little. The lecture says only that voltage is lowered "a little", that f rises by 1.1x rather than 1.25x, and that power ends at about 90% of the old value. A V of 0.9x with f of 1.1x reproduces that:

```
V_new = 0.9 * V_old
f_new = 1.1 * f_old
P_new / P_old = 0.9^2 * 1.1 = 0.81 * 1.1 = 0.891, about 0.9
```

The result is a dual-core chip in which each core is 10% faster, and the whole chip uses about 10% less power than the old single-core one. The lecture figure shows the formula with this shrink scenario worked underneath it.

Shrinking transistors is what makes the power improvement possible at all. And voltage is the strongest lever: a 10% voltage cut saves about 19% of dynamic power, while a 10% frequency increase costs only 10%. Halving capacitance and doubling the core count leaves power where it was; real power savings need a lower voltage.

## Static power, leakage and the optimal voltage

Static power is the power a chip draws just to keep its circuits powered while they do no useful work. The previous section showed that lowering the supply voltage is the strongest lever on active (dynamic) power, because active power grows with the square of the voltage. Static power is the reason that lever cannot be pulled indefinitely.

### The faucet analogy

A transistor behaves like a water faucet:

| Valve state | Water | Transistor |
|---|---|---|
| Open | Flows out | Conducts (switched on) |
| Closed | Stops | Blocks current (switched off) |
| Partially closed | Drips | Leaks current while nominally off |

The supply voltage plays the role of the pressure that holds the valve shut; in the lecture's picture that pressure is controlled by the pressure from another faucet. Lower the voltage and there is less "pressure" on the valve, so it no longer closes fully and current leaks through. The lecture describes this both as reduced electrical pressure and as a valve that is only partially closed; these are the same picture. The consequence is the rule that matters: as supply voltage falls, leakage current rises, and so does static power. A small reduction in voltage produces a drip; keep lowering it and the drip becomes a stream.

### Leakage has more than one source

Leakage through the transistor itself, the path the faucet picture describes, is only one contributor. Modern transistors are tiny enough that other parts of the device leak as well. The lecture extends the faucet picture: because the transistors are so small, the control side of the faucet, the part that builds up the pressure, also leaks. So there are several other sources of static power besides the leakage through the main valve. The practical point is that static power is the sum of many leakage mechanisms, not a single one. For reasoning about voltage, the lecture says the details of these mechanisms can be set aside: what counts is that static and dynamic power "compete" over the supply voltage, pulling it in opposite directions, so total power has an optimum at some intermediate level.

### Total power and the optimal voltage

Total power is the sum of the two kinds:

```
P_total = P_static + P_dynamic
```

The two terms move in opposite directions as voltage changes:

| Supply voltage | Dynamic power (about V^2 at fixed f) | Static power (leakage) | Total power |
|---|---|---|---|
| High | High | Low | High, dominated by dynamic |
| Intermediate | Moderate | Moderate | Minimum |
| Low | Low | High | High, dominated by static |

The lecture's plot of power against supply voltage shows this: a dynamic power curve that rises with voltage, a static power curve that rises as voltage falls, and a total power curve shaped like a valley. The bottom of the valley is the optimal voltage, the setting that minimizes total power.

### Why this matters now

In older designs, static power mattered less, so lowering the voltage mostly bought dynamic power savings. Modern processors have already pushed voltage down to roughly the point where static power becomes a problem. Lowering it further would cut dynamic power but add more leakage than it saves. Designers therefore cannot keep shrinking voltage to get power improvements; they have to balance the two terms.

## Active power quiz

The quiz applies the active power formula from the dynamic power section, P = 1/2 * C * V^2 * f * alpha, to a processor that can run at several clock frequencies. Capacitance (C) and activity factor (alpha) do not change between settings, so power scales only with the square of the supply voltage (V) and linearly with the clock frequency (f):

```
P_new = P_old * (V_new / V_old)^2 * (f_new / f_old)
```

### Setup

The processor draws 30 W at 1.0 V and 2 GHz. A table gives, for each supported frequency, the minimum voltage at which the processor still works at that frequency. Its two ends are:

| Setting | f | Minimum V |
|---|---|---|
| Slowest | 1.8 GHz | 0.9 V |
| Fastest | 3 GHz | 1.5 V |

Higher frequency needs higher voltage, which is the whole difficulty. Frequency can be set from 1.8 to 3.0 GHz in steps of 0.2 GHz and voltage from 0.9 to 1.5 V in steps of 0.1 V. Each 0.2 GHz step needs 0.1 V more: 1.8 GHz at 0.9 V, 2.0 GHz at 1.0 V, 2.2 GHz at 1.1 V, and so on up to 3.0 GHz at 1.5 V. A frequency may also run at any voltage above its minimum (2 GHz at 1.5 V is allowed), but that wastes power, so the most efficient setting uses the minimum voltage for its frequency.

**Quiz:** What is the power at the most power-efficient setting?

**Answer:** 21.9 W. Since P grows with both f and V^2, the most efficient setting is the one with the lowest frequency and lowest voltage, 1.8 GHz at 0.9 V. Step by step:

- Voltage ratio: 0.9 / 1.0 = 0.9; squared, 0.81.
- Frequency ratio: 1.8 / 2 = 0.9.
- Power: 30 W x 0.81 x 0.9 = 21.87 W, about 21.9 W.

**Quiz:** What is the power at the highest-performance setting?

**Answer:** 101.3 W. Highest performance means the highest frequency, 3 GHz, which requires 1.5 V. Step by step:

- Voltage ratio: 1.5 / 1.0 = 1.5; squared, 2.25.
- Frequency ratio: 3 / 2 = 1.5.
- Power: 30 W x 2.25 x 1.5 = 101.25 W, about 101.3 W.

### What the numbers show

The fast setting uses 101.25 / 21.87, about 4.6 times, the power of the efficient one. It buys a speedup of 3 / 1.8, about 1.67x, so less than double the performance. The gap comes from voltage: frequency enters the formula once, but each step up in frequency also forces a step up in voltage, and voltage enters squared. Of the 4.6x, the frequency ratio contributes 1.67x and the voltage ratio (1.5 / 0.9)^2, about 2.78x, contributes the rest.

This is the practical reason chips offer low-power modes. Running somewhat slower at a lower voltage saves far more power than the lost speed would suggest.

Note: the source attributes the gap to "the relatively larger effect of the voltage on performance"; voltage's larger effect is on power, not on performance, which here is set by frequency.

## Wafer fabrication and yield

Chip area drives manufacturing cost, and the relationship is less friendly than it first looks.

### From wafer to packaged chip

Chips start as a wafer: a thin disc of silicon, about 12 inches (30 cm) across. The fabrication plant runs the wafer through a long sequence of processing steps. Each step prints one layer or aspect of the circuitry, and it does so for every chip on the wafer at once.

When the steps are done, the wafer is cut into individual chips (dies). Each chip goes into a package, a casing with the connection pins that attach it to a board. Every packaged chip is then tested:

- chips that pass are sold;
- chips that fail are thrown away.

The process figure for this part of the lecture shows those stages in order: one wafer, the processing steps, the wafer cut into a grid of chips, packaging, and testing.

### Wafer cost is roughly fixed

Up to the moment the wafer is cut, the work does not depend on what is printed on it. Processing one wafer costs thousands of dollars whether it carries 20 huge chips or 400 small ones, and the plant expects most of the chips on it to work.

That fixed cost is divided among the chips on the wafer. More chips per wafer means a smaller share of the cost per chip; fewer chips means a larger share. On that reasoning alone, cost per chip would be linear in chip area: twice the area, half as many chips, twice the cost. The real relationship is worse than linear, because of yield. Only working chips can be sold, so the fixed wafer cost is in effect spread over the working chips, not over all chips on the wafer.

### Yield and defects

Fabrication yield is the fraction of chips on a wafer that pass testing:

```
yield = working chips / chips on wafer
```

Chips fail because of defects: small spots on the wafer caused by impurities in the silicon itself or by errors in one of the processing steps. A typical wafer has a handful of them, scattered more or less at random. Any chip that contains a defect fails.

Chip size changes how much damage each defect does. A defect kills only the chip it lands on. With small chips, that is one chip out of many. With large chips, the same defect takes out a larger piece of the wafer. For the same wafer size and the same number of defects, smaller chips give a higher yield.

Larger chips therefore lose twice: each one carries a bigger share of the fixed wafer cost, and a larger fraction of them fail.

The yield figure shows this with two wafers carrying the same defects:

| Wafer | Chip grid | Effect of the defects (red X) |
|---|---|---|
| Left | many small chips | each red X spoils one small chip; most chips get a blue check mark (working) |
| Right | fewer large chips | each X spoils one large chip, a larger share of the total |

Only chips with complete, defect-free shapes count as working. The partial, rounded chips along the wafer edge are not usable and are not counted as working chips. That edge loss also grows with chip size, since a large chip is less likely to fit wholly inside the circle.

Worked example from the lecture: the same wafer has 2 defects. Cut into small chips, it holds 64 complete chips, 62 of them working, so yield = 62 / 64, about 97%. Cut into large chips, it holds 8 complete chips, 6 working, so yield = 6 / 8 = 75%. Larger chips give fewer chips per wafer and a lower yield. The count of chips on the wafer includes only complete chips; partial chips at the edge are not counted.

Note: one source writes "silicone wafers" throughout. The material is silicon, the element; silicone is a rubbery polymer.

## Fabrication cost example and Moore's Law choices

The previous section established two facts: a processed wafer costs roughly the same no matter how it is cut, and larger chips lose a bigger share of themselves to defects. This example puts numbers on both.

### Setup

The figure for this example shows three wafers of the same size, each with the same scattered defects (red X marks), cut into small, large and huge chips. Small chips leave most of the wafer usable; huge chips leave only a handful of complete, defect-free chips.

Assumptions:

- A wafer costs $5000, including processing it into chips.
- Each wafer has 10 defects.
- A large chip has 4 times the area of a small chip, and a huge chip has 4 times the area of a large chip (16 times a small one).

The $5000 figure is realistic. Patterson and Hennessy (3rd edition) state that a 30 cm leading-edge wafer with 4 to 6 metal layers cost between $5000 and $6000 in 2001.

### Cost per chip

The cost of one working chip is the wafer cost spread over the chips that pass testing:

```
cost per chip = cost per wafer / number of good chips per wafer
```

Yield, as defined in the previous section, is a fraction (working chips / chips on wafer). The number of good chips is therefore `chips on wafer x yield`, and the same formula can be written as `cost per wafer / (chips on wafer x yield)`.

Note: one source writes `chip cost = wafer cost / fabrication yield`. Dividing $5000 by a fraction such as the small chip's yield, 390 / 400 = 0.975, gives about $5128, a wafer-sized amount, not a per-chip cost. The table below, in both sources that give its numbers in text, divides by the count of good chips, which is the correct form.

### The table, step by step

| Chip size | Chips per wafer | Chips lost to defects | Good chips | Cost per chip | Relative cost |
|---|---|---|---|---|---|
| Small | 400 | 10 | 390 | $5000 / 390 = $12.82 | 1 |
| Large (4x small) | 96 | 10 | 86 | $5000 / 86 = $58.14 | 390 / 86 = 4.53 |
| Huge (4x large) | 20 | 9 | 11 | $5000 / 11 = $454.55 | 390 / 11 = 35.45 |

Note: two sets of notes list $12.80 for the small chip and $58.20 for the large one; the third gives the example only as an image. $5000 / 390 is $12.82 and $5000 / 86 is $58.14, so the large value is a miscalculation and the small one a loose rounding. The listed relative costs of 4.55 and 35.51 follow from the listed values; the exact ratios are 390 / 86 = 4.53 and 390 / 11 = 35.45. The huge row's $454.55 is correct. The lecture itself says $12.80 and $58.20 and calls the large chip's cost "about five times" the small one's. Exact division gives $12.82, $58.14 and a ratio of 4.53, so treat the lecture's figures as rounded.

Three details in the table deserve a closer look.

- **Chips per wafer fall faster than area grows.** Four times the area would naively give 400 / 4 = 100 large chips, but the wafer holds 96. Four times again would give 96 / 4 = 24 huge chips, but it holds 20. Wafers are round and chips are rectangular, so bigger chips waste more of the curved edge, and partial chips at the edge do not count.
- **Nine lost chips, not ten, on the huge wafer.** With only 20 chips, two of the 10 defects are likely to hit the same chip. The example assumes exactly that, so 9 chips are lost and 11 survive. The lecture states 10 defects on each wafer.
- **A column label is misleading.** One source heads the chips-per-wafer column "Working Chips Quantity", but the column holds every chip on the wafer before defects are subtracted. The working count is the next step.

### What the numbers say

A large chip has 4 times the area of a small one and costs about 4.5 times as much. A huge chip has 16 times the area and costs about 35 times as much. Cost per chip grows faster than chip area, because bigger chips both fit fewer per wafer and lose a larger fraction of those to defects. The intuition from the previous section, that cost looks linear in size but is worse, now has a number attached.

The lecture's point is that the larger the chip, the more sensitive cost is to chip size. Small to large: 4x the area, about 4.5x the cost. Large to huge: 4x the area, $454.55 / $58.14, about 7.8x the cost. The lecture says "almost ten times"; the arithmetic gives about 7.8, and either way it is far above 4.

### Two ways to spend Moore's Law

Moore's Law gives twice the transistors in the same area every 18 to 24 months. Combined with the cost curve above, a designer can use that gain in one of two ways:

1. **Smaller chip, same performance, lower cost.** Build last generation's design in a fraction of the area. Because cost falls faster than area, the savings are large. This suits phones, watches and other small consumer devices. Example: early phones were not smart because the processor a smartphone needs was too large and costly; once it became small and cheap enough, smartphones appeared. The same happened with watches.
2. **Same area, more performance, same cost.** Keep the chip size, and therefore the cost, fixed and fill the area with more transistors. This suits high-performance processors.

In short, option 1 keeps the same functionality and makes the chip much cheaper, while option 2 keeps the same area and cost and makes the chip faster and more capable. Whatever functionality we want will eventually be small enough and cheap enough to fit into the device we want it in; the only question is how long we wait.

## Manufacturing cost quiz and lesson outro

### Manufacturing cost quiz

The quiz compares two processors, assumed to be built in the same fabrication process:

- WP, a watch processor with an area of 1 mm^2.
- LP, a laptop processor with an area of 100 mm^2.

**Quiz:** Which statement about their manufacturing cost is true?

- (a) cost(LP) = 100 x cost(WP)
- (b) cost(LP) > 100 x cost(WP)
- (c) cost(LP) < 100 x cost(WP)

**Answer:** (b), cost(LP) > 100 x cost(WP). The laptop chip has 100 times the area. If a wafer held exactly one hundredth as many of them, each would cost 100 times as much. Two effects push the cost further up. Each laptop chip covers 100 times as much wafer, so it is far more likely to contain a defect, and fabrication yield (the fraction of chips that pass testing) falls. A large chip also wastes more of the wafer's rounded edge, so the chip count drops faster than 1/area. Cost per chip is the wafer cost divided by the number of good chips, and both effects shrink that number. (a) would hold only if both effects were ignored: no defects and no edge loss. No real process works that way. (c) is wrong under this cost model: both effects raise the cost of the large chip, and neither lowers it.

The fabrication cost example in the previous section shows the same pattern at a smaller scale: a chip 16 times the area of the small one cost about 35 times as much.

### Lesson outro

The lesson started from the claim that computer architecture is the design of a computer that suits its intended use. The rest of the course covers techniques that improve a computer's performance, energy efficiency and cost. Before those techniques, the course needs a way to put the intuitive notion of one design being "better" than another into numbers. Measuring and comparing performance and other properties of designs is the subject of the next lesson.
