# Platforms

Verified targets are Windows x64 and Linux x64. macOS has not been run; Android only as described below.

## Android build

`tigrfs_linux.tg`'s libc externs bind to the glibc SONAME `libc.so.6` by default,
which the Android native back ends refuse (ARM64 and ARMv7 direct imports require
the bare `libc.so`, Android bionic's own name with no version suffix). Build an
Android target of a program that imports `tigrfs_linux` with `--features
fs-android` to switch every libc extern in that file to `dll="libc.so"`; a build
without the feature keeps the Linux x64 binding unchanged. With the feature the
file declares the bionic C widths (4 byte pointers and `size_t` on ARMv7), the
bionic `__errno` and the ARM `open` flags; the public functions are the same.

Run on an Android 16 phone (ARM64 and ARMv7) from `/data/local/tmp`: whole-file
and range I/O, stat, symlinks, atomic write, copy, rename, temporary files, free
space and the clock. `statx` needs Android 11 (API 30). Known limits of the ARM
compiler back ends (DaoMai 0.2.38): some builds that call `read_file` or
`copy_file` stop with `value is undefined`, and on ARMv7 `read_dir` (and so
`walk`, `remove_all`, `copy_dir`) aborts when it sorts the entries.

| Topic | Windows (`tigrfs_windows`) | Linux (`tigrfs_linux`) |
|---|---|---|
| Needs | module `tigr_win32`, native build | glibc 2.28 or newer (`statx`) |
| Separators | `/` and `\` | `/` |
| `mode` in `stat` | `0o666` or `0o444` for files, `0o777` or `0o555` for directories, from the read-only attribute | the real permission bits |
| `set_mode` | only the owner write bit counts: without it the file is read-only | `chmod` |
| `mode` of `write_file`, `write_atomic` | without the owner write bit the file becomes read-only | used for a new file, before umask |
| `write_atomic` on an existing file | takes the new file's attributes | keeps its permission bits |
| `make_temp_file`, `make_temp_dir` permissions | the system default | `0600`, `0700` |
| `temp_dir()` | the Windows temporary directory | `$TMPDIR`, else `/tmp` |
| Symbolic links | need a privilege or Developer Mode, else `KIND_PERMISSION` | available |
| Junctions | reported as symbolic links by `lstat`, `read_dir` and `walk` | not applicable |
| `copy_file` | copies contents and attributes (`CopyFileW`) | copies contents and permission bits |
| Long paths | the `\\?\` prefix is added automatically from 248 characters | no special handling |
| `monotonic_millis` | about 15 ms resolution | `CLOCK_MONOTONIC` |
| Extra | | `create_dir_mode(path, mode)` |

Windows symbolic link creation has not been exercised successfully: the test machine lacks the privilege, so only the error path of `make_symlink` is covered there. Junctions, `read_link`, `real_path` and `remove_all` on a junction are tested with real junctions.
