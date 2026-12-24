# Lesson 02 - Metrics and Evaluation

## Lesson introduction, latency and throughput

Before trying to build better computers, you have to say what "better" means and how to measure it. This lesson covers two measures of performance, latency and throughput; then speedup, the number used to compare two machines; then benchmarks, which are how real machines get measured, and how to summarize their results in one number; then the Iron Law of Performance and Amdahl's Law, which give general rules for getting good performance.

### Two measures of performance

"Performance" usually gets read as "processor speed", but it has two separate aspects:

- **Latency**: the time from the start of one task to its completion.
- **Throughput**: the number of tasks completed per unit time, for example operations per second.

You might expect each to be the inverse of the other. For example, a task with a latency of 0.5 s suggests 1 / 0.5 = 2 tasks per second. In general this does not hold:

```
throughput != 1 / latency
```

The usual reason is pipelining. Work on several tasks overlaps, so tasks finish more often than one task's latency would suggest. The lecture's figure for this is a car assembly line: a chassis moves through stages, and the stage it leaves picks up the next chassis right away.

### Worked example: the assembly line

The line starts with a bare chassis, then installs the engine, then the wheels, then the doors and hood, and so on. A car takes about 20 steps, each taking the same time, and the latency from bare chassis to finished car is 4 hours. If throughput were 1/latency, the line would make 1/4 = 0.25 cars per hour.

It does better, because once the line is full every step works on a different car at the same time. Each step time, every car moves one step forward, and the car in the last step leaves finished. From then on, one car comes off the line every step time:

| Quantity | Value |
|---|---|
| Latency | 4 h |
| Throughput if it were 1/latency | 1 / 4 h = 0.25 cars/h |
| Throughput of the full pipeline | 20 steps, so one car leaves every 4 h / 20 = 12 min = 5 cars/h |

Latency stays 4 hours. Throughput rises with the number of overlapping steps, which is why throughput is not 1/latency. Four one-hour steps would give only 1 car/h; the 20 steps are what make it 5 cars/h.

### Quiz

The lecture figure shows a website that sells penguin-shaped USB (Universal Serial Bus) drives.

**Quiz:** The site has 2 servers. Each order is assigned to one server, which takes 1 ms to process it and can do nothing else in that time. What are the site's throughput and latency?

**Answer:** Throughput is 2 orders per 1 ms, which is 2 x 1000 = 2000 orders per second, because both servers process an order during the same millisecond. Latency is 1 ms, the time to handle one order, as given. Here the second server doubles throughput and leaves latency unchanged. The mechanism differs from the assembly line: the servers are two copies working on separate orders in parallel, while the line splits each car into stages and overlaps them. Either way, throughput is not 1/latency.

## Comparing performance and speedup

Latency and throughput give two ways to say one machine is better. Comparing two machines needs a single number, and that number is the speedup.

### Defining speedup

The claim "X is N times faster than Y" defines the speedup as N:

```
speedup = N = speed(X) / speed(Y)
```

Speed can be measured by throughput or by latency, and the two forms put X and Y in opposite places:

| Measure | Speedup of X over Y |
|---|---|
| Throughput | N = throughput(X) / throughput(Y) |
| Latency | N = latency(Y) / latency(X) |

The latency form is inverted because speed falls as latency rises. A machine that takes twice as long is half as fast, so the slower machine's latency goes on top.

### Reading the result

- Speedup above 1 means better performance: shorter execution time or higher throughput.
- Speedup below 1 means worse performance: longer execution time or lower throughput. A speedup below 1 is a slowdown.

Both readings follow from two proportionalities. The speedup summary slide shows the above-1 and below-1 ranges together with these relations:

```
performance ∝ throughput
performance ∝ 1 / latency
```

Here ∝ means "proportional to". If a speedup comes out below 1 when the new machine is plainly faster, the ratio was taken the wrong way round.

### Worked quizzes

**Quiz:** An old laptop compresses a video in 4 hours. A new laptop does the same job in 10 minutes. What is the speedup of the new laptop over the old one?

**Answer:** 24. Use the latency form with the old (slower) latency on top, after converting both to minutes:

