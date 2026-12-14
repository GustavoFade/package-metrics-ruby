# Measuring and Profiling

Reference for the `ruby-performance` skill.

## Contents

- [Methodology](#methodology)
- [benchmark-ips](#benchmark-ips)
- [Quick sanity checks](#quick-sanity-checks)
- [stackprof](#stackprof)
- [Vernier](#vernier)
- [memory_profiler](#memory_profiler)
- [GC and allocation counters](#gc-and-allocation-counters)
- [Production profiling](#production-profiling)
- [Benchmarking mistakes](#benchmarking-mistakes)

## Methodology

Before touching code:

1. **Define the metric** — throughput (req/s), latency percentiles, RSS, or
   allocations/request. "Faster" is not a metric.
2. **Reproduce at production scale** — data volume, concurrency, warm caches.
   A benchmark on 100 rows says little about 1M rows.
3. **Warm up** the process (JIT, caches, connection pools) and discard warmup
   samples.
4. **Sample enough** — one run is noise. Use repeated iterations and the
   standard deviation.
5. **Isolate one variable** — Ruby version, YJIT, GC config, dataset size,
   machine.
6. **Compare distributions** — P50/P90/P95/P99, not the mean alone.
7. **Measure memory too** — a faster implementation that doubles RSS may still
   be a regression.

Remember Amdahl's law: optimizing a function that is 5% of total time caps the
possible gain at 5%. Profile first.

## benchmark-ips

The default choice for Ruby microbenchmarks: it auto-selects iterations and
reports iterations/second with a standard deviation.

```ruby
# Gemfile (development/test group)
gem "benchmark-ips"
```

```ruby
require "benchmark/ips"

Benchmark.ips do |x|
  x.config(warmup: 2, time: 5) # seconds; these are the defaults

  x.report("hash key?")     { h.key?(key) }
  x.report("keys.include?") { h.keys.include?(key) }

  x.compare!
end
```

Typical output:

```
hash key?        36.209M (± 2.8%) i/s   (27.62 ns/i)
```

- `i/s` — iterations per second (higher is better).
- `(± x%)` — one standard deviation; large spread = unstable result.
- `compare!` ranks results and marks differences inside the error as
  "same-ish".

Options and tips:

- `warmup:` (default 2s) and `time:` (default 5s) per iteration.
- `iterations: n` repeats warmup + measurement; keep the last result. Useful
  for JIT warmup and tracing runtimes.
- `x.report("name") { |times| ... }` executes the workload `times` times and
  removes harness overhead.
- `x.report("name", "1 + 2")` inserts the string into the loop for the lowest
  overhead.
- `Benchmark.ips_quick(:upcase, :downcase, on: "hello")` for quick comparisons.
- `x.json!("out.json")` when another tool consumes results.

Do not benchmark sub-microsecond operations with realistic code around them and
then generalize: harness overhead and cache effects dominate.

## Quick sanity checks

```ruby
require "benchmark"

elapsed = Benchmark.realtime do
  10_000.times { work }
end
puts "#{elapsed.round(3)}s"
```

`Benchmark.realtime` is fine for a sanity check, not for deciding a 5%
difference. Use benchmark-ips for that.

## stackprof

Sampling call-stack profiler; low overhead, safe to leave at coarse intervals in
production.

```ruby
# Gemfile
gem "stackprof"
```

```ruby
require "stackprof"

StackProf.run(mode: :cpu, out: "tmp/stackprof-cpu.dump") do
  run_workload
end
```

Modes:

| Mode | Measures | Default interval |
| --- | --- | --- |
| `:cpu` | CPU time (SIGPROF) | 1000 µs |
| `:wall` | Wall-clock time (SIGALRM) | 1000 µs |
| `:object` | Object allocations (NEWOBJ) | every allocation |
| `:custom` | User-defined sampling | — |

Analyze:

```bash
stackprof tmp/stackprof-cpu.dump --text --limit 10
stackprof tmp/stackprof-cpu.dump --method 'String#blank?'
stackprof --d3-flamegraph tmp/stackprof-cpu.dump > flamegraph.html
```

For flamegraphs, profile with `raw: true`:

```ruby
StackProf.run(mode: :cpu, raw: true, out: "tmp/profile.dump") { workload }
```

Rack middleware is available for request-level sampling. `ignore_gc: true`
hides separate GC frames (GC time still counts in the profile).

Interpretation: `samples` = times the frame was topmost; `total_samples` =
times it appeared anywhere on the stack. Fix the frame with high samples first.

## Vernier

Next-generation sampling profiler for **Ruby 3.3+** on Unix. Tracks multiple
threads, GVL activity, GC pauses, idle time and allocations.

```ruby
# Gemfile
gem "vernier", "~> 1.0"
```

```bash
vernier run -- ruby script.rb
vernier run --interval 100 --allocation-interval 10 -- ruby script.rb
```

```ruby
require "vernier"

Vernier.profile(out: "time_profile.json") { run_workload }
Vernier.profile(out: "retained.json", mode: :retained) { require "heavy_gem" }
```

- `mode: :wall` (default), `:retained` or `:custom`.
- `interval:` in microseconds; default 500 (200 in middleware).
- `allocation_interval:` samples allocations; 0 disables.
- Retained profiles run a full GC first (`gc: true` default) and size boxes by
  bytes retained, not time.
- Output is Firefox-profiler compatible; view at <https://vernier.prof>, with
  `vernier view`, or with the `profile-viewer` gem.
- Rack middleware `Vernier::Middleware` can be triggered per request with
  `?vernier=true`.

Use Vernier when threads, GVL, GC pauses or wall-vs-CPU split matter; use
stackprof for a fast, familiar CPU/object profile.

## memory_profiler

Reports object and memory allocation, split into **allocated** (during the
block) and **retained** (still alive after the block). Requires Ruby 3.1+.

```ruby
# Gemfile
gem "memory_profiler"
```

```ruby
require "memory_profiler"

report = MemoryProfiler.report do
  run_workload
end

report.pretty_print(
  top: 20,
  scale_bytes: true,
  retained_strings: 10,
  allocated_strings: 10
)
```

Options:

- `top:` — entries shown (default 50).
- `allow_files:` / `ignore_files:` — focus on app code or a gem (String,
  Regexp or array).
- `trace:` — track allocations of specific classes.
- `pretty_print(to_file: ...)` — save the report.

Command line (no code changes):

```bash
ruby-memory-profiler --pretty run -- rubocop --cache false
```

Use allocated counts to find churn and retained counts to find leaks and
caches. A high allocation count with low retention is GC pressure; high
retention is a memory-growth problem.

## GC and allocation counters

```ruby
GC.stat(:count)
GC.stat(:time)             # collector CPU work in ms, not wall-clock pauses
GC.stat(:heap_live_slots)
GC.stat(:heap_free_slots)
GC.stat(:total_allocated_objects)
GC.stat(:total_freed_objects)
GC.stat(:malloc_increase_bytes)
GC.stat(:old_objects)
GC.stat(:old_objects_limit)
```

- `GC.stat` without arguments returns the full hash; `process: true` adds
  process-wide page-pool keys.
- Track **allocations per request/job** with `total_allocated_objects` deltas.
- Track **live slots** across runs to spot retention.
- `GC::Profiler.enable` / `.report` / `.total_time` for GC timing.
- `ObjectSpace.count_objects`, `ObjectSpace.memsize_of`, and
  `ObjectSpace.each_object(Class)` for investigation (costly; not for hot paths).

## Production profiling

- `rack-mini-profiler` — per-request SQL time, query counts, allocations.
- APM/tracing — wall-clock breakdown, external calls, percentiles.
- `bullet` (Rails development) — N+1 and unused eager loading.
- External load testers — A/B changes across equivalent servers; discard warmup
  and compare P95/P99.
- Do not trust Rails log timings for end-to-end latency; they exclude server
  and queue overhead.

## Benchmarking mistakes

| Mistake | Consequence |
| --- | --- |
| No warmup / one run | Measures startup or noise |
| Tiny dataset | Hides N+1, GC and algorithmic costs |
| Different Ruby/YJIT/GC configs | Compares environments, not code |
| Ignoring standard deviation | Celebrates noise |
| Optimizing the second-widest frame | Leaves the dominant cost untouched |
| Benchmarking without GC pressure | Hides allocation regressions |
| Microbenchmark result applied blindly | Context (callsite, types, data) changes the winner |
