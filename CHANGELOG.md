# Changelog

All notable changes to the mire standard library.

## [2.1.5-beta] - 2026-12-04

### Changed

- **The public names are hierarchical.** Every public function and struct of
  the library is now spelled with `::` between the parts of its name, and no
  public name carries an underscore: `vec::push::i64` was `push_i64`,
  `pal::panic::loc` was `panic_loc`, `pal::sbx::set::root` was
  `set_root`. The rule is mechanical — each `_` of a name became `::` — so a
  name says which namespace it belongs to and a reader can find the rest of
  the family by the prefix. The declarations keep the `::`; the compiler
  normalizes a call to the dotted form it emits.
- **The status report is the version and the entry points.** `mire::status()`
  answers with the version and one entry point per namespace, with a one-line
  help for each; `mire::version()` returns the version on its own. Every path
  it names is one a consumer can call, and the prefix of the path is the
  namespace to load.
- **The macros carry the namespace they belong to.** A macro is a function
  with a `!` at the call, and it follows the rule of the rest of the surface:
  `assert::eq!(actual expected "message")`, `assert::ne!(actual unexpected
  "message")` and `trace::i64!(value)`. The keys of the manifest carry the
  `::` too, quoted, because a bare key of a TOML table does not read a colon
  as part of its name.
- **Handles are slots in a table.** A platform handle is now
  `generation * 65536 + (slot + 1)` over a fixed table, so a stale handle
  fails instead of naming a different resource. `host::handle_block` returns
  an `i64` and zero means failure.
- **A category keeps its short name unless another module claimed it first.**
  `mire::pal::fs` and a package's own `fs` both ask for the short name `fs`.
  The first one loaded keeps it; the other is assigned its canonical path
  (`pal.fs`, `kioto.fs`, ...) and the loader warns about the duplicate. Both
  are reachable: the short form follows load order, and the canonical path
  always names the module it spells.
- **The sandbox root is the directory the program started in.** A program
  that changes directory does not thereby widen the sandbox.
- **The platform calls live in the package that owns them.** The runtime
  bindings stay in `mire::aux::pal`; the categories of `mire::pal` are the
  canonical home.
- **`mire::aux::pal` no longer loads `mire::runtime::math`.** A load claims
  the short name of the module it names, and this module is loaded by nearly
  every program, so it used to take the name `math` away from the packages
  that have a module called `math` before they could claim it themselves. A
  program that wants the numeric services asks for them by name:
  `load mire::runtime::math`.
- **The floating-point helpers are gone from `mire::aux::pal`.**
  `math_abs_f64`, `math_sqrt_f64` and `math_pow_f64` wrapped the runtime's
  floating-point routines and had no callers; the routines themselves live in
  `mire::runtime::math`, which is where a program reaches them now.
- **The library reaches its own modules by their canonical path.** The streams
  and the runtime bindings were reached by their short names, and the short
  name of a module follows the order the modules were loaded in. The platform
  layer has an umbrella module that asks for the same name, so a program that
  loaded `mire::pal` took the name first and the calls failed: `err::print`
  named the error category of the platform layer, and `pal::bytes_alloc` named
  the umbrella, which has no such function. The canonical path always names
  the module it spells, so that is what the library uses now.

### Added

- Processes, their streams and their channels.
- Public keys and detached signatures in the platform layer.

### Fixed

- The platform layer reports the reason for a refusal instead of a bare
  failure.
- `arr::join` returns the string it built.
- The package allowlist names the symbols the platform layer actually
  reaches.
- The tests of the platform layer reach the categories by their canonical
  path, for the same reason the library does.

## [2.1.4-beta] - 2026-11-30

### Added

