# tigr_fs documentation

| Page | Read it to |
|---|---|
| [Getting started](getting-started.md) | install, pick the right import, build for Windows or Linux |
| [Files](files.md) | read, write, append, atomic write, temporary files |
| [Directories](directories.md) | create, list, walk, remove, copy and move |
| [Metadata and links](metadata-and-links.md) | stat, permissions, times, symlinks and junctions, current directory |
| [Errors](errors.md) | handle `FsError` portably |
| [Paths](paths.md) | manipulate path text with Go or Rust rules |
| [Platforms](platforms.md) | what differs between Windows and Linux |
| [Troubleshooting](troubleshooting.md) | common failures |
| [Architecture](architecture.md) | how the module is built, and its origin |
| [Testing and performance](testing.md) | run the tests, golden vectors, measured speed |

The source map is [MODULE_MAP.md](../MODULE_MAP.md).

## Faster whole-file I/O (Windows)

`read_file`, `read_range` and `write_range` move data in large blocks. The API is unchanged.
