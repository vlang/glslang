# glslang for V

[glslang](https://github.com/KhronosGroup/glslang) 14.2.0, the Khronos reference GLSL
compiler, with precompiled, optimized static libraries for macOS and glibc Linux. The
archives contain glslang's C interface, its SPIR-V generator and its default resource
limits. They are built without SPIRV-Tools, so SPIR-V is not optimized or validated.

Install with a VPM version supporting `vpm-binaries.json`:

```sh
v install https://github.com/vlang/glslang@v14.2.0
```

```v
import glslang

fn main() {
	words := glslang.spirv('#version 450
layout(location = 0) out vec4 color;
void main() { color = vec4(1.0); }
', .fragment)!
	println('${words.len} SPIR-V words')
}
```

The V bindings compile normally with your application, including `v -prod`.
VPM downloads the matching static native archive from this repository's GitHub
release and verifies the SHA256 pinned in `vpm-binaries.json`. Native archives
are not V compiler objects and do not depend on V's internal ABI or GC mode.

The macOS assets support Apple Silicon (`arm64`) and Intel (`amd64`), target
macOS 11 or newer, and use Apple's Clang with `-O2 -DNDEBUG -fPIC`. They link
libc++. The Linux assets support `amd64` and `arm64`, are built with Clang on
Ubuntu 22.04 (`-O2 -DNDEBUG -fPIC`), and link libstdc++. Other systems link
the system's `glslang` and `glslang-default-resource-limits` libraries.

`spirv()` compiles Vulkan GLSL to SPIR-V 1.0. Applications with their own C
declarations can import the package for its headers and archive with
`import glslang as _`, and call the full C interface in
`include/glslang/Include/glslang_c_interface.h`.

## Rebuilding release assets

```sh
v -b c run tools/build_release.vsh
```

The builder downloads upstream's checksum-pinned 14.2.0 source archive, adds
`<cstdint>` to `SPIRV/SpvBuilder.h` (`tools/spv-builder-cstdint.patch`, for standard
libraries without the transitive include) and glslang's generated `build_info.h`, and
builds the host's targets in `dist/`: both macOS architectures on macOS, the host
architecture on Linux. The `Linux binaries` workflow builds the Linux archives on
Ubuntu 22.04 and uploads them as artifacts. The builder updates the checked-in public
headers and the binary manifest, keeping the other host's targets. Review and commit
them together before tagging a release. Upload the `.a` files, `SHA256SUMS` and the
`*-build.json` provenance files as release assets. Keep archives out of Git history
and never replace the bytes of an existing release asset: issue a new version/tag and
update the manifest instead.

The upstream library and headers retain their original licenses in
`LICENSE.glslang`; the V bindings and build helper use `LICENSE`.
