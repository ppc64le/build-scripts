# vLLM Stack Dependency Graph

This document visualizes the native artifact dependency chain for building vLLM and its dependencies on ppc64le.

## Dependency Tiers

```mermaid
graph TD
    subgraph "Tier 0 - No Dependencies"
        abseil-cpp
        llvm["llvm (15.0.7 / 18.1.8)"]
        lame
        opus
        libvpx
        openblas
        snappy
        zstd
        boost
        hwloc
        hdf5
        utf8proc
        xsimd
        rapidjson
        gflags
        c-ares
    end

    subgraph "Tier 1"
        protobuf --> abseil-cpp
        re2 --> abseil-cpp
        ffmpeg --> libvpx
        ffmpeg --> lame
        ffmpeg --> opus
        thrift --> boost
        onetbb --> hwloc
    end

    subgraph "Tier 2"
        grpc_cpp --> c-ares
        grpc_cpp --> re2
        grpc_cpp --> protobuf
        grpc_cpp --> abseil-cpp
        orc --> protobuf
        orc --> snappy
        orc --> zstd
        orc --> abseil-cpp
        llvmlite --> llvm
    end

    subgraph "Tier 3"
        arrow --> grpc_cpp
        arrow --> orc
        arrow --> boost
        arrow --> thrift
        arrow --> utf8proc
        arrow --> snappy
        arrow --> zstd
        arrow --> re2
        arrow --> xsimd
        arrow --> rapidjson
        arrow --> gflags
        arrow --> c-ares
        arrow --> protobuf
        arrow --> abseil-cpp
        pytorch --> openblas
        pytorch --> protobuf
    end

    subgraph "Tier 4 - Python Packages"
        pyarrow --> arrow
        torchvision --> pytorch
        torchaudio --> pytorch
        pyav --> ffmpeg
        opencv["opencv-python-headless"] --> ffmpeg
        opencv --> protobuf
        opencv --> openblas
        opencv --> abseil-cpp
        grpcio --> grpc_cpp
        numba --> llvmlite
        h5py --> hdf5
    end

    subgraph "Tier 5 - vllm Stack"
        vllm --> pytorch
        vllm --> torchvision
        vllm --> torchaudio
        vllm --> pyarrow
    end
```

## Build Order

To build the full vLLM stack, artifacts must be built in dependency order:

### Tier 0 (parallel - no dependencies)
```
abseil-cpp, openblas, snappy, zstd, boost, lame, opus, libvpx,
c-ares, hdf5, utf8proc, xsimd, rapidjson, gflags, hwloc,
llvm:llvmorg-15.0.7, llvm:llvmorg-18.1.8
```

### Tier 1 (depends on Tier 0)
```
protobuf    → abseil-cpp
re2         → abseil-cpp
ffmpeg      → libvpx, lame, opus
thrift      → boost
onetbb      → hwloc
```

### Tier 2 (depends on Tier 1)
```
grpc_cpp    → c-ares, re2, protobuf, abseil-cpp
orc         → protobuf, snappy, zstd, abseil-cpp
llvmlite    → llvm:llvmorg-15.0.7
```

### Tier 3 (depends on Tier 2)
```
arrow       → grpc_cpp, orc, boost, thrift, utf8proc, snappy, zstd,
              re2, xsimd, rapidjson, gflags, c-ares, protobuf, abseil-cpp
pytorch     → openblas, protobuf
```

### Tier 4 (Python packages)
```
pyarrow     → arrow
torchvision → pytorch
torchaudio  → pytorch
grpcio      → grpc_cpp
numba       → llvmlite
h5py        → hdf5
pyav        → ffmpeg, libvpx, lame, opus
opencv-python-headless → ffmpeg, protobuf, openblas, abseil-cpp
```

### Tier 5 (final target)
```
vllm        → pytorch, torchvision, torchaudio, pyarrow
```

## Cascade Failure Analysis

When a dependency fails, all downstream packages will also fail:

| Root Failure | Cascading Failures |
|--------------|-------------------|
| `abseil-cpp` | protobuf, re2, grpc_cpp, orc, arrow, pyarrow, opencv, grpcio, pytorch, torchvision, torchaudio, vllm |
| `protobuf` | grpc_cpp, orc, arrow, pyarrow, opencv, pytorch, torchvision, torchaudio, vllm |
| `grpc_cpp` | arrow, pyarrow, grpcio, vllm |
| `pytorch` | torchvision, torchaudio, vllm |
| `arrow` | pyarrow, vllm |
| `llvm` | llvmlite, numba |
| `ffmpeg` | pyav, opencv |

## Known Issues and Fixes

### CMake 3.27+ Compatibility
- **Issue**: `cmake_minimum_required(VERSION < 3.5)` no longer supported
- **Affected**: pytorch (third_party/protobuf), potentially others
- **Fix**: Patch cmake_minimum_required in post_clone

### Transitive CMake Dependencies
- **Issue**: protobuf's cmake config references `absl::*` targets
- **Affected**: orc, opencv-python-headless, any package using protobuf via cmake
- **Fix**: Add `abseil-cpp` to BUILD_DEPS and CMAKE_PREFIX_PATH

### LLVM Version Compatibility
- **Issue**: llvmlite 0.44.x requires LLVM 15.x, not 18.x
- **Fix**: Build `llvm llvmorg-15.0.7` and use explicit version in llvmlite

### OOM During C++ Builds
- **Issue**: Large C++ codebases (grpc, pytorch) exhaust memory with full parallelism
- **Fix**: Cap parallel jobs to 4-8 for memory-intensive builds

### auditwheel Transitive Dependencies
- **Issue**: auditwheel can't find transitive shared libraries (e.g., libmp3lame.so.0)
- **Affected**: pyav (needs ffmpeg's deps: lame, opus, libvpx)
- **Fix**: Add transitive deps to BUILD_DEPS and source_artifact calls