1. latency(old) = 4 hr x 60 min/hr = 240 min
2. latency(new) = 10 min
3. speedup = latency(old) / latency(new) = 240 / 10 = 24

The result is above 1, which matches the fact that the new laptop is faster. Dividing the other way, 10 / 240 ≈ 0.04, would claim the new laptop is slower.

Note: one source calls the 10/240 = 0.04 mistake "calculating via throughputs". The error is the orientation, not the measure: 10/240 is the latency ratio upside down, and also the throughput ratio upside down, (1/240) / (1/10). A correctly oriented throughput ratio gives the same 24: (1/10) / (1/240) = 240/10 = 24.

**Quiz:** The new laptop falls down a storm drain, and the old laptop has to do the job again. What is the speedup of the old laptop relative to the new one?

**Answer:** 0.04. The machine being rated is now the old laptop, so the new laptop's latency goes on top:

1. latency(new) = 10 min
2. latency(old) = 4 hr x 60 min/hr = 240 min
3. speedup = latency(new) / latency(old) = 10 / 240 ≈ 0.0417, rounded to 0.04

A speedup below 1 is what intuition expects here: going back to the old laptop is a slowdown. The two answers are reciprocals, 24 x (1/24) = 1, because they describe the same pair of machines from opposite sides.

## Measuring performance and benchmarks

### Which workload to time

As the previous topic showed, performance is inversely proportional to latency, which for a whole program is its execution time:

```
performance ∝ 1 / execution time
```

The lecture figure for this step shows that relation and an open question: execution time of what? Comparing two systems means running something on both and timing it, and the answer depends on which programs and inputs that something is.

The ideal choice is the actual workload of a particular user. In practice this fails for three reasons:

- An actual workload is many different programs, so measuring it means setting up and running all of them.
- One user's workload is not representative of anyone else's, because users run different programs in different ways.
- Useful workload data is hard to get. It is not clear how you would collect a faithful record of what a user runs, with what inputs.

The standard way around this is to use a benchmark workload instead.

### Benchmarks and benchmark suites

A benchmark is a set of programs plus their input data that the interested parties have agreed to use for performance measurement. The agreement usually comes from a consortium of companies that sets industry standards, from groups of users who care about a particular kind of performance, or from both. The agreement is the point: a number is only comparable across machines if everyone ran the same code on the same data.

A single program rarely covers enough ground, so measurements normally use a benchmark suite: several programs, each with its own input data, where each program stands in for one class of application. A suite might hold a compiler, a compression tool and a physics simulation (the SPEC suite from the Standard Performance Evaluation Corporation, covered in the next topic, holds all three), so that a machine cannot look good by being fast at one kind of work only. A suite holds one or two compression programs, not ten, because those are taken to represent the behavior of the other compression programs.

| term | what it contains | what it represents |
|---|---|---|
| actual user workload | every program one user runs, with real inputs | that one user |
| benchmark | agreed programs and input data | the workload the agreeing parties chose to stand in for real use |
| benchmark suite | several programs, each with its input data | one application class per program |

The kinds of benchmark (real applications, kernels, synthetic benchmarks, peak performance) and the organizations that publish standard suites are covered in the next topic.

## Types of benchmarks and benchmark standards

### Four types of benchmark

A benchmark can sit anywhere between "run the real program" and "run nothing at all." The lecture slide lists four points on that range, ordered from most to least faithful to real use:

| Type | What runs | Strength | Weakness | Typical use |
|---|---|---|---|---|
| Real applications | The whole application | Most representative of actual use | Hardest to set up, sometimes impractically so | Comparing finished machines, for example when selling one to a customer |
| Application kernels | Only the most time-consuming part of an application, usually a loop, isolated from the rest | Exercises the code that dominates run time | Can still be hard to run on a resource-limited system or early in development | Testing once a prototype machine exists |
| Synthetic benchmarks | Small purpose-written programs that behave like kernels | Much simpler to compile than a kernel | Not real application code, so poor for reporting performance to a general audience | Design studies: choosing among candidate designs, including early prototypes |
| Peak performance | No code at all | Needs no code to obtain | Describes ideal conditions, not typical behavior | Marketing |

