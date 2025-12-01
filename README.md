# madrona-toolchain

This repository bootstraps Clang/LLVM and builds two customized libc++ runtime variants ("madrona" and "hermetic") producing an optimized toolchain for downstream C/C++ projects.

## Supported Platforms
- x86_64 Linux and macOS 12 (Intel + Apple Silicon) have prepackaged builds via GitHub Actions.
- ARM64 (aarch64) Linux is currently supported via self-build instructions described below.

## ARM64 Build Policy
On newer Ubuntu (e.g. 24.10 with a recent glibc), compiler-rt's sanitizer common code unconditionally references `struct termio`, a legacy System V terminal structure. On modern aarch64 glibc this structure is typically not defined, causing an incomplete-type error at `sizeof(struct termio)`. Our policy:
1. Enable compiler-rt builtins only (required for a functional Clang driver and `libclang_rt.builtins.a`).
2. Disable sanitizer, XRay, Profile, MemProf runtimes on ARM64 for now.
3. Guard the problematic `sizeof(struct termio)` access (fallback size 0 when absent).
4. Enable only `libcxx`, `libcxxabi`, and `libunwind` as LLVM runtimes.

Result: Normal C/C++ compilation and linking works; sanitizer-driven builds (`-fsanitize=address` etc.) are not available. Re-enable later once upstream fixes land.

### Re-enabling Sanitizers Later
- Check if upstream LLVM revision adds the needed termio guard in `sanitizer_platform_limits_posix.cpp`.
- Set `COMPILER_RT_BUILD_SANITIZERS=ON` and remove the local patch; perform a clean rebuild.

## Dependencies (Ubuntu / Debian ARM64)
```bash
sudo apt-get update
sudo apt-get install -y \
  clang lld llvm cmake ninja-build build-essential git \
  python3 python3-venv patch wget curl pkg-config libunwind-dev
```
System clang (new enough) is usually fine; `apt.llvm.org` is optional.

## Build Steps (ARM64)
```bash
mkdir -p build
cmake src -DCMAKE_BUILD_TYPE=Release -B build
cmake --build build --parallel "$(nproc)"
cmake --install build --prefix "$PWD/install"
```
Directory layout after install:
```
install/
  toolchain/        # LLVM/Clang distribution (bin, lib, include, etc.)
  libcxx-madrona/   # Madrona libc++ variant headers + libs
  libcxx-hermetic/  # Hermetic libc++ variant headers + libs
```

## Using the Toolchain
```bash
export TOOLCHAIN_ROOT="$PWD/install/toolchain"
export CC="$TOOLCHAIN_ROOT/bin/clang"
export CXX="$TOOLCHAIN_ROOT/bin/clang++"
export CXXFLAGS="-nostdlib++ -I$PWD/install/libcxx-madrona/include"
export LDFLAGS="-L$PWD/install/libcxx-madrona/lib -Wl,-rpath,$PWD/install/libcxx-madrona/lib"
```
Example CMake invocation:
```bash
cmake -S . -B build-app \
  -DCMAKE_C_COMPILER="$CC" \
  -DCMAKE_CXX_COMPILER="$CXX"
```

## Known Limitations (ARM64)
- Sanitizers not built: using `-fsanitize=address` etc. will fail to link.
- Certain compiler-rt terminal layout entries fallback to size 0 (legacy `termio`).
- LTO works; sanitizer + LTO combinations are untested under this policy.

## Updating LLVM Version
Edit `src/versions.cmake`:
```cmake
set(LLVM_VERSION "<new_version>")
set(LLVM_HASH    "<new_tarball_sha256>")
```
Then clean rebuild:
```bash
rm -rf build
mkdir build
cmake src -DCMAKE_BUILD_TYPE=Release -B build
cmake --build build --parallel "$(nproc)"
```
Retrieve hash:
```bash
curl -LO https://github.com/llvm/llvm-project/releases/download/llvmorg-<ver>/llvm-project-<ver>.src.tar.xz
sha256sum llvm-project-<ver>.src.tar.xz
```

## Troubleshooting
| Symptom | Cause | Action |
|---------|-------|--------|
| Missing `libclang_rt.builtins.a` | Builtins disabled | Ensure `COMPILER_RT_BUILD_BUILTINS=ON`; clean rebuild |
| Link error `-lunwind` | libunwind not built/found | Confirm runtime list or install `libunwind-dev` |
| `sizeof(struct termio)` error | Legacy struct absent on ARM64 | Keep patch or update LLVM |
| Need sanitizers | Disabled per policy | Re-enable compiler-rt sanitizer flags + remove patch + rebuild |

## Patch Summary (ARM64)
During configuration we replace the single unsafe `sizeof(struct termio)` occurrence with guarded logic. Remove once upstream supports ARM64 cleanly.

## License
LLVM components: Apache 2.0 with LLVM exceptions. Additional licensing for this repository should follow project policy.

## Future Improvements
- Validate sanitizer builds on a newer LLVM
- Add ARM64 GitHub Actions hosted runner
- Move patch logic to dedicated `patches/` directory for clarity

---
Last updated: 2025-11-30
