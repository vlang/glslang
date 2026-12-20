import crypto.sha256
import json2
import os
import runtime

// glslang 14.2.0, the Khronos reference GLSL compiler, built for its C interface.
const name = 'glslang'
const version = '14.2.0'
const release = 'v14.2.0'
const source_url = 'https://codeload.github.com/KhronosGroup/glslang/tar.gz/refs/tags/14.2.0'
const source_sha = '14a2edbb509cb3e51a9a53e3f5e435dbf5971604b4b833e63e6076e8c0a997b5'
const source_dir = 'glslang-14.2.0'
const sources = [
	'glslang/GenericCodeGen/CodeGen.cpp',
	'glslang/GenericCodeGen/Link.cpp',
	'glslang/MachineIndependent/glslang_tab.cpp',
	'glslang/MachineIndependent/attribute.cpp',
	'glslang/MachineIndependent/Constant.cpp',
	'glslang/MachineIndependent/iomapper.cpp',
	'glslang/MachineIndependent/InfoSink.cpp',
	'glslang/MachineIndependent/Initialize.cpp',
	'glslang/MachineIndependent/IntermTraverse.cpp',
	'glslang/MachineIndependent/Intermediate.cpp',
	'glslang/MachineIndependent/ParseContextBase.cpp',
	'glslang/MachineIndependent/ParseHelper.cpp',
	'glslang/MachineIndependent/PoolAlloc.cpp',
	'glslang/MachineIndependent/RemoveTree.cpp',
	'glslang/MachineIndependent/Scan.cpp',
	'glslang/MachineIndependent/ShaderLang.cpp',
	'glslang/MachineIndependent/SpirvIntrinsics.cpp',
	'glslang/MachineIndependent/SymbolTable.cpp',
	'glslang/MachineIndependent/Versions.cpp',
	'glslang/MachineIndependent/intermOut.cpp',
	'glslang/MachineIndependent/limits.cpp',
	'glslang/MachineIndependent/linkValidate.cpp',
	'glslang/MachineIndependent/parseConst.cpp',
	'glslang/MachineIndependent/reflection.cpp',
	'glslang/MachineIndependent/preprocessor/Pp.cpp',
	'glslang/MachineIndependent/preprocessor/PpAtom.cpp',
	'glslang/MachineIndependent/preprocessor/PpContext.cpp',
	'glslang/MachineIndependent/preprocessor/PpScanner.cpp',
	'glslang/MachineIndependent/preprocessor/PpTokens.cpp',
	'glslang/MachineIndependent/propagateNoContraction.cpp',
	'glslang/CInterface/glslang_c_interface.cpp',
	'glslang/ResourceLimits/ResourceLimits.cpp',
	'glslang/ResourceLimits/resource_limits_c.cpp',
	'SPIRV/GlslangToSpv.cpp',
	'SPIRV/InReadableOrder.cpp',
	'SPIRV/Logger.cpp',
	'SPIRV/SpvBuilder.cpp',
	'SPIRV/SpvPostProcess.cpp',
	'SPIRV/doc.cpp',
	'SPIRV/disassemble.cpp',
	'SPIRV/CInterface/spirv_c_interface.cpp',
	'glslang/OSDependent/Unix/ossource.cpp',
]
// The headers of the C interface, relative to the source directory.
const headers = ['glslang/Include/glslang_c_interface.h', 'glslang/Include/glslang_c_shader_types.h',
	'glslang/Public/resource_limits_c.h']
const license_file = 'LICENSE.txt'

// prepare applies the package's changes to the extracted sources and returns the extra
// include directory, if any.
fn prepare(source string, root string) !string {
	// Some standard libraries do not include <cstdint> transitively.
	checked(['patch', '-p1', '-d', source, '-i', os.join_path(root, 'tools', 'spv-builder-cstdint.patch')])!
	// The build information that glslang's CMake build generates.
	override := os.join_path(os.dir(source), 'override')
	os.mkdir_all(os.join_path(override, 'glslang'))!
	os.cp(os.join_path(root, 'tools', 'build_info.h'), os.join_path(override, 'glslang', 'build_info.h'))!
	os.mkdir_all(os.join_path(root, 'include', 'glslang'))!
	os.cp(os.join_path(override, 'glslang', 'build_info.h'), os.join_path(root, 'include', 'glslang',
		'build_info.h'))!
	return override
}

const library_flags = []string{}

fn checked(args []string) !string {
	result := os.exec(args)
	if result.exit_code != 0 { return error('${args.join(' ')}\n${result.output}') }
	return result.output.trim_space()
}

fn fetch(url string, path string, sha string) ! {
	if !os.is_file(path) {
		checked(['curl', '--fail', '--location', '--retry', '3', '--output', path, url])!
	}
	if sha256.sum(os.read_bytes(path)!).hex() != sha { return error('SHA256 mismatch for ${url}') }
}