**Real applications.** These are the most representative workload, and also the most painful one. A new machine under test may not yet have an operating system (OS), the full hardware, or graphics processing units (GPUs), so getting a full application running on it can be impossible.

**Application kernels.** The approach is to find the part of the application where most of the time goes, cut it out, and test only that. It keeps the code that matters for performance and drops the rest. It still needs enough of the system to compile and run that code, so it suits the stage when a prototype machine is available. Early in prototyping, a machine may not even have a compiler, which is the case where a kernel is still too hard and a synthetic benchmark is used.

**Synthetic benchmarks.** A synthetic benchmark is an abstraction of a kernel: a simpler program written to imitate the kernel's behavior. Because it is easy to compile, it runs on early prototypes, which makes it useful for comparing design options. It is not real code, so a number from it says little to someone buying a computer.

**Peak performance.** This is the theoretical maximum rate of instructions per second (IPS) a machine could reach under ideal conditions. Nothing is executed to obtain it. It is good for the box the machine ships in and tells an engineer little about how the machine will actually perform.

The order of use is synthetic benchmarks to choose among designs, kernels to test a built prototype, and real applications to compare finished machines.

Note: one written source defines peak performance as "maximum cycles per second." That is the clock rate, a different quantity. The lecture defines it as the instructions per second a machine should be able to execute in theory, which is the meaning used here.

**Quiz:** Which of these uses code from real applications, but not all of that code? (a) actual workload mix, (b) application suite, (c) application kernel, (d) synthetic benchmarks, (e) peak performance.

**Answer:** (c) application kernel. It runs only the performance-critical subset of a real application. An application suite runs all of the real code, and an actual workload mix runs all of it plus a specific user's usage pattern. Synthetic benchmarks run code written for testing, not real application code. Peak performance runs no code.

### Benchmark standards

Manufacturers care a great deal about benchmark results, which is a good reason not to let any one of them write the benchmarks. Standards organizations fill this role. The slide shows the flow as a diagram:

| Stage | Content |
|---|---|
| Stakeholders (input) | Manufacturers, user groups, experts in academia |
| Standards organization | Collects the input and curates the suite |
| Output | A standard benchmark suite, plus instructions for taking representative measurements |

The instructions matter as much as the programs: they fix how a run is done, so results from different machines can be compared.

Three well-known suites:

- **TPC** (Transaction Processing Performance Council): databases, web servers, data mining and other transaction processing.
- **EEMBC** (Embedded Microprocessor Benchmark Consortium, pronounced "embassy"): embedded processing, such as the processors in cars, video players, printers and phones. A processor being tested for use in a car would be measured with EEMBC, not TPC.
- **SPEC**: engineering workstations and raw processors. Its workloads are mostly processor-bound rather than input/output (I/O) intensive. The suite tries to cover the range of uses a high-performance processor might see.

The SPEC slide breaks the suite down into individual workloads:

| Benchmark | Workload |
|---|---|
| gcc (GNU Compiler Collection) | Software development (compiler) |
| bwaves, lbm | Fluid dynamics |
| Perl | String processing |
| CactusADM | Physics simulation (relativity) |
| xalancbmk | Extensible Markup Language (XML) parsing |
| calculix, dealII | Differential equation solvers |
| bzip | Compression |
| go, sjeng | Game artificial intelligence (AI) |

Note: one source spells the differential-equation benchmark "deall"; the SPEC benchmark is dealII.

Having many separate benchmarks raises the next question, which is how to reduce a suite's results to one number. That is the subject of the following topic.

## Summarizing performance and the geometric mean

A benchmark suite can hold dozens of applications, say 26. People still want one number per machine, and one number for how two machines compare. The obvious way to get that number works for execution times and fails for speedups.

### The example

The lecture figure shows three applications, A, B and C, run on computers X and Y. Speedup here is X over Y, so it is time on Y divided by time on X.

