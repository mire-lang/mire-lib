# mire v2.1.5-beta

Standard library for the [Mire](https://github.com/mire-lang) programming language.

## Modules

| Module | Description |
|--------|-------------|
| `mire::std` | Standard streams: `in` (stdin), `out` (stdout), `err` (stderr) |
| `mire::vec` | Vector operations (`push::i64`, `get`, `set`, `len`, `sort`, `binary::search`, etc.) |
| `mire::map` | Map/dictionary operations (`get::i64`, `set::i64`, `has`, `keys`, `values`, `count`) |
| `mire::str` | String operations (`len`, `upper`, `lower`, `split`, `join`, `pad`, `from::bool`, etc.) |
| `mire::maybe` | Optional handles (`some`, `none`, `is`, `unwrap`, `unwrap::or`, `free`) |
| `mire::result` | Result handles (`ok`, `err`, `is`, `unwrap`, `unwrap::or`, `free`) |
| `mire::arr` | Fixed-size array operations (`new`, `get`, `set`, `len`) |
| `mire::bytes` | Raw byte buffers and binary framing (`alloc`, `get::u8`, `set::u8`, `to::str`, ...) |
| `mire::pal` | The platform layer: `sbx`, `err`, `mem`, `secure`, `root`, `file`, `dir`, `fs`, `proc`, `stdin`, `tty`, `stdio`, `io`, `env`, `socket`, `listener`, `unix`, `channel`, `secret`, `pubkey`, `random`, `thread`, `time`, `cpu` |
| `mire::aux::pal` | Older flat bindings to the same platform layer (`rt_io_*`, `pal_time_*`, ...) |

## Usage

```toml
# owl.toml
[dependencies]
    mire = "2.1.5-beta"
```

```mire
load mire::vec
load mire::map

pub fn main: () {
    set v = [] :vec[i64] mut
    set v = vec::push::i64(v 42)
    set n = vec::len(v)
    use dasu(n) // "1"

    set m = [] :map[str i64] mut
    set m = map::set::i64(m "key" 100)
    set val = map::get::i64(m "key")
    use dasu(val) // "100"
}
```

## Status

The package reports what it offers:

```mire
load mire
use dasu(mire::status())
```

```
Library: mire
Version: 2.1.5-beta
Entry points:
  mire::vec::push::i64          append a value to a vector
  mire::map::set::i64           write a value under a key
  ...
```

Each path is the canonical one, and the prefix of the path is the namespace
to load: `mire::pal::fs::exists` is reached by `load mire::pal::fs`. The
listing names the functions, not the macros, because a macro is invoked by
its bare name (`assert!(...)`) and has no path.

`mire::version()` returns the version on its own.

## Design

- **Nested function grouping**: `push::i64`, `get::i64`, `set::i64` — type suffixes for polymorphic operations. Overloads live under their type: `vec::pop::i64(...)`, `vec::with::capacity::i64(...)`.
- **Module constants use `cons`**: Mire has no `pub const`; each stream module defines its own local `cons SEL_OUT = 1 :i64` / `cons SEL_ERR = 2 :i64` (matching the runtime's `rt_io_*` selector convention: 1 = stdout, 2 = stderr, 3 = stdin).
- **Independent package**: does not require kioto as a dependency.
- **Explicit module loading**: use `load mire::<module>`; each intermediate segment resolves to a directory listed in `[exports]` of `owl.toml`.
- **The platform layer is `mire::pal`**: one file per category, one flat namespace. `load mire::pal::fs` brings in the filesystem bindings and nothing else; `load mire::pal` brings in every category. `mire::aux::pal` holds the runtime bindings the library itself uses and stays for compatibility; the library reaches it by its canonical path, `mire::aux::pal::`, because the short name `pal` belongs to the umbrella of the platform layer.
- **A category is a namespace, and the first load keeps the short name**: a program that also has a module called `fs` has two modules asking for `fs`. The loader gives the short name to the first one loaded, assigns the other its canonical path (`pal.fs`, `kioto.fs`, ...) and warns about the duplicate. Both stay reachable: `fs::exists` names the first module loaded under `fs`, while `mire::pal::fs::exists` always names this category. A program that has a module of its own for a category should use the canonical path; the short form follows load order, which is the ambiguity the canonical path avoids. `host` is the internal bridge to libc and is not part of the public surface.
- **A handle is a number, not an address**: the platform layer keeps a table of 4096 slots, and a handle carries the slot it names and the generation that slot was given. A handle that outlives its resource names a slot whose generation has moved on, so it is dead rather than standing for whatever the slot holds now. The block behind a handle says what kind of resource it is, so a socket cannot be passed where a file belongs.
- **One C symbol, one type**: the standard library, Kioto, Owl and the language server share the same C symbols, so they have to declare them the same way. `tools/check_extern_types.sh` reports a symbol that two packages declare differently.
- **PAL-backed externs**: `mire::aux::pal` declares real runtime symbols (`rt_io_write`, `rt_io_read_all`, `pal_time_monotonic_ns`, ...). No fictitious `io_*` names.
- **Standard streams live in `mire::std`**: `in`, `out` and `err`, or the flat `std::print` / `std::read_line` / `std::flush` forms. The library reaches its own streams by their canonical path, `mire::std::out::`, `mire::std::err::` and `mire::std::in::`, for the same reason it reaches the runtime bindings that way. Reads are binary-safe and never truncate at a NUL: `byte()` returns `-1` at end of input, so EOF is distinguishable from a zero byte. `available()` answers from the runtime's own buffer first.
- **Growing collections return the new value**: `vec::push`, `map::set`, and `map::merge` may reallocate the backing storage, so they return the collection and you reassign (`set v = vec::push::i64(v 42)`). Read-only functions (`len`, `get`, `has`, `keys`, `values`, ...) take `&anything` and never move the value.
- **`str::from::bool`** takes `:bool` and produces `"true"`/`"false"`.
- **Padding uses strings**: `str::pad::left/right` accept a `&str` pad value, matching the runtime ABI and allowing multi-byte padding sequences.
- **Owned optional/result handles**: values returned by `maybe` and `result` are runtime-owned pointers and must be released with the matching `free` function after their last use.
- **No JSON or TOML codecs**: `ilogical::format` owns both formats in the
  ecosystem. This package ships no C parser and does not link `libm` for one.
- **The version is in the package, too**: `mire::version()` returns the
  version this package declares, and `mire::status()` returns the version and
  one entry point per namespace. The manifest carries the same version.

## Building

```bash
owl build
# or, against this working tree
mire test tests --lib-dir "$PWD/.."
```

## Tests

| File | Covers |
|---|---|
| `tests/bytes_test.mire` | raw buffers, endianness, embedded NULs, `bytes::str_len` |
| `tests/pal_test.mire` | the platform layer: sandbox, errors, memory, filesystem, processes |
| `tests/std_io.mire` | standard streams; `std_io.sh` drives the shell side |

`tests/std_io.sh` builds small probe programs into a scratch directory, wires
stdin to a controlled pipe, and compares stdout and stderr separately. That is
the only place NUL and CRLF handling is proven end to end, because a `@[test]`
function cannot capture its own streams.

## License

Part of the Mire ecosystem. See the main project for license details.
