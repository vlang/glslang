module glslang

$if macos || linux {
	#flag -I@VMODROOT/include
	#flag @VMODROOT/.vpm-binaries/libglslang.a
} $else {
	#flag -lglslang -lglslang-default-resource-limits
}

#flag macos -lc++
#flag linux -lstdc++ -lm

#include "glslang/Include/glslang_c_interface.h"
#include "glslang/Public/resource_limits_c.h"
#include "glslang/build_info.h"

@[typedef]
struct C.glslang_input_t {
mut:
	language                          int
	stage                             int
	client                            int
	client_version                    int
	target_language                   int
	target_language_version           int
	code                              &char
	default_version                   int
	default_profile                   int
	force_default_version_and_profile int
	forward_compatible                int
	messages                          int
	resource                          voidptr
}

fn C.glslang_initialize_process() int
fn C.glslang_finalize_process()
fn C.glslang_default_resource() voidptr
fn C.glslang_shader_create(input &C.glslang_input_t) voidptr
fn C.glslang_shader_delete(shader voidptr)
fn C.glslang_shader_preprocess(shader voidptr, input &C.glslang_input_t) int
fn C.glslang_shader_parse(shader voidptr, input &C.glslang_input_t) int
fn C.glslang_shader_get_info_log(shader voidptr) &char
fn C.glslang_program_create() voidptr
fn C.glslang_program_delete(program voidptr)
fn C.glslang_program_add_shader(program voidptr, shader voidptr)
fn C.glslang_program_link(program voidptr, messages int) int
fn C.glslang_program_get_info_log(program voidptr) &char
fn C.glslang_program_SPIRV_generate(program voidptr, stage int)
fn C.glslang_program_SPIRV_get_size(program voidptr) u64
fn C.glslang_program_SPIRV_get(program voidptr, out &u32)

// Stage is the shader stage of a GLSL source.
pub enum Stage {
	vertex   = 0
	fragment = 4
	compute  = 5
}

// version is the glslang version of the headers and library.
pub const version = '14.2.0'

// spirv compiles Vulkan GLSL to SPIR-V 1.0 words.
pub fn spirv(source string, stage Stage) ![]u32 {
	C.glslang_initialize_process()
	defer {
		C.glslang_finalize_process()
	}
	input := C.glslang_input_t{
		language:                0 // GLSLANG_SOURCE_GLSL
		stage:                   int(stage)
		client:                  1       // GLSLANG_CLIENT_VULKAN
		client_version:          1 << 22 // GLSLANG_TARGET_VULKAN_1_0
		target_language:         1       // GLSLANG_TARGET_SPV
		target_language_version: 1 << 16 // GLSLANG_TARGET_SPV_1_0
		code:                    &char(source.str)
		default_version:         450
		default_profile:         1 // GLSLANG_NO_PROFILE
		resource:                C.glslang_default_resource()
	}
	shader := C.glslang_shader_create(&input)
	defer {
		C.glslang_shader_delete(shader)
	}
	if C.glslang_shader_preprocess(shader, &input) == 0 || C.glslang_shader_parse(shader, &input) == 0 {
		return error(unsafe { cstring_to_vstring(C.glslang_shader_get_info_log(shader)) })
	}
	program := C.glslang_program_create()
	defer {
		C.glslang_program_delete(program)
	}
	C.glslang_program_add_shader(program, shader)
	if C.glslang_program_link(program, 0) == 0 {
		return error(unsafe { cstring_to_vstring(C.glslang_program_get_info_log(program)) })
	}
	C.glslang_program_SPIRV_generate(program, int(stage))
	mut words := []u32{len: int(C.glslang_program_SPIRV_get_size(program))}
	C.glslang_program_SPIRV_get(program, words.data)
	return words
}