| Application | Time on X | Time on Y | Speedup (Y/X) |
|---|---|---|---|
| A | 9 s | 18 s | 18/9 = 2.0 |
| B | 10 s | 7 s | 7/10 = 0.7 |
| C | 5 s | 11 s | 11/5 = 2.2 |
| Arithmetic mean (speedup of the means) | 8 s | 12 s | 12/8 = 1.5 |

Note: one source lists B on X as 19 s. That cannot be right: 7/19 = 0.37, not 0.7, and the same source uses 10 s when it computes the averages. The value is 10 s.

### Arithmetic mean of times

The average execution time of one machine is a fair summary of that machine:

- X: (9 + 10 + 5) / 3 = 24 / 3 = 8 s
- Y: (18 + 7 + 11) / 3 = 36 / 3 = 12 s

The speedup of these averages is 12 / 8 = 1.5.

### Arithmetic mean of speedups

Averaging the per-application speedups instead gives (2.0 + 0.7 + 2.2) / 3 = 4.9 / 3 = 1.63. Same data, different answer. The two methods disagree, so at least one of them is not measuring what we want. The one at fault is the average of ratios: speedups are ratios, and an arithmetic mean of ratios does not give usable data.

### Geometric mean

For n measurements a_1 to a_n:

```
geometric mean = (a_1 x a_2 x ... x a_n)^(1/n)
```

That is, the nth root of the product. Use it for both the execution times and the speedups. Because the product of ratios is the ratio of the products, the geometric mean of the speedups equals the speedup of the geometric means. The two routes now give one answer.

Worked through on the table:

1. Geometric mean of X: 9 x 10 x 5 = 450; 450^(1/3) = 7.66 s.
2. Geometric mean of Y: 18 x 7 x 11 = 1386; 1386^(1/3) = 11.15 s.
3. Speedup of the geometric means: 11.15 / 7.66 = 1.456.
4. Geometric mean of the speedups: 2.0 x 0.7 x 2.2 = 3.08; 3.08^(1/3) = 1.455.

Steps 3 and 4 should match exactly, since 1386 / 450 = 3.08. They do: the exact value is 1.455, and the 1.456 in step 3 comes from dividing the rounded 11.15 by the rounded 7.66. The two sources with numbers in text report 1.456 for both routes; the last digit is a rounding artifact.

| | X | Y | Speedup |
|---|---|---|---|
| Geometric mean | 7.66 s | 11.15 s | 1.455 |

Note: one source writes the geometric-mean ratio upside down, as (9 x 10 x 5)^(1/3) / (18 x 7 x 11)^(1/3), and the speedups as 9/18, 10/7, 5/11. Both of those expressions evaluate to 0.687 (450 / 1386 = 0.325, cube root 0.687), which is the speedup of Y over X. To get 1.455 the numerator must be Y's times, and the speedups must be 18/9, 7/10 and 11/5. The lecture's spoken derivation makes the same slip; its table (2, 0.7, 2.2) has the right orientation.

### The rule

- Arithmetic mean: fine for the execution times of a single machine.
- Geometric mean: use for anything that is a ratio, such as speedups. Never average ratios arithmetically.
- If you summarize with average execution times, compute each machine's average time first and take the speedup of those averages. Do not compute per-application speedups and then average them.
- The geometric mean of the speedups equals the speedup of the machines' geometric-mean times. It does not equal the speedup of their arithmetic-mean times. Mixing an arithmetic mean of times with a geometric mean of speedups gives two different answers again.

**Quiz:** An old laptop and a new laptop are compared on two representative workloads. Old-to-new speedup is 2 for homework formatting and 8 for the virus scanner. What is the overall speedup from old to new?

**Answer:** 4. The speedups are ratios, so take the geometric mean: (2 x 8)^(1/2) = 16^(1/2) = 4. The arithmetic mean, (2 + 8) / 2 = 5, is the tempting wrong answer.

## Iron Law of Performance

Much of the course is about the processor itself, so the time that matters most here is processor time, or central processing unit (CPU) time: how long the processor spends running one program. The Iron Law of Performance splits that time into three factors:

```
CPU time = (instructions / program) x (cycles / instruction) x (seconds / cycle)
```