fn compile_all(commands [][]string) ! {
	mut next := 0
	jobs := runtime.nr_cpus()
	for next < commands.len {
		mut threads := []thread !string{}
		for _ in 0 .. jobs {
			if next >= commands.len { break }
			threads << spawn checked(commands[next])
			next++
		}
		for t in threads {
			t.wait()!
		}
	}
}

// Builds the release archives of the host: both macOS architectures on macOS, the host's
// architecture on Linux. The targets of the other hosts in vpm-binaries.json are kept.
fn main() {
	host := os.user_os()
	if host !in ['macos', 'linux'] { panic('macOS or Linux is required') }
	root := os.dir(os.dir(@FILE))
	dist := os.join_path(root, 'dist')
	work := os.join_path(dist, 'sources')
	os.rmdir_all(work) or {}
	os.mkdir_all(work)!
	archive := os.join_path(dist, '${name}-${version}-source.tar.gz')
	fetch(source_url, archive, source_sha)!
	checked(['tar', '-xzf', archive, '-C', work])!
	source := os.join_path(work, source_dir)
	extra_include := prepare(source, root)!
	for header in headers {
		target := os.join_path(root, 'include', header)
		os.mkdir_all(os.dir(target))!
		os.cp(os.join_path(source, header), target)!
	}
	os.cp(os.join_path(source, license_file), os.join_path(root, 'LICENSE.${name}'))!
	mut options := ['-std=c++17', '-O2', '-DNDEBUG', '-fPIC', '-I' + source]
	if extra_include != '' { options << '-I' + extra_include }
	options << library_flags
	mut sdk := ''
	mut builds := map[string][]string{}
	if host == 'macos' {
		sdk = checked(['xcrun', '--sdk', 'macosx', '--show-sdk-path'])!
		options << ['-mmacosx-version-min=11.0', '-isysroot', sdk]
		builds['macos-arm64'] = ['-arch', 'arm64']
		builds['macos-amd64'] = ['-arch', 'x86_64']
	} else {
		arch := checked(['uname', '-m'])!
		target := match arch {
			'x86_64' { 'linux-amd64' }
			'aarch64', 'arm64' { 'linux-arm64' }
			else { panic('unsupported Linux architecture ${arch}') }
		}
		builds[target] = []string{}
	}
	manifest := os.join_path(root, 'vpm-binaries.json')
	mut targets := map[string][]map[string]string{}
	if text := os.read_file(manifest) {
		previous := json2.decode[map[string]json2.Any](text) or { map[string]json2.Any{} }
		if all := previous['targets'] {
			for target, entries in all.as_map() {
				if target in builds { continue }
				mut kept := []map[string]string{}
				for entry in entries.as_array() {
					mut fields := map[string]string{}
					for key, value in entry.as_map() { fields[key] = value.str() }
					kept << fields
				}
				targets[target] = kept
			}
		}
	}
	for target, target_options in builds {
		objects_dir := os.join_path(dist, '${target}-objects')
		os.rmdir_all(objects_dir) or {}
		os.mkdir_all(objects_dir)!
		mut commands := [][]string{}
		mut objects := []string{}
		for file in sources {
			object := os.join_path(objects_dir, file.replace('/', '_') + '.o')
			commands << ['clang++', ...options, ...target_options, '-c', os.join_path(source, file),
				'-o', object]
			objects << object
		}
		asset := '${name}-${version}-${target}.a'
		output := os.join_path(dist, asset)
		println('Building ${target}: ${sources.len} files with -O2 -DNDEBUG -fPIC')
		compile_all(commands)!
		os.rm(output) or {}
		// Deterministic archives, without member times: Apple's ar reads ZERO_AR_DATE, GNU ar D.
		checked(if host == 'macos' {
			['env', 'ZERO_AR_DATE=1', 'ar', 'rcs', output, ...objects]
		} else {
			['ar', 'rcsD', output, ...objects]
		})!
		sha := sha256.sum(os.read_bytes(output)!).hex()
		targets[target] = [{
			'path':   'lib${name}.a'
			'url':    'https://github.com/vlang/${name}/releases/download/${release}/${asset}'
			'sha256': sha
		}]
		os.write_file(os.join_path(dist, '${target}-build.json'), json2.encode({
			'version':        version
			'source_url':     source_url
			'source_sha256':  source_sha
			'target':         target
			'compiler':       checked(['clang++', '--version'])!
			'sdk':            if sdk == '' { '' } else { checked(['xcrun', '--show-sdk-version'])! }
			'compile_flags':  [...options, ...target_options].join(' ')
			'archive_sha256': sha
		}))!
		os.rmdir_all(objects_dir)!
	}
	os.write_file(manifest, '{"version":1,"targets":' + json2.encode(targets) + '}\n')!
	mut checksums := []string{}
	for _, entries in targets {
		for entry in entries {
			checksums << '${entry['sha256']}  ${entry['url'].all_after_last('/')}'
		}
	}
	os.write_file(os.join_path(dist, 'SHA256SUMS'), checksums.join('\n') + '\n')!
}