- **`mire::pal`, the platform layer of the standard library.** A new package
  that holds the bindings to the PAL and to the runtime, one file per category:
  `sbx`, `err`, `backend`, `mem`, `secure`, `root`, `file`, `dir`, `fs`,
  `proc`, `process`, `stdin`, `tty`, `stdio`, `io`, `env`, `socket`,
  `listener`, `unix`, `channel`, `secret`, `pubkey`, `random`, `thread`,
  `time` and `cpu`. Load the categories a program needs:

  ```mire
  load mire::pal::fs
  load mire::pal::proc
  ```

  The namespace is flat on purpose: a category is a namespace, not a directory
  with more namespaces inside it. The package is the canonical home of the
  platform bindings; `mire::aux::pal` stays available for compatibility.

  The bindings follow the shape the PAL documents: handles are opaque
  integers, a call reports failure through its return value, and the reason
  for a failure is read from `pal::err::last()`. A string the PAL owns is
  copied into a managed string and released before the call returns, so the
  caller never has to think about which allocator freed it.

  The categories that the sandbox has a say in - `fs`, `root` and `proc` -
  bring the sandbox controls along, so a program that loads one of them can
  open the scope it needs without naming a second category.

  Two gaps are documented rather than papered over: the secret and public key
  handles are typed structures that the extern ABI cannot carry yet, and a
  thread cannot be started because a Mire closure is not a raw function
  pointer.

### Fixed

- **`vec::unique` returns the distinct elements again.** The runtime extern it
  called was declared without a return type, so the function produced an empty
  vector and indexing it crashed. `unique` now scans in Mire and keeps the
  first-occurrence order, matching `rt_lists_unique`. `vec::remove`,
  `vec::slice` and `vec::clone` moved to Mire alongside it; they keep the
  `[length][data]` layout, allocate once and copy with `rt_memcpy_fast`.
- **The process bindings take their arguments as a vector.** `pal::proc_capture`,
  `pal::proc_capture_in`, `pal::proc_start` and `pal::proc_start_in` in
  `mire::aux::pal` took a bare pointer where the runtime builds the child's
  argument vector out of a `vec[str]`. The prototypes now agree with Kioto's
  for the same C symbols, which is what lets the standard library, Kioto and
  Owl be loaded into the same compilation: one C symbol can only have one
  type, and the compiler now rejects a second declaration that disagrees.
- **`tools/check_extern_types.sh`.** A walk of the packages that are built
  together that reports every C symbol declared with two different signatures,
  so a mismatch is found here instead of at the next build of the package that
  pulls both in.

## [2.1.3-beta] - 2026-11-30

### Fixed

- **PAL bindings share one prototype with Kioto.** `pal::dir_next_name` and
  `pal::random_fill` now take `&mut str` instead of a raw `ptr`. Mire keeps one
  type per symbol name, so when both packages declared the same C function the
  later declaration silently replaced the other and one side was type-checked
  against a prototype it never wrote. The compiler now reports that conflict
  (`E0005`) instead of letting it corrupt the signature table.
- **`pal::env_get` / `pal::env_cwd` use their own bridge.** They call
  `rt_env_get` / `rt_env_cwd` rather than declaring `pal_env_get` /
  `pal_env_cwd`, whose names Kioto already owns with a different type. The
  behaviour is unchanged: the value is copied out of the process environment,
  and an unset variable reads as an empty string.

## [2.1.2-beta] - 2026-11-30

### Added

- **Process bindings.** `pal::proc_start` / `pal::proc_start_in` start a child
  in the background and return a job handle; `pal::proc_poll` reports whether
  the job is still running, `pal::proc_take` collects its output and
  `pal::proc_cancel` stops it. `pal::proc_capture` and `pal::proc_capture_in`
  run a child to completion and return its output.
- **File and directory bindings.** `pal::fs_read_file`, `pal::fs_exists` and
  `pal::fs_is_file` answer questions about the filesystem;
  `pal::dir_root_open`, `pal::dir_open`, `pal::dir_next_name` and
  `pal::dir_close` walk a directory.
- **Environment bindings.** `pal::env_get` reads a variable and `pal::env_cwd`
  returns the working directory.
- **Sandbox bindings.** `pal::sandbox_set_tool_home` and
  `pal::sandbox_set_unsafe` widen what a program may reach.
- **`in::wait`.** Waits for input with a timeout, so a program can block for a
  request instead of spinning on a busy read.

## [2.1.1-beta] - 2026-11-29

### Fixed

- **`vec::slice` miscompiled.** The slice locals were named `first` / `last`,
  which are also exported functions of the same module, and a reassignment
  through such a name bound a fresh local instead of assigning the declared one.
  Slicing a vector crashed at runtime and returned wrong values; the locals are
  now named `lo` / `hi`, the emitted arithmetic is unchanged and the behaviour
  matches the C runtime again.