In words: the number of instructions the program executes, times the average cycles per instruction (CPI), times the clock cycle time. The units cancel cleanly, which is a useful sanity check:

```
(instructions / program) x (cycles / instruction) x (seconds / cycle) = seconds / program
```

Note: one source writes the third factor as "seconds/cycles" in its formula and "seconds/cycle" in its explanation. Seconds per cycle is correct; it is the length of one clock cycle, the inverse of the clock frequency.

### What each factor depends on

The lecture figure for this slide shows the three factors side by side, each with the parts of the system that set it. The point of the decomposition is that each factor is controlled by different design decisions, so an architect can reason about them separately.

| Factor | Set by | How |
|---|---|---|
| Instructions per program | Algorithm, compiler | A better algorithm or a smarter compiler does the same work with fewer instructions |
| | Instruction set architecture (ISA) | Simpler instructions do less each, so the program needs more of them |
| Cycles per instruction | ISA | Simpler instructions generally need fewer cycles each |
| | Processor design | The same ISA can be implemented to spend fewer cycles per instruction; later lessons cover several such techniques |
| Clock cycle time | Processor design | A design that does less work per cycle can use a shorter cycle |
| | Circuit design, transistor physics | Faster circuits and better transistors finish the same per-cycle work in less time |

Computer architecture works mostly on two levers: the ISA and the processor design. The other levers sit mostly outside computer architecture.

### Tradeoffs

The factors are not independent: a design choice that improves one usually worsens another.

- ISA: a complex instruction set needs fewer instructions, but each takes more cycles. A simple instruction set needs more instructions, each taking fewer cycles.
- Processor design: a shorter clock cycle usually means each instruction needs more cycles, because each cycle does less. A longer clock cycle lets each instruction finish in fewer cycles.

Improving one factor tends to worsen another. A good design does not maximize any single factor; it balances them so the product, CPU time, is as small as possible.

### Quiz

**Quiz:** A program executes 3 billion instructions. The processor spends 2 cycles on each instruction, and its clock runs at 3 gigahertz (GHz), that is 3 x 10^9 cycles per second. What is the program's execution time?

**Answer:** 2 seconds. Apply the law factor by factor:

1. Instructions per program: 3 x 10^9.
2. Cycles per instruction: 2, so total cycles = 3 x 10^9 x 2 = 6 x 10^9 cycles.
3. Seconds per cycle: 1 / (3 x 10^9 cycles per second).
4. CPU time = 6 x 10^9 cycles / (3 x 10^9 cycles per second) = 2 s.

The instruction count and the clock frequency are both 3 x 10^9, so they cancel, and the answer is just the CPI in seconds. The numbers are convenient.

## Iron Law for unequal instruction times

The basic Iron Law multiplies instruction count by a single CPI value, which assumes every instruction takes the same number of cycles. Real programs mix instruction types that do not: a branch may take 4 cycles while an integer add takes 1. One CPI for the whole program then has to be built from the parts.

### The generalized formula

Split the program by instruction type, count the cycles for each type, add them up, and only then convert cycles to seconds:

```
CPU time = ( sum over types i of IC_i x CPI_i ) x (time per cycle)
```

- `IC_i` is the instruction count (IC) for type i, the number of instructions of that type the program executes.
- `CPI_i` is the cycles per instruction for type i.
- The sum is the total number of cycles the program needs. Multiplying by time per cycle (the inverse of the clock frequency) gives seconds.

The basic Iron Law is the special case where every `CPI_i` is the same. Dividing the sum by the total instruction count gives the program's average CPI, which is what the single-CPI form was using all along.

### Worked example

**Quiz:** A program executes 50 billion instructions on a 4 GHz processor:

| Type | Count | CPI |
|---|---|---|
| Branch | 10 billion | 4 |
| Load | 15 billion | 2 |
| Store | 5 billion | 3 |
| Integer add | the rest | 1 |

What is the execution time?

**Answer:** 26.25 s. Step by step:

1. Integer adds are the remainder: 50 - 10 - 15 - 5 = 20 billion.
2. Cycles per type:
   - branches: 10 x 10^9 x 4 = 40 x 10^9
   - loads: 15 x 10^9 x 2 = 30 x 10^9
   - stores: 5 x 10^9 x 3 = 15 x 10^9
   - integer adds: 20 x 10^9 x 1 = 20 x 10^9
