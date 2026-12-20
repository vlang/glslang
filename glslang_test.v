module glslang

fn test_version() {
	assert version == '14.2.0'
}

fn test_spirv() {
	words := spirv('#version 450
layout(location = 0) out vec4 color;
void main() {
	color = vec4(1.0, 0.5, 0.25, 1.0);
}
', .fragment)!
	// The SPIR-V magic number.
	assert words.len > 5
	assert words[0] == 0x07230203
}

fn test_spirv_reports_errors() {
	spirv('#version 450\nvoid main() { undefined_name = 1; }\n', .fragment) or {
		assert err.msg().contains('undefined_name')
		return
	}
	assert false
}