## [2.1.0-beta] - 2026-11-12

### Added

- **Raw string intrinsics.** `str::push_str`, `str::memcpy` and `str::ptr_add`
  let library code build binary-safe strings without routing every byte through
  a managed concatenation.
- **`vec` sort in Mire.** Quicksort/introsort replaced the insertion-sort path;
  hot operations read the vector header directly and inline the common cases.
- **`status()`** returns the package version, tier and namespace list, so
  `owl export` can verify the library it is packaging.

### Changed

- **PAL bootstrap step 1.** `rt_math_leaf_add` and `rt_math_leaf_mul` are the
  first math symbols served by the bootstrapped PAL layer instead of the old
  C dispatch table.
- **`std/mod.mire` uses local `cons` constants** for `SEL_OUT` / `SEL_ERR`;
  the module no longer depends on a runtime-provided constant pair.

### Removed

- **The C JSON and TOML codecs.** `code/c/json_parser.c`,
  `code/c/toml_parser.c`, `code/mod.mire`, the `[c]` build block and
  `tests/json_test.mire` are gone. `ilogical::format` owns both formats in pure
  Mire, so this package no longer links a C codec or `libm` for it.

### Known limits

- JSON and TOML are provided by `ilogical::format`, not this package. `mire`
  has no codec of its own and does not depend on the old C parsers.

## [2.0.0-beta] - 2026-10-20 (PAL bindings, nested namespaces, `cons` constants)

### Changed

- **`mire::aux::pal` now binds real runtime symbols.** The old file declared
  fictitious `io_write`, `io_read_line`, etc. as C symbols that do not exist, so
  any module that reached it (`bytes`, `map`, `arr`, `result`, `maybe`, `std`)
  failed at link time. Every extern now names a symbol the Avenys runtime /
  PAL C layer actually defines (`rt_io_write`, `rt_io_read_all`,
  `pal_time_monotonic_ns`, ...). PAL symbols (`pal_*`) are preferred over
  runtime symbols (`rt_*`) where one exists.
- **Stream selectors are local `cons`, not `pub const`.** Mire has no
  `pub const`, so `pal::SEL_OUT`/`SEL_ERR`/`SEL_IN` are gone. Each stream
  module defines its own `cons SEL_OUT = 1 :i64` / `cons SEL_ERR = 2 :i64`
  matching the runtime's `rt_io_*` selector convention (1 = stdout,
  2 = stderr, 3 = stdin).
- **`owl.toml` lists namespaces alongside flat aliases.** `alloc = "src/alloc"`,
  `std = "src/std"`, `aux = "src/aux"` are declared so a `load` walk can resolve
  each intermediate segment to a directory. Flat aliases (`vec`, `str`, ...) are
  kept for `load mire::vec`, `load mire::str`, etc.
- **`pal` added to `extern_libs`** so `rt_io_*` / `pal_time_*` link under
  `strict` security mode.
- **`std::flush` uses `out::SEL_OUT` / `err::SEL_ERR`** instead of literal
  stream numbers.

### Added

- **`out::write` / `err::write`** as aliases of `write_n`, matching the `write`
  spelling `in` uses for its counterpart.
- **`vec::binary::search`** backed by the existing `rt_vecs_binary_search`
  runtime function.
- **Time functions in `pal`**: `time_monotonic_ns`, `time_now_ms`,
  `time_now_ns` (wrapping `pal_time_monotonic_ns`, `pal_time_now_ms`,
  `pal_time_now_ns`).
- **Per-directory `owl.toml`** for `alloc`, `aux`, and `aux/macros`, each
  declaring its own `[exports]`.

### Removed

- `pub const SEL_OUT` / `SEL_ERR` / `SEL_IN` from `mire::aux::pal` (not valid
  Mire syntax; the values live in `std::out` / `std::err` instead).

### Requirements

- Avenys with `cons` module-constant support and `rt_io_*` / `pal_time_*`
  runtime symbols.

## [1.2.0] - 2026-09-30 (stdin module renamed to `in`, available() fixed)

### Changed