3. Total cycles: 40 + 30 + 15 + 20 = 105 x 10^9.
4. Time per cycle at 4 GHz is 1 / (4 x 10^9) s.
5. CPU time = 105 x 10^9 / (4 x 10^9) = 105 / 4 = 26.25 s.

As a check, the average CPI is 105 / 50 = 2.1, and 50 x 10^9 x 2.1 / (4 x 10^9) gives the same 26.25 s. Branches are a fifth of the instructions but 40 of the 105 billion cycles. Assuming a CPI of 1 for every instruction would give 12.5 s, less than half the true 26.25 s.

## Amdahl's Law

Amdahl's Law answers a narrow question: if an enhancement speeds up only part of a program, what is the speedup of the whole program?

```
overall speedup = 1 / ((1 - frac_enh) + frac_enh / speedup_enh)
```

| Term | Meaning |
|---|---|
| `frac_enh` | fraction of the original execution time affected by the enhancement |
| `1 - frac_enh` | fraction of the original execution time left unchanged |
| `speedup_enh` | speedup of the enhanced part on its own |

The denominator is the new execution time as a fraction of the old one. The untouched part still takes `1 - frac_enh` of the original time; the enhanced part shrinks from `frac_enh` to `frac_enh / speedup_enh`. Inverting gives old time over new time, which is the overall speedup.

### The fraction must be a fraction of time

`frac_enh` is a share of the original execution time. It is not a share of instructions, cycles, lines of code or anything else that happens to be easy to count. If a change is described in another quantity, first convert it into execution time before and after the change, then apply the law (or skip the law and compare the two times directly). The quiz below is built to catch exactly this mistake.

### Quiz

A program runs 50 billion instructions on a 2 GHz processor. This is the same mix as the previous topic's worked example, at 2 GHz instead of 4 GHz, so the old average CPI of 2.1 carries over. The instruction mix, as a share of instructions:

| Type | % of instructions | CPI |
|---|---|---|
| INT | 40% | 1 |
| BRANCH | 20% | 4, improved to 2 |
| LOAD | 30% | 2 |
| STORE | 10% | 3 |

**Quiz:** What is the overall speedup when BRANCH CPI drops from 4 to 2?

**Answer:** 1.24. Use the Iron Law (CPU time = instruction count x CPI x seconds per cycle). The average CPI is the weighted sum of the per-type CPIs:

- Old CPI: 0.4 x 1 + 0.2 x 4 + 0.3 x 2 + 0.1 x 3 = 0.4 + 0.8 + 0.6 + 0.3 = 2.1
- New CPI: 0.4 x 1 + 0.2 x 2 + 0.3 x 2 + 0.1 x 3 = 0.4 + 0.4 + 0.6 + 0.3 = 1.7
- Old time: 50 x 10^9 x 2.1 / (2 x 10^9) = 52.5 s
- New time: 50 x 10^9 x 1.7 / (2 x 10^9) = 42.5 s
- Speedup: 52.5 / 42.5 = 2.1 / 1.7 = 1.235, about 1.24

The instruction count and the clock appear in both times and cancel, so only the CPIs matter.

The tempting shortcut is to plug the 20% straight into Amdahl's Law with `speedup_enh` = 4/2 = 2:

```
1 / ((1 - 0.2) + 0.2 / 2) = 1 / 0.9 = 1.111
```

This is wrong. Branches are 20% of the instructions, but each takes 4 cycles, so they account for 0.8 of the 2.1 cycles per average instruction, or 0.8 / 2.1 = 38.1% of the execution time. With the correct fraction, Amdahl's Law agrees with the Iron Law:

```
1 / ((1 - 0.381) + 0.381 / 2) = 1 / (0.619 + 0.1905) = 1 / 0.8095 = 1.235
```

The law works fine. It just needs the input it asked for.

## Implications of Amdahl's Law

