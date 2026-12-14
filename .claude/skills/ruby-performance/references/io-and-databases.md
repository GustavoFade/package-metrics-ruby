# I/O, Serialization and Databases

Reference for the `ruby-performance` skill.

## Contents

- [File and stream I/O](#file-and-stream-io)
- [Serialization](#serialization)
- [HTTP and external services](#http-and-external-services)
- [Databases and N+1](#databases-and-n1)
- [Batching](#batching)
- [Caching](#caching)
- [Concurrency](#concurrency)
- [Measuring I/O](#measuring-io)

## File and stream I/O

- Stream instead of loading whole files:

```ruby
# bad — entire file in memory
lines = File.read(path).lines

# good — one line at a time
File.foreach(path) do |line|
  process(line)
end

# good — explicit handle and encoding
File.open(path, "r:UTF-8") do |file|
  file.each_line { |line| process(line) }
end
```

- For large or partial reads use `IO#readpartial`/`read` with a buffer size;
  avoid tiny reads in a loop.
- Buffer writes: `File.open(path, "w") { |f| f.write(chunk) }` inside one handle
  rather than reopening per write.
- `StringIO` is convenient for tests and in-memory parsing; a real file/stream
  is better for large data.
- Close handles with blocks; leaked descriptors hurt throughput.
- Use `binread`/`binwrite` for binary data and always specify encodings
  explicitly to avoid conversion overhead.

## Serialization

- Parsing is allocation-heavy: a large JSON payload creates many strings,
  arrays and hashes. Profile with `memory_profiler`.
- `JSON.parse` is the default; `symbolize_names: true` helps lookups but creates
  a symbol for every key — avoid it for unbounded, user-controlled keys, where
  the symbol table can grow without bound.
- Streaming parsers (`Yajl`, `Oj` in streaming mode) bound memory for large
  documents.
- Faster JSON implementations (`Oj`, `Yajl`) can help hot endpoints; benchmark
  with your payload shapes.
- Avoid parse → modify → serialize round-trips when a targeted update is
  possible.
- For internal caches, Marshal is fast but version-fragile and unsafe for
  untrusted data; prefer JSON for portability.

## HTTP and external services

- **Reuse connections** (keep-alive) instead of opening a connection per
  request.
- Set explicit open/read timeouts; a hanging external call dominates wall time.
- Batch or parallelize independent calls, but bound concurrency.
- Avoid N+1 HTTP: one request per item in a loop is the network equivalent of an
  N+1 query.
- Cache idempotent responses with a bounded TTL.
- Measure wall time vs. CPU: if the profiler shows idle/wait frames, the fix is
  I/O, not Ruby.

## Databases and N+1

The classic N+1:

```ruby
# bad — one query per order
orders.each { |order| puts order.user.email }

# good — eager load the association
orders = Order.includes(:user)
orders.each { |order| puts order.user.email }
```

- `includes` chooses preload/eager_load; `preload` always issues a second
  query; `eager_load` uses a LEFT JOIN (useful when filtering on the
  association).
- Eager loading only helps the named associations; calling another lazy method
  inside the loop still queries.
- Watch for false confidence: `includes` does not cover `order.user.recent_activity`.
- Use `bullet` in development and query counts in APM; more than ~20 queries per
  request is worth investigating.

### Select only what you need

```ruby
# bad — every column, including blobs
User.all

# good
User.select(:id, :email)

# good — skips model instantiation
User.pluck(:email)
```

`pluck` is often 3–4x faster than instantiating models for one column, but it
executes immediately and is not chainable. Unselected attributes raise
`ActiveModel::MissingAttributeError`, which surfaces hidden dependencies.

### Indexes and aggregates

- Index columns used in `WHERE`, `JOIN`, `ORDER BY` and uniqueness checks.
- Avoid `COUNT(*)` on huge tables in hot paths; use counter caches or
  approximate counts.
- Prefer database aggregation (`GROUP BY`, `SUM`) over loading rows to Ruby.
- Keep transactions short; long transactions hold locks and bloat MVCC.

## Batching

```ruby
# bad — 500k rows in memory, major GC pressure
User.all.each { |user| process(user) }

# good — bounded batches
User.find_each(batch_size: 1_000) { |user| process(user) }

# good — when ordering inside batches matters
User.find_in_batches(batch_size: 5_000) do |users|
  users.each { |user| process(user) }
end
```

- `find_each` orders by primary key and **ignores your `order`**; use
  `find_in_batches` if you need different ordering.
- Batch inserts/updates (`insert_all`, `upsert_all`, multi-row statements)
  instead of one statement per row.
- Stream external APIs the same way: paginate, bound memory, checkpoint
  progress.
- For file exports, write incrementally instead of building one huge string.

## Caching

- Memoize pure computations per object; use a bounded cache per process for
  shared values.
- Cache at the right layer: HTTP caching/CDN, fragment caching (Rails),
  query/result caching, in-process memoization.
- Every cache needs an invalidation strategy and a size bound; unbounded caches
  are memory leaks.
- Cache the expensive part, not the cheap wrapper.
- Measure hit rate; a cache with a low hit rate adds overhead and staleness.

## Concurrency

- Threads release the GVL on I/O: use them for network/database waits.
- CPU-bound work needs processes or Ractors; threads alone will not use
  multiple cores.
- Ractors are available from Ruby 3.0 and still experimental in 3.x; Ruby 4.0
  reduced their internal contention and aims to remove experimental status.
  Use them only with a measured need and a clear isolation boundary.
- Bound every thread pool/queue; unbounded concurrency turns a slow dependency
  into an outage.
- Size DB connection pools to threads × workers, not arbitrarily large.

## Measuring I/O

- `stackprof` `:wall` or Vernier reveals idle/wait frames that `:cpu` hides.
- APM traces show time by external service and query.
- `rack-mini-profiler` shows per-request query count and SQL time.
- Compare CPU time vs. wall time: if wall ≫ CPU, optimize I/O before Ruby.
- Synthetic benchmarks must include realistic I/O latency; a stubbed HTTP call
  benchmarks the stub, not production.
