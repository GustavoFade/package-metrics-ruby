# Memory and GC

Reference for the `ruby-performance` skill.

## Contents

- [Allocation pressure](#allocation-pressure)
- [Reduce allocations](#reduce-allocations)
- [Retained memory](#retained-memory)
- [GC counters and controls](#gc-counters-and-controls)
- [GC environment variables](#gc-environment-variables)
- [Allocators and fragmentation](#allocators-and-fragmentation)
- [Copy-on-write and workers](#copy-on-write-and-workers)
- [Tuning strategy](#tuning-strategy)

## Allocation pressure

Short-lived objects are cheap individually but expensive at volume: each one
must be allocated, marked and swept. At 500 req/s with 1,000 temporary objects
per request, GC handles **500,000 objects per second**; major GC cycles then
show up as latency spikes.

Measure with `memory_profiler` (allocated vs. retained) and
`GC.stat(:total_allocated_objects)` deltas per request/job.

## Reduce allocations

### Frozen string literals

```ruby
# frozen_string_literal: true

MAX_RETRIES = 3
CONTENT_TYPE = "application/json" # shared, allocated once at load
```

- Without the magic comment, every string literal allocates a new object each
  time the line executes.
- Freezing helps literals compared, matched or stored repeatedly: log formats,
  header values, SQL fragments, constants.
- Freezing does **not** help interpolated or concatenated strings — those
  allocate a new string anyway.
- With the comment, build mutable strings explicitly: `+""`, `String.new`, or
  `dup`.

### String building

```ruby
# bad — O(n²) copying and n allocations
result = ""
rows.each { |row| result += row }

# good — amortized append
result = +""
rows.each { |row| result << row }

# good — one allocation
result = rows.join("\n")
```

Use `<<`/`concat`/`String#join`; avoid `+=` in loops. Adjacent literals and
interpolation are fast for constructing a string once.

### Collections and chains

```ruby
# bad — three arrays
items.map { |i| i.price }.select { |p| p > 0 }.map { |p| p * TAX }

# good — one pass, one array
items.filter_map { |i| taxed_price(i) if i.price > 0 }
```

- `filter_map` (Ruby 2.7+) combines map+select.
- `flat_map` replaces `map { }.flatten`.
- Prefer `sum`, `min_by`, `max_by`, `tally`, `each_with_object` over manual
  accumulator arrays.
- Preallocate when the size is known: `Array.new(n) { |i| build(i) }`.
- Use lazy enumerators for large or infinite pipelines; for small collections
  the lazy wrapper costs more than it saves.
- Avoid `each` + `push` when `map` expresses the same thing.

### Hash keys and symbols

Symbol keys compare by identity; string keys compare characters and may hash
more work. In parsers, routing tables and per-request lookups, symbol keys are
measurably faster. For one-off small hashes, the difference is irrelevant.

### Objects

```ruby
# bad — creation is ~84x slower than a Hash in fast-ruby's benchmark
record = OpenStruct.new(name: "Ada", role: :admin)

# good — Ruby 3.2+
Record = Data.define(:name, :role)

# good — also valid on older Rubies
LegacyRecord = Struct.new(:name, :role, keyword_init: true)
```

Use `Struct`/`Data` for value objects; avoid `OpenStruct` in hot paths. Keep
instance-variable order consistent: Ruby's object shapes make repeated access
faster when creation paths agree.

### Memoization

```ruby
def expensive
  @expensive ||= compute
end

# when the result can legitimately be nil or false
def expensive
  return @expensive if defined?(@expensive)

  @expensive = compute
end
```

Memoize pure, expensive results. Do not memoize unbounded inputs (memory leak)
and invalidate when inputs change.

## Retained memory

Allocated memory is churn; retained memory is what grows RSS. Use:

- `memory_profiler` retained totals and retained strings.
- Vernier `mode: :retained` to see which objects keep the most bytes alive.
- `ObjectSpace.each_object` / `ObjectSpace.memsize_of` for targeted checks.
- Heap dumps (`ObjectSpace.dump_all` or `rbtrace`) when needed.

Common retention causes: unbounded caches, class-level collections, memoized
per-request data on long-lived objects, closures capturing large structures,
listeners never removed, and global registries.

## GC counters and controls

```ruby
GC.stat(:count)                  # minor + major + global collections
GC.stat(:time)                   # collector CPU work (ms), not pause time
GC.stat(:minor_gc_count)
GC.stat(:major_gc_count)
GC.stat(:heap_live_slots)
GC.stat(:heap_free_slots)
GC.stat(:heap_allocated_pages)
GC.stat(:heap_empty_pages)
GC.stat(:total_allocated_objects)
GC.stat(:total_freed_objects)
GC.stat(:malloc_increase_bytes)
GC.stat(:old_objects)
GC.stat(:old_objects_limit)
```

- `GC.start(full_mark: true, immediate_mark: true, immediate_sweep: true,
  global: true)` — forces a collection. Options are implementation/version
  dependent. Never call it in a request path; it is a diagnostic or batch-job
  boundary tool.
- `GC.compact` — compacts the heap to reduce fragmentation; guard with
  `GC.respond_to?(:compact)`. Costs a full heap pass.
- `GC.auto_compact = true` — compacts on every major collection; **degrades
  major-GC performance**, so enable only after measuring fragmentation.
- `GC.config` — CRuby-specific configuration, e.g.
  `GC.config(rgengc_allow_full_mark: false)`.
- `GC.disable` / `GC.enable` — almost never appropriate in long-lived servers;
  reserved for short, allocation-heavy scripts where memory is bounded.
- `GC::Profiler` — GC timing details for investigation, not production.

## GC environment variables

Commonly tuned CRuby variables (defaults vary by version — verify on your
interpreter):

| Variable | Typical default | Effect |
| --- | --- | --- |
| `RUBY_GC_HEAP_GROWTH_FACTOR` | 1.8 | Heap growth per expansion; lower (1.1–1.3) cuts peak memory but increases GC frequency |
| `RUBY_GC_HEAP_INIT_SLOTS` | ~10,000 | Initial heap slots |
| `RUBY_GC_HEAP_FREE_SLOTS` | 65,536 | Free slots targeted after GC |
| `RUBY_GC_MALLOC_LIMIT` | 16 MB | C-allocation threshold for minor GC |
| `RUBY_GC_MALLOC_LIMIT_MAX` | 32 MB | Upper bound for the malloc limit |
| `RUBY_GC_MALLOC_LIMIT_GROWTH_FACTOR` | 1.4 | Growth of the malloc limit |
| `RUBY_GC_OLDMALLOC_LIMIT` | 16 MB | C-allocation threshold for major GC |
| `RUBY_GC_OLDMALLOC_LIMIT_MAX` | 128 MB | Upper bound for the oldmalloc limit |
| `RUBY_GC_HEAP_OLDOBJECT_LIMIT_FACTOR` | 2.0 | Old-object growth factor for major GC |

Guidance:

- Raising malloc limits reduces GC frequency for C-extension-heavy workloads
  (JSON, Nokogiri, protobuf) at the cost of peak RSS.
- Lowering heap-growth factors reduces peak memory but costs more GC cycles.
- Batch jobs and low-latency APIs want different settings.
- Change **one** variable, then compare `GC.stat`, P95/P99 and RSS against a
  baseline.

## Allocators and fragmentation

- **jemalloc** is widely recommended for multithreaded Ruby servers: it reduces
  fragmentation left by glibc malloc. On Debian/Ubuntu: install `libjemalloc2`
  and preload with `LD_PRELOAD=/usr/lib/x86_64-linux-gnu/libjemalloc.so.2`
  (Rails' generated Dockerfile does this).
- Fallback: `MALLOC_ARENA_MAX=2` limits glibc arenas, reducing RSS but possibly
  slowing allocation.
- Measure RSS (from the OS) as well as Ruby's heap: fragmentation lives outside
  `GC.stat`.

## Copy-on-write and workers

- Forking workers share memory copy-on-write; preloading the app before forking
  (`preload_app!` in Puma) maximizes sharing.
- Only a fraction of memory is shared in practice — adding a process costs more
  than adding a thread.
- Fewer, larger servers share more memory than many small ones.
- Long-lived workers amortize YJIT compilation; aggressive worker recycling can
  cost more in JIT warmup than it saves.
- YJIT uses extra memory for generated code — see
  [jit-and-deployment.md](jit-and-deployment.md).

## Tuning strategy

```
Memory Progress:
- [ ] 1. Baseline: RSS, GC.stat, allocations/request, P95/P99
- [ ] 2. Profile allocations (memory_profiler) and retention (Vernier)
- [ ] 3. Fix obvious churn/leaks in application code first
- [ ] 4. Re-baseline; only then consider allocator/GC tuning
- [ ] 5. Change one env var at a time; measure RSS + latency
- [ ] 6. Keep the change only if the trade-off is documented and stable
```

GC tuning is a trade-off between memory and CPU, not a free win. Application
allocation fixes almost always beat knob turning.