The formula from the previous topic, overall speedup = 1 / ((1 - `frac_enh`) + `frac_enh` / `speedup_enh`), has a consequence that shapes most design decisions: the size of the fraction you improve matters more than how much you improve it.

### Two enhancements compared

The lecture slide sets up two candidate enhancements and runs each through the formula.

| Enhancement | What it does | Calculation | Overall speedup |
|---|---|---|---|
| 1 | 20x faster on 10% of execution time | 1 / ((1 - 0.1) + 0.1/20) = 1 / (0.9 + 0.005) = 1 / 0.905 | 1.105 |
| 2 | 1.6x faster on 80% of execution time | 1 / ((1 - 0.8) + 0.8/1.6) = 1 / (0.2 + 0.5) = 1 / 0.7 | 1.43 |

Enhancement 1 has the far more impressive local number and loses anyway. The 90% of time it leaves untouched still has to run at the old speed, and that term dominates the denominator. Enhancement 2 is modest, but it shrinks most of the program.

### The limit of a small fraction

Push Enhancement 1 to its extreme and make the 10% infinitely fast. The term 0.1/infinity goes to 0, so:

```
speedup = 1 / ((1 - 0.1) + 0) = 1 / 0.9 = 1.111
```

Even an infinite speedup on 10% of the time delivers 11.1% overall, still below Enhancement 2's 1.43. In general, the ceiling for any enhancement is 1 / (1 - `frac_enh`), set entirely by the part you did not touch. The infinity case is a limiting argument, not a plan. A 20x speedup on anything is already hard to build.

### Make the common case fast

The takeaway all three sources agree on: make the common case fast. Spend design effort on the component that occupies the largest share of execution time, because that share caps what any improvement can achieve. A small gain on a large fraction beats a large gain on a small fraction.

### Quiz: choosing among improvements

This quiz differs from the previous topic's Amdahl quiz in one way that matters: the percentages are now shares of execution time, not shares of instructions, so they can go straight into the formula as `frac_enh`.

| Instruction type | % of execution time | CPI |
|---|---|---|
| INT | 40% | 1 |
| BRANCH | 20% | 4 |
| LOAD | 30% | 2 |
| STORE | 10% | 3 |

The clock frequency is 2 GHz.

**Quiz:** Which single improvement gives the best overall speedup?
(a) Reduce BRANCH CPI from 4 to 3.
(b) Raise the clock from 2 GHz to 2.3 GHz.
(c) Reduce STORE CPI from 3 to 2.

**Answer:** (b), raising the clock. Work each option through Amdahl's Law:

- (a) BRANCH covers 20% of time, and its speedup is 4/3 = 1.333. Then 0.2 / 1.333 = 0.15, so speedup = 1 / (0.8 + 0.15) = 1 / 0.95 = 1.05.
- (b) The clock affects every cycle, so `frac_enh` = 1 and `speedup_enh` = 2.3/2 = 1.15. Then speedup = 1 / ((1 - 1) + 1/1.15) = 1.15.
- (c) STORE covers 10% of time, and its speedup is 3/2 = 1.5. Then 0.1 / 1.5 = 0.0667, so speedup = 1 / (0.9 + 0.0667) = 1 / 0.9667 = 1.034.

The clock change is the smallest local improvement of the three (15%, against 33% and 50% for the CPI changes), and it wins because it applies to 100% of execution time, against 20% for BRANCH and 10% for STORE. This is the common-case rule applied to a concrete menu of options.

## Lhadma's Law

Lhadma's Law is Amdahl's name spelled backwards, and it reads as the joking counterpart to Amdahl's Law. Amdahl's Law says to make the common case fast. Lhadma's Law adds the corollary: while doing so, do not slow the uncommon case down too much. An optimization that speeds up most of the execution time at the expense of the rest can lose more than it gains.

### Worked example

An enhancement speeds up 90% of the original execution time by 2x. As a side effect, the remaining 10% becomes 10x slower.

Amdahl's Law handles both parts if each fraction of the original execution time is divided by its own speedup. A 10x slowdown is a speedup of 1/10.

