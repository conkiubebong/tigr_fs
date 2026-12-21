# Platforms

Verified targets are Windows x64 and Linux x64. macOS and Android have not been run.

## Android build

`tigrfs_linux.tg`'s libc externs bind to the glibc SONAME `libc.so.6` by default,
which the Android native back ends refuse (ARM64 and ARMv7 direct imports require
the bare `libc.so`, Android bionic's own name with no version suffix). Build an
Android target of a program that imports `tigrfs_linux` with `--features
fs-android` to switch every libc extern in that file to `dll="libc.so"`; a build
without the feature keeps the Linux x64 binding unchanged. This only selects the
import name — the adapter has not otherwise been run on a real Android device.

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