- **`mire::std::input` is now `mire::std::in`.** `in` is a keyword in the
  language, and the module was named `input` only to dodge that collision, which
  left the third standard stream reading as a category rather than a stream next
  to `out` and `err`. Avenys v4.3.2 ([PR #33](https://github.com/mire-lang/Avenys-rust/pull/33))
  accepts the `in` keyword as a module name, a load path segment and a call head,
  so the collision is gone and the module can be named for what it is.

  This is a breaking change to a public module, hence the minor bump. Nothing
  outside this repository's own tests used `mire::std`, and the module is a day
  old, so the cost is close to zero — but it is a rename, so it is not shipping
  as a patch.

  ```mire
  load mire::std::in

  pub fn main: () {
      set line = in::line()
      out::println(line)
  }
  ```

### Fixed

- **`in::available()` under-reported, so a program could block on a line that
  had already been read.** The runtime checked the OS for input with `poll` and
  never consulted its own buffer. Once `in::line()` had pulled a chunk off the
  descriptor, the buffered remainder was invisible: `available()` reported
  nothing, a reader that trusts it waits, and the bytes it is waiting for are
  already in the process. Availability is now answered from the buffer first,
  and the descriptor only when the buffer is empty. Reaching EOF also had to set
  the flag, or `available()` stayed optimistic forever after the input ended.

### Added

- **22 integration cases** in `tests/std_io.sh`, and
  `out::print_f64_no_newline` / `err::print_f64_no_newline` so a float can be
  written without a trailing newline as an integer already could.

### Removed

- The `input` -> `in` workaround in the CHANGELOG's design notes, and with it the
  claim that the flat aliases needed a local to build. They never did. The
  one-line delegations compile as written; the note described a compiler bug
  that was not reproducible, and the locals it recommended are gone.

### Requirements

- Avenys `v4.3.2` (PR #33) for `rt_io_*` and for the `in` keyword as a name.
  The `dasu` flush fix in the same release is what makes a `dasu` and a stream
  write to one destination interleave in call order.

## [1.1.0] - 2026-09-30 (standard streams)

### Added

- **`mire::std`, the three standard streams.** `load mire::std::out`,
  `load mire::std::err` and `load mire::std::in` expose stdout, stderr and
  stdin as a library module rather than leaving every library to reach for libc:

  ```mire
  load mire::std::out
  load mire::std::err
  load mire::std::in

  pub fn main: () {
      set line = in::line()
      out::print("got: ")
      out::println(line)
      err::println("done")
  }
  ```

  `load mire::std` pulls in all three children for code that prefers the flat
  names (`std::print`, `std::read_line`, `std::flush`, ...). The flat names are
  the same functions, not copies, so the two styles cannot drift apart.

  - `out` / `err`: `print`, `println`, `write_n`, `print_i64`,
    `print_i64_no_newline`, `print_f64`, `print_f64_no_newline`, `flush`,
    `failed`, `clear`, `fd`.
  - `in`: `line`, `byte`, `bytes`, `all`, `available`, `is_tty`.

- **`tests/std_io.sh`, 22 integration cases.** The unit tests in
  `tests/std_io.mire` run inside the harness, so they cannot see the process's
  own streams. This script builds probes against the working tree and asserts on
  what actually reaches the file descriptors, covering: binary round-trip
  byte-exactness with embedded NULs, CRLF handling, `available()` reporting
  buffered bytes rather than hiding them, EOF through every entry point, a NUL
  read as `0` while the end of input reads as `-1`, the two output streams
  carrying their own content and nothing else, byte counts that include the
  newline, stdout and stderr interleaving in call order when they share a
  destination, and `is_tty()` answering for a pipe.

  It resolves the library from the checkout it lives in rather than a global
  install, so it tests the working tree.

- **26 unit tests** in `tests/std_io.mire` covering byte counts, the two output
  streams being genuinely distinct, CRLF handling, and EOF-after-drain through
  both the namespaced and the flat entry points.

### Fixed

- **`in::available()` under-reported, so a program could block on a line that
  had already been read.** The runtime checked the OS for input with `poll` and
  never consulted its own buffer. Once `in::line()` had pulled a chunk off the
  descriptor, the buffered remainder was invisible: `available()` reported
  nothing, a reader that trusts it waits, and the bytes it is waiting for are
  already in the process. Availability is now answered from the buffer first,
  and the descriptor only when the buffer is empty. Reaching EOF also had to set
  the flag, or `available()` stayed optimistic forever after the input ended.

### Design notes

- **The module is `in`, matching the `for`/`find` iterator.** `in` is a keyword,
  so this needed the compiler to accept the keyword as a name in three places:
  the module declaration, the load path, and the head of an expression. It does
  in Avenys `v4.3.2` (PR #33). The alternative was `input`, and it was rejected
  for reading as a category rather than a stream, next to `out` and `err`.
- **Writes go through the C `FILE*`, not the raw descriptor.** A program that
  writes from both a `printf` and a stream write otherwise gets output
  interleaved in the wrong order, because the two paths disagree about where the
  file position is. Routing both through stdio makes them interleave in call
  order. This only works because `dasu` flushes after every call, so stdout is
  never sitting in a buffer while stderr — unbuffered — goes straight out.
- **Writes return the byte count, not `0`/`1`.** A caller that cares about a
  short write — a log line, a pipe — otherwise cannot detect one, and finds out
  later as a truncated line.
- **Reads are binary-safe and never truncate at a NUL.** `bytes(n)` returns
  exactly `n` bytes unless input ends first, `all()` returns what is left, and
  `byte()` returns `-1` at end of input, so EOF is distinguishable from a zero
  byte. Lines drop the trailing newline and a preceding `CR`, so CRLF input does
  not leave a stray `\r` on the value.
- **Requires `rt_io_*` from the compiler runtime** (Avenys `v4.3.2`,
  PR #33). The symbols are `rt_`-prefixed, so the `externs = ["rt_*"]`
  allowlist in `[security]` already covers them and strict mode needs no change.
  It also requires the `dasu` flush fix from the same release: a `dasu` and a
  stream write to one destination interleave in call order only if `dasu`
  actually flushes.

## [1.0.0] - 2026-09-22 (first stable release)

### Added

- Stable macros: `assert_eq!`, `assert_ne!`, `trace_i64!` in `core/macros/checks`.
- Updated `core/vec` and `core/mod` with latest fixes.

### Changed

- Bumped library version to 1.0.0.
- Updated `owl.toml` dependencies and macros sections.

## [0.0.7] - 2026-08-05 (strict security mode)

### Changed

- **Manifest enables `mode = "strict"`** (`owl.toml` `[security]`): mire's core
  uses only `rt_*` externs (declared `lib "c"`), so `externs = ["rt_*"]` and
  `extern_libs = ["c"]` cover every helper. All shipped macros (`assert`, `dbg`,
  `panic`, `unreachable`) are allowlisted, so projects depending on mire keep
  working when they also enable strict mode. No library source changed.

## [0.0.6] - 2026-08-01 (map/vec ownership alignment)

### Changed

- **`mire::map` read-only functions take `&anything`**: `len`, `has`,
  `is::empty`, `get::str/i64`, `keys`, `values::i64`, `entries`, `count`,
  `remove` no longer require a concrete `&map[str anything]` type, so passing a
  map does not move it. `set::str/i64` and `merge` now **return the map**
  (the runtime may reallocate the backing storage — same contract as
  `vec::push`). Added `map::count` (alias for `entries`). Keys and str values
  are declared `&str` because the runtime copies them internally.
- **`mire::vec`**: added `set::i64(v, index, value)` (in-place element write via
  `rt_vecs_set_i64`). `get::str` now takes `&vec[str]` (previously `vec[str]` by
  value, which caused "expects Vector, got Ref" at kioto CLI call sites).
- **`mire::str::from::bool`** now takes `:bool` (was `:i64`) and emits
  `"true"`/`"false"` via `rt_bool_to_string`.
- Updated the Kioto compatibility reference to the current `2.4.3` release.

## [0.0.5] - 2026-07-28 (Runtime ABI alignment)

### Fixed

- Corrected `str::pad::left/right` to accept `&str`, matching the current
  runtime ABI instead of passing a scalar `u8` as a pointer.
- Switched `vec::join` to the canonical `rt_strings_join_list` runtime symbol;
  the old list-prefixed symbol remains only as an Avenys compatibility alias.
- Removed the misleading aggregate-entrypoint claim; consumers load exported
  modules explicitly with `load mire::<module>`.
- Synchronized the package and README version with the current release.
- Updated the Kioto compatibility reference to the current `2.4.1` release.

## [0.0.4] - 2026-07-27 (Kioto 2.4.0 compat)

### Changed

- **Kioto 2.4.1** now required for `vec[str]` → `const char **argv`
  marshaling and the new blocking `proc.spawn(cmd, args)` API.
- `mire::fs` module now uses `pal_dir_next_name` instead of the broken
  `pal_dir_next` FFI declaration. Directory iteration is now safe (no
  struct-return ABI mismatch).
- `mire::proc::spawn(cmd, args)` — now executes without shell (uses
  `pal_proc_create` + `PAL_SPAWN_WAIT`). `args` vector is correctly
  passed as individual argv elements.
- `mire::proc::wait(p)` — now uses handle-based `pal_proc_wait(p.handle)`
  instead of the broken PID-based `pal_proc_wait_pid`.
- `mire::fs::join(dir, name, ext)` — now uses `rt_string_concat` instead
  of shadowed `concat` builtin.
- `mire::fs::dir`, `mire::fs::name`, `mire::fs::ext` — fixed `concat`/`substr`
  builtin shadowing by importing all Kioto modules.

## [0.0.3] - 2026-07-26 (Maybe unwrap::or + Section Comments)

### Added

- **`mire::maybe`** — Added `unwrap::or::i64/str/f64/ptr` nested group for unwrap-with-default.
  All 4 C runtime functions (`rt_maybe_unwrap_or_*`) were already declared but had no
  public API. Added section comments for consistency with other modules.

### Changed

- Verified all 6 modules (vec, map, str, arr, result, maybe) compile and link correctly
  with nested function grouping. No parser bug exists — type keywords (`i64`, `str`, etc.)
  are tokenized as `Ident` by the lexer, so `is_member_name_token` handles them correctly.

## [0.0.2] - 2026-07-26 (Nested Function Grouping)

### Changed

All modules rewritten with the new nested function grouping syntax (`parent::child`
via `pub fn parent: () { pub fn child: ... }`). Every existing function is preserved.

- **`mire::map`** — `get::str/i64`, `set::str/i64`, `is::empty`, `values::i64` now
  use nested grouping. `len`, `has`, `keys`, `remove`, `entries`, `merge` remain standalone.
- **`mire::vec`** — `push::i64/str`, `pop::i64`, `get::i64/str`, `first::i64`, `last::i64`,
  `contains::i64`, `index::i64` now use nested grouping. `len`, `remove`, `clear`, `sort`,
  `reverse`, `unique`, `slice`, `flatten`, `concat`, `join` remain standalone.
- **`mire::arr`** — `first::i64`, `last::i64`, `contains::i64`, `index::i64`, `reverse::i64`
  now use nested grouping. `len`, `join` remain standalone.
- **`mire::str`** — `starts::with`, `ends::with`, `pad::left/right`, `from::i64/bool/f64`,
  `to::i64` now use nested grouping. Added `is::empty`. `replace` stays standalone with
  `replace::first` as flat 3-level.
- **`mire::result`** — `ok::i64/str/ptr`, `err::i64/str/ptr/payload`, `is::ok/err`,
  `unwrap::i64/str/f64/ptr/err::str` now use nested grouping. `unwrap::*::or` stays flat.
- **`mire::maybe`** — already migrated in previous commit.

### Added

- `str::is::empty` — returns true if string has zero length

### Removed

- `io` and `math` module exports from `owl.toml` (deprecated since v3.24.2)

## [0.0.1] - 2026-07-21

### Added

- `mire::vec` — vector operations: push, pop, get, remove, clear, concat, sort, reverse, contains, index, slice, flatten, unique, len
- `mire::map` — map/dict operations: get, set, has, keys, values, remove, merge, len
- `mire::str` — string operations: len, upper, lower, trim, replace, contains, starts_with, ends_with, split, join, substr, repeat, index, from_i64, to_i64
- `mire::maybe` — optional type: some, none, is_some, is_none, unwrap, unwrap_or, free
- `mire::result` — result type: ok, err, is_ok, is_err, unwrap, unwrap_or, free
- `mire::arr` — fixed-size array operations: len, first, last, contains, index_of, reverse, join
## Unreleased

- Added native Mire assertion helpers `assert_eq!`, `assert_ne!`, and
  `trace_i64!`, available through the strict macro allowlist.