| Part | Fraction of original time | Speedup | New time (fraction / speedup) |
|---|---|---|---|
| Common case | 0.9 | 2 | 0.9 / 2 = 0.45 |
| Uncommon case | 0.1 | 1/10 | 0.1 / (1/10) = 1.0 |

The new execution time is 0.45 + 1.0 = 1.45 times the original, so the overall speedup is:

```
speedup = 1 / (0.1/(1/10) + 0.9/2)
        = 1 / (1 + 0.45)
        = 1 / 1.45
        = 0.69, about 0.7
```

A speedup below 1 is a net slowdown. The program now takes 45% longer than before, so performance drops to about 0.69 of the original, a loss of about 31%, even though 90% of the original time got twice as fast.

### The limit

Make the common case infinitely fast and the result is still no gain. Its term goes to 0.9 / infinity = 0, but the slowed 10% alone now takes 0.1 / (1/10) = 1.0, exactly the original total time. The overall speedup caps at 1 / 1 = 1. Hurting a 10% slice by 10x erases any possible improvement to the other 90%.

The practical reading: when evaluating a change aimed at the common case, account for what it does to everything else, because a small fraction with a large slowdown can dominate the new execution time.

## Diminishing returns and lesson outro

The law of diminishing returns is the last consequence of Amdahl's Law in this lesson. If you keep speeding up the same part of a program, each round of work buys less overall speedup than the one before. The reason is mechanical: every improvement shrinks that part's share of execution time, and Amdahl's Law scales the benefit by that share.

### Worked example: three processor generations

The lecture figure splits the execution time of a Gen 1 processor into two phases, purple and blue, each about half of the total. Gen 2 and Gen 3 each speed up only the blue phase by 2x; the purple phase is untouched. In text form, with Gen 1 time normalized to 1:

| Generation | Purple time | Blue time | Total time | Blue share of total | Speedup over previous generation |
|---|---|---|---|---|---|
| Gen 1 | 0.5 | 0.5 | 1.0 | 1/2 | (baseline) |
| Gen 2 | 0.5 | 0.25 | 0.75 | 1/3 | 1.33 |
| Gen 3 | 0.5 | 0.125 | 0.625 | 1/5 | 1.2 |

Gen 2 over Gen 1, with the blue fraction of execution time (`frac_enh`) at 0.5 and its speedup (`speedup_enh`) at 2:

```
speedup = 1 / ((1 - 0.5) + 0.5/2)
        = 1 / (0.5 + 0.25)
        = 1 / 0.75
        = 1.33
```

For Gen 3, `frac_enh` must be measured against Gen 2's execution time, not Gen 1's. In Gen 2 the blue phase takes 0.25 of a 0.75 total, so its share is 0.25 / 0.75 = 1/3:

```
speedup = 1 / ((1 - 1/3) + (1/3)/2)
        = 1 / (2/3 + 1/6)
        = 1 / (5/6)
        = 1.2
```

The direct check agrees: 0.75 / 0.625 = 1.2. The same 2x effort on the same phase dropped from a 1.33x gain to a 1.2x gain. Another round starts with blue at 1/5 of Gen 3's time and yields 1 / (4/5 + (1/5)/2) = 1 / (4/5 + 1/10) = 1.11, leaving blue at 1/9 of the time. Followed far enough, the generation-over-generation speedup approaches 1, because the purple phase, which nobody touched, ends up being nearly all of the time. The lecture figure shows this: across generations the blue portion shrinks while the purple portion stays the same size, so the total shrinks by less each time.

### Why the effort also gets worse

The arithmetic understates the problem. The first improvement to a component is usually the easy one; later improvements to the same component cost more design effort and money for the shrinking gain above. At some point the untouched purple phase is the cheaper and larger target.

### What to do about it

Every generation, reassess which component dominates execution time now, rather than continuing to optimize the one that dominated last time. This is "make the common case fast" applied repeatedly, with the understanding that the common case moves as you improve it.

### Lesson outro

The lesson has covered how to measure and compare performance. Its broader point is that improving overall performance is a balancing act: speed up one aspect of the design while limiting the harm to the others. The next lesson moves on to techniques for improving performance and efficiency, starting with pipelining, one of the most widely applicable.
