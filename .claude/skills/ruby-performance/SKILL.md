---
name: ruby-performance
description: Diagnoses and improves Ruby performance with a measurement-first workflow — profiling (stackprof, Vernier, memory_profiler), benchmarking (benchmark-ips), allocation and GC analysis, YJIT/ZJIT, hot-path idioms, and I/O/database batching. Use when Ruby code is slow or memory-heavy, when benchmarking or profiling, tuning GC or YJIT, or when the user mentions performance, memory, speed, allocations, N+1 or optimization.
---

# Ruby Performance

**Measure first.** Profile the workload, find the dominant cost, change one thing,
re-measure under the same conditions. Micro-optimizing by intuition usually
moves noise, not latency.

## When to use this skill

- A request, job or CLI is slow or uses too much memory;
- Deciding where to optimize (CPU vs. allocations vs. I/O vs. GC);
- Benchmarking two implementations fairly;
- Tuning YJIT, GC or Puma workers/threads;
- Hunting allocations, retained memory, N+1 queries or chatty I/O;
- Reviewing "fast Ruby" idioms before adopting them.

## Golden rules

1. **Profile before optimizing** — no guessing from reading code.
2. **Optimize the dominant cost** (Amdahl): fix the widest stack frame or
   allocation site, then re-profile.
3. **One change at a time**, re-run the same benchmark; a delta inside the
   standard deviation is not a win.
4. **Benchmark production-like**: warmup, real data volume, YJIT on/off as in
   production, the same Ruby version and GC settings.
5. **Algorithm/data structure beats micro-idioms** — `Hash#key?` over
   `keys.include?`, `Set` for membership, `bsearch` on sorted data, one pass
   instead of chained arrays.
6. **Reduce allocations before tuning GC** — GC tuning hides churn; it does not
   remove it.
7. **Track percentiles and memory** (P50/P90/P95/P99, RSS, live slots), not just
   averages.
8. **Keep readability in cold paths** — optimize only code the profiler flags.
9. **Tests stay green** after every change.
10. **Validate in production** with A/B or a load test, not with log timings.

## Signal → tool

| Symptom | Start with |
| --- | --- |
| CPU-bound slowness | `stackprof` `:cpu` or Vernier wall profile |
| Wall time ≫ CPU time (waits) | `stackprof` `:wall`, Vernier, APM traces |
| Allocation churn / GC spikes | `memory_profiler`, `stackprof` `:object`, `GC.stat` |
| Retained memory grows | Vernier retained profile, `memory_profiler` retained |
| JIT not helping | `RubyVM::YJIT.runtime_stats`, `--yjit-stats` |
| GC time/pauses | `GC.stat(:time)`, `GC::Profiler`, Vernier GC track |
| DB-heavy endpoint | `rack-mini-profiler`, `bullet`, APM query counts |

## Workflow

```
Performance Progress:
- [ ] 1. Define the metric: throughput, P95 latency, RSS, allocations/request
- [ ] 2. Reproduce with a representative, production-sized workload
- [ ] 3. Warm up, then profile: stackprof / Vernier / memory_profiler
- [ ] 4. Identify the dominant frame or allocation site
- [ ] 5. Change one thing (algorithm, allocation, query, GC, JIT)
- [ ] 6. Re-run the same benchmark; check std dev and memory
- [ ] 7. Keep the change only if the delta is real; run the test suite
- [ ] 8. Re-profile; repeat until the target metric is met
- [ ] 9. Document the before/after numbers and the environment
```

## Common wins

| Problem | Fix |
| --- | --- |
| Repeated string literals | `# frozen_string_literal: true`, shared constants |
| `map { }.select { }.map { }` | `filter_map`, single pass, lazy enumerator |
| `h.keys.include?(k)` | `h.key?(k)` |
| `arr.select { }.first` | `arr.detect { }` |
| `arr + other` / string `+` in a loop | `concat` / `<<` / `join` |
| String keys in a hot hash | Symbols (measure: pointer vs. char compare) |
| `OpenStruct` | `Struct`/`Data` or a Hash |
| N+1 queries | `includes`/`preload`, `select` columns, `pluck` |
| `Model.all.each` over a big table | `find_each` / `find_in_batches` |
| Unbounded collections | Batch, stream, `each_line`, lazy |
| YJIT off in production | Enable it; tune `--yjit-mem-size` |
| Short-lived JIT workers | Keep workers alive longer; reduce churn |

## Detailed references

Load only what the task needs:

- **Benchmarking, profiling tools and methodology** → [references/measuring-and-profiling.md](references/measuring-and-profiling.md)
- **Allocations, retained memory, GC tuning, allocators, CoW** → [references/memory-and-gc.md](references/memory-and-gc.md)
- **Hot-path idioms: methods, blocks, arrays, hashes, strings, regex** → [references/hot-paths-and-idioms.md](references/hot-paths-and-idioms.md)
- **YJIT/ZJIT, flags, memory budgets, Puma/jemalloc deployment** → [references/jit-and-deployment.md](references/jit-and-deployment.md)
- **I/O, serialization, HTTP, databases, batching, caching** → [references/io-and-databases.md](references/io-and-databases.md)

## Version notes

- This project targets Ruby ≥ 3.1: `filter_map` is available; `Data.define`
  needs 3.2+; Vernier needs 3.3+.
- **YJIT is opt-in in CRuby** (`--yjit` or `RUBY_YJIT_ENABLE=1`). Rails 7.2+ on
  Ruby 3.3+ enables it automatically; outside Rails, enable it explicitly.
- **ZJIT** is the new experimental JIT in Ruby 4.0 (`--zjit`); the release
  advises against production use.
- GC defaults and environment variables vary by Ruby version — confirm against
  your interpreter before tuning.

## Verification

- `bundle exec rspec` stays green.
- The benchmark delta exceeds the measurement error and is reproducible.
- Memory is compared on both allocated and retained metrics.
- Report before/after numbers with the exact flags (Ruby version, YJIT on/off,
  GC env vars, workload size).

## Sources

- Ruby 4.0 release notes: <https://www.ruby-lang.org/en/news/2025/12/25/ruby-4-0-0-released/>
- YJIT documentation: <https://docs.ruby-lang.org/en/master/jit/yjit_md.html>
- Ruby GC documentation: <https://docs.ruby-lang.org/en/master/GC.html>
- Ruby manual (GC environment variables): <https://github.com/ruby/ruby/blob/master/man/ruby.1>
- Tuning Rails for deployment: <https://guides.rubyonrails.org/tuning_performance_for_deployment.html>
- benchmark-ips: <https://github.com/evanphx/benchmark-ips>
- stackprof: <https://github.com/tmm1/stackprof>
- Vernier: <https://github.com/jhawthorn/vernier>
- memory_profiler: <https://github.com/SamSaffron/memory_profiler>
- fast-ruby idioms: <https://github.com/fastruby/fast-ruby>
- Production performance lessons: <https://www.cleansystemsconsulting.com/blog/ruby-performance-tips-i-learned-the-hard-way-on-a-production-system>
