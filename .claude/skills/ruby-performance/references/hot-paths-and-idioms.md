# Hot-Path Idioms

Reference for the `ruby-performance` skill. Ratios below come from
[fast-ruby](https://github.com/fastruby/fast-ruby) (Ruby 4.0.x runs) and are
**directional**: context, Ruby version, data shape and YJIT change the winner.
Benchmark your own case before adopting an idiom.

## Contents

- [Method dispatch and blocks](#method-dispatch-and-blocks)
- [Arrays](#arrays)
- [Hashes](#hashes)
- [Enumerable](#enumerable)
- [Strings](#strings)
- [Regular expressions](#regular-expressions)
- [Objects and value types](#objects-and-value-types)
- [Algorithm first](#algorithm-first)

## Method dispatch and blocks

| Slower | Faster | Note |
| --- | --- | --- |
| Getter/setter methods | `attr_accessor` | ~1.14x |
| `send(:name)` | `call` on a proc | ~1.42x |
| `method_missing` | `define_method` / explicit method | ~2x vs. `call` |
| `module_eval` with a string | `define_method` | ~7x |
| Delegated/forwarded call | Direct call | ~1.2–2.5x |
| `&method(:foo)` | Normal call | ~2.2x |
| Splat arguments | One array argument | ~86x |
| `block.call` | `yield` | ~1.4x |
| Explicit block | `Symbol#to_proc` | ~1.1x |

Guidance:

- Avoid `method_missing` in hot paths; define methods or use
  `define_method`.
- Use `yield` for internal iteration; `block.call` is fine when the block must
  be stored or passed around.
- Splatting is convenient but allocates; accept an array/parameter object when
  the call is hot.
- `respond_to?` beats `begin/rescue NoMethodError` for control flow (~8x).

## Arrays

| Slower | Faster | Note |
| --- | --- | --- |
| `arr.insert(0, x)` | `arr.unshift(x)` | ~221x |
| `arr + other` | `arr.concat(other)` | ~244x; mutates |
| `arr.shuffle.first` | `arr.sample` | ~28x |
| `arr.select { }.first` | `arr.detect { }` | ~6.6x |
| `arr.select { }.last` | `arr.reverse.detect { }` | ~43x |
| `arr.find { }` on sorted data | `arr.bsearch { }` | Requires sorted input |
| `arr.count` | `arr.length` / `arr.size` | ~1.3x |
| `(0...n).map { }` / `n.times.map` | `Array.new(n) { |i| }` | ~1.5–2.4x |
| `arr.sort` | `arr.sort_by` (with `Symbol#to_proc`) | ~3.5x |
| `arr.sort_by { -x }` | `arr.sort.reverse` | ~2.4x |
| `arr.map { }.flatten` | `arr.flat_map { }` | ~2.4x |
| `arr.sort_by { }.first` | `arr.min_by { }` | ~1.2x |

Also: `size`/`length` are O(1); `count` may walk the array. `shift`/`unshift`
on the front are O(n); prefer a queue/index or `pop`/`push` when possible.

## Hashes

| Slower | Faster | Note |
| --- | --- | --- |
| `h.keys.include?(k)` | `h.key?(k)` | ~1000x |
| `h.values.include?(v)` | `h.value?(v)` | ~1.15x |
| `h.values.select { !v.nil? }` | `h.values.compact` | ~16–23x |
| `h.merge(other)` (in place OK) | `h.merge!(other)` | ~2.5x |
| `h.merge!(k: v)` for one key | `h[k] = v` | ~2.2x |
| `h.fetch(k, expensive_default)` | `h.fetch(k) { expensive_default }` | ~1.5x; block is lazy |
| `keys.map { |k| h[k] }` | `h.values_at(*keys)` | ~2x |
| Manual select/slice | `h.slice(*keys)` | ~2–8x |
| `h.sort.to_h` | `h.sort_by { }.to_h` | ~2.7x |
| `h[k]` (hot, known key) | — | `fetch` is ~1.2–2x slower; choose by semantics |

Guidance:

- `key?`/`value?` are O(1); `keys` allocates and `include?` scans.
- `fetch` protects against missing keys; in a hot path where absence is
  impossible, `[]` may be faster. Do not trade correctness for this unless
  measured.
- Symbol keys compare by identity; string keys compare characters.
- `Hash#compare_by_identity` where object identity is the intended key.
- `dig` is convenient for nested access and avoids intermediate nil checks;
  its speed is close to chained `[]`.

## Enumerable

| Slower | Faster | Note |
| --- | --- | --- |
| `for x in arr` | `arr.each` | ~1.2x |
| `each` + `push` | `map` | ~1.6x |
| `map` + `select` + `map` | `filter_map` / single pass | One array |
| `reverse.each` | `reverse_each` | ~1.1x |
| `inject { |a, b| a + b }` | `inject(:+)`, then `sum` | Symbol form ~45x over block; `sum` fastest |
| `sort_by { }.first` | `min_by { }` | ~1.2x |
| Manual tally | `tally` | One pass |
| Unbounded pipeline | `lazy` | For large/infinite sources |

- `filter_map { |x| transform(x) if condition(x) }` combines map+select.
- `each_with_object` avoids separate accumulators and repeated hash creation.
- Lazy enumerators remove intermediate arrays but add per-element overhead;
  measure for small collections.
- `sum`, `min_by`, `max_by`, `tally`, `group_by`, `partition` are implemented in
  C and usually beat hand-written loops in readability and speed.

## Strings

| Slower | Faster | Note |
| --- | --- | --- |
| `s + t` in a loop | `s << t` / `concat` / `join` | `+` ~2.3x slower |
| `s.downcase == t.downcase` | `s.casecmp(t).zero?` | ASCII-only caveat; `casecmp?` is slightly slower |
| `s =~ /\Aprefix/` | `s.start_with?("prefix")` | ~2.8x |
| `s =~ /suffix\z/` | `s.end_with?("suffix")` | ~2.8x |
| `s[0, n] == prefix` | `s.start_with?(prefix)` | ~2.3–3.9x |
| Repeated literal allocation | `# frozen_string_literal: true` | One shared object |
| Repeated identical strings | `-"literal"` / `String#-@` | Deduplication |

- Use `\A`/`\z` (not `^`/`$`) for whole-string anchors.
- Build output with `<<`/`join`; interpolation allocates once, which is fine for
  a single construction.
- `String#split` allocates every piece; use `each_line`/`byteslice` or a limit
  when scanning large input.

## Regular expressions

- Compile once: a regex literal is cached, but a dynamically built regex inside
  a loop is not. Store it in a constant.
- Use `match?` when you only need a boolean — it avoids allocating `MatchData`.
- Prefer `start_with?`/`end_with?`/`include?` over regex for simple checks.
- Avoid catastrophic backtracking: anchor patterns, avoid nested quantifiers,
  and check with a large input.
- `Regexp.timeout =` (Ruby 3.2+) bounds regex execution; useful for
  user-supplied patterns.

## Objects and value types

- `attr_accessor`/`attr_reader` over hand-written getters/setters.
- `Struct`/`Data` over `OpenStruct`: creation and access are much faster
  (`OpenStruct` creation ~84x slower than a Hash in the benchmark).
- `Date.iso8601` over `Date.parse` when the format is known (~3x).
- Construct `BigDecimal` from numeric values rather than strings on current
  CRuby (~1.3–1.8x).
- Constants over recomputing literals; a constant is one object referenced many
  times.
- Avoid `Object#freeze` on objects you then mutate (raises) and avoid deep
  freezing large structures at runtime.

## Algorithm first

Idioms matter only after the algorithm is right:

| Need | Use |
| --- | --- |
| Membership in a collection | `Set` or Hash key, not `Array#include?` in a loop |
| Lookup by key | Hash, not `find` over an array |
| Sorted searches | `bsearch` / binary search |
| Top-N | `min_by`/`max_by`/partial sort, not full sort |
| Grouping | `group_by` / `tally` |
| Deduplication | `uniq` / Hash, not nested loops |
| Repeated expensive result | Memoize or cache with bounded keys |

An O(n²) loop with "fast" idioms loses to an O(n) hash lookup. Profile, then
fix the complexity.
