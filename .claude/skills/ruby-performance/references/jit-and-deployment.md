# JIT and Deployment

Reference for the `ruby-performance` skill.

## Contents

- [YJIT and ZJIT](#yjit-and-zjit)
- [Enabling YJIT](#enabling-yjit)
- [YJIT statistics](#yjit-statistics)
- [YJIT memory budgets](#yjit-memory-budgets)
- [Benchmarking with YJIT](#benchmarking-with-yjit)
- [Puma, threads and workers](#puma-threads-and-workers)
- [Allocator and copy-on-write](#allocator-and-copy-on-write)
- [When not to JIT](#when-not-to-jit)

## YJIT and ZJIT

- **YJIT** is CRuby's production-ready JIT: a lightweight, minimalistic JIT
  using Basic Block Versioning, supported on x86-64/arm64 Linux, macOS, BSD and
  Windows (x64/arm64). It trades **more memory** for faster execution.
- **ZJIT** is the new method-based JIT introduced in Ruby 4.0, intended as
  YJIT's successor. It is enabled with `--zjit` (or
  `RubyVM::ZJIT.enable`), needs a Rust 1.85+ build, and is **faster than the
  interpreter but not yet as fast as YJIT**. The Ruby 4.0 release advises
  against production use.
- `--rjit` was removed in Ruby 4.0.

## Enabling YJIT

YJIT is **disabled by default** in CRuby; enable it explicitly:

```bash
ruby --yjit script.rb
RUBY_YJIT_ENABLE=1 ruby script.rb
```

```ruby
RubyVM::YJIT.enable          # runtime activation
RubyVM::YJIT.enabled?        # => true/false
```

- `RubyVM::YJIT.enable` can run after application boot to avoid compiling
  boot-only code.
- `--yjit-disable` starts with YJIT off even when other `--yjit*` flags are
  present, so it can be enabled later.
- **Rails 7.2+ on Ruby 3.3+ enables YJIT automatically.** Outside Rails, add
  the flag or env var to the process launcher.
- Verify: `ruby --yjit -v` should include `+YJIT`.

## YJIT statistics

```bash
ruby --yjit-stats script.rb          # prints stats after execution (costs time)
ruby --yjit-stats=quiet script.rb    # collect without printing
```

```ruby
RubyVM::YJIT.runtime_stats
```

- `ratio_in_yjit` — percentage of YARV instructions executed by JIT code;
  ideally close to 99%. Requires a stats-enabled build
  (`--enable-yjit=stats`/`dev`); in Ruby 4.0's default build it is no longer
  available.
- Counters include `compiled_iseq_count`, `side_exit_count`,
  `total_exit_count`, `code_region_size`, `yjit_alloc_size`,
  `inline_code_size`, `outlined_code_size`, `code_gc_count`, and `exit_*`
  reasons for side exits. Names are not guaranteed stable across versions.
- High side-exit counts often mean megamorphic call sites or code the JIT
  cannot optimize; profile before restructuring.

## YJIT memory budgets

| Option | Default | Meaning |
| --- | --- | --- |
| `--yjit-mem-size=N` | 128 MiB | Soft budget for compiled code + metadata |
| `--yjit-exec-mem-size=N` | — | Hard limit for executable memory |
| `--yjit-call-threshold=N` | 30 (120 after 40k ISEQs) | Calls before compiling a method |
| `--yjit-cold-threshold=N` | 200k | Global calls before an ISEQ is considered cold |
| `--yjit-code-gc` | off (since 3.3) | Discard old machine code at the memory limit |
| `--yjit-log` | — | Log compilation decisions |

Guidance:

- Monitor `code_region_size + yjit_alloc_size` against `--yjit-mem-size`.
- Raise the budget for large, long-lived apps; lower it under tight memory
  limits.
- Enable YJIT lazily after boot to skip compiling initialization code.
- Keep workers alive longer: frequent restarts can make compilation cost more
  than the JIT saves. Track requests served per process and tune worker-killer
  limits.
- `--yjit-code-gc` allows a lower executable-memory limit, at a small
  performance cost when the limit is reached.

## Benchmarking with YJIT

- Compare interpreter and YJIT with the **same warmup and workload**; JIT needs
  time to compile.
- Measure both throughput and **RSS**; YJIT's memory cost is the trade-off.
- Use a production-like process lifetime. A 200 ms CLI script will not amortize
  compilation.
- Report the exact Ruby version, `--yjit*` flags, GC env vars and workload
  size.

## Puma, threads and workers

- Default Rails/Puma thread count is 3; worker count comes from
  `WEB_CONCURRENCY`.
- **Throughput-first:** one worker per CPU core, then raise threads until
  latency degrades.
- **Latency-first:** fewer threads, ~1.3–1.5 processes per core to cover I/O
  idle time.
- Threads are cheap and release the GVL on I/O; CPU-bound parallelism needs
  processes or Ractors.
- Adding a process costs more memory than adding a thread, even with CoW.
- Keep thread pools and DB connection pools sized consistently.

## Allocator and copy-on-write

- **jemalloc** is highly recommended for multithreaded Ruby servers to reduce
  fragmentation; Rails' generated Dockerfile installs and enables it.
- Fallback: `MALLOC_ARENA_MAX=2` reduces RSS from glibc arenas, potentially at
  a CPU cost.
- `preload_app!` (or equivalent) before forking maximizes copy-on-write sharing.
- Only part of the heap is shared; measure RSS per worker instead of assuming
  CoW savings.
- Fewer, larger servers share more memory per CPU core than many small ones.

## When not to JIT

- Very short-lived processes (one-shot CLIs, cron scripts) — compilation never
  amortizes.
- Hard memory limits where the code cache cannot fit; tune
  `--yjit-mem-size`/`--yjit-exec-mem-size` before disabling.
- Platforms not supported by YJIT (fall back to the interpreter).
- Workloads dominated by I/O waits — JIT does not speed up waiting.

## Measurement

Track throughput plus P50/P90/P95/P99, discard warmup requests, and validate on
production-equivalent hosts with A/B or a load tester. Rails log timings exclude
server overhead and are not a substitute.
