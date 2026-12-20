class_name NanGuard
extends CompositorEffect
## A safety net before glow and tonemapping: any pixel that came out NaN or infinite (a broken
## normal, a mirror-like highlight that overflowed the half-float buffer) takes the average of its
## good neighbours instead. Without it, the glow pass spreads one such pixel into a black square.
## Also clamps negative light, which some tonemappers turn into NaN.

const GLSL := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} p;

bool bad(vec3 c) {
	uvec3 e = floatBitsToUint(c) & uvec3(0x7f800000u);
	return e.x == 0x7f800000u || e.y == 0x7f800000u || e.z == 0x7f800000u;
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(p.size);
	if (uv.x >= sz.x || uv.y >= sz.y) {
		return;
	}
	vec4 c = imageLoad(color_image, uv);
	if (bad(c.rgb)) {
		vec3 acc = vec3(0.0);
		float n = 0.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 q = imageLoad(color_image, clamp(uv + ivec2(x, y), ivec2(0), sz - 1)).rgb;
				if (!bad(q)) {
					acc += clamp(q, vec3(0.0), vec3(60000.0));
					n += 1.0;
				}
			}
		}
		c.rgb = n > 0.0 ? acc / n : vec3(0.0);
		imageStore(color_image, uv, c);
	} else if (max(c.r, max(c.g, c.b)) > 60000.0 || min(c.r, min(c.g, c.b)) < 0.0) {
		c.rgb = clamp(c.rgb, vec3(0.0), vec3(60000.0));
		imageStore(color_image, uv, c);
	}
}
"""

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	RenderingServer.call_on_render_thread(_setup)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _shader.is_valid() and _rd:
		# freeing the shader frees its pipeline too
		_rd.free_rid(_shader)

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = GLSL
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_warning("NanGuard: " + spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)

func _render_callback(type: int, render_data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid() or type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT:
		return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rsb == null:
		return
	var size := rsb.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var pc := PackedFloat32Array([size.x, size.y, 0.0, 0.0]).to_byte_array()
	for view in rsb.get_view_count():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = 0
		u.add_id(rsb.get_color_layer(view))
		var uset := UniformSetCacheRD.get_cache(_shader, 0, [u])
		var cl := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
		_rd.compute_list_bind_uniform_set(cl, uset, 0)
		_rd.compute_list_set_push_constant(cl, pc, pc.size())
		_rd.compute_list_dispatch(cl, (size.x - 1) / 8 + 1, (size.y - 1) / 8 + 1, 1)
		_rd.compute_list_end()
