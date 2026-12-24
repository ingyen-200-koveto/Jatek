class_name NanGuard
extends CompositorEffect
## A safety net before glow and tonemapping: any pixel that came out NaN or infinite (a broken
## normal, a mirror-like highlight that overflowed the half-float buffer) takes the average of its
## nearest good neighbours instead. Without it, the glow pass spreads one such pixel into a black square.
## Light below nothing (a vertex colour run on past the edge of a sliver) is mended the same way: it would
## be a black pin point in the middle of a pale wall.

## Test: with this on, every pixel that had to be repaired is counted (see tally).
static var tally_on := false
static var live: NanGuard

const GLSL := """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} p;
#ifdef COUNT
layout(std430, set = 0, binding = 1) restrict buffer Tally {
	uint broken;
	uint glaring;
	uint last;
	uint below;
} tally;
#endif

bool broken(vec3 c) {
	uvec3 e = floatBitsToUint(c) & uvec3(0x7f800000u);
	return e.x == 0x7f800000u || e.y == 0x7f800000u || e.z == 0x7f800000u;
}

bool bad(vec3 c) {
	return broken(c) || min(c.r, min(c.g, c.b)) < -0.0005;
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(p.size);
	if (uv.x >= sz.x || uv.y >= sz.y) {
		return;
	}
	vec4 c = imageLoad(color_image, uv);
	if (bad(c.rgb)) {
#ifdef COUNT
		if (broken(c.rgb)) {
			atomicAdd(tally.broken, 1u);
		} else {
			atomicAdd(tally.below, 1u);
		}
		tally.last = (uint(uv.y) << 16) | uint(uv.x);
#endif
		// looks farther and farther away until something good turns up
		vec3 acc = vec3(0.0);
		float n = 0.0;
		for (int r = 1; r <= 32 && n < 0.5; r *= 2) {
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec3 q = imageLoad(color_image, clamp(uv + ivec2(x, y) * r, ivec2(0), sz - 1)).rgb;
					if (!bad(q)) {
						acc += clamp(q, vec3(0.0), vec3(60000.0));
						n += 1.0;
					}
				}
			}
		}
		c.rgb = n > 0.0 ? acc / n : vec3(0.0);
		imageStore(color_image, uv, c);
	} else if (max(c.r, max(c.g, c.b)) > 60000.0 || min(c.r, min(c.g, c.b)) < 0.0) {
#ifdef COUNT
		if (max(c.r, max(c.g, c.b)) > 60000.0) {
			atomicAdd(tally.glaring, 1u);
		}
#endif
		c.rgb = clamp(c.rgb, vec3(0.0), vec3(60000.0));
		imageStore(color_image, uv, c);
	}
}
"""

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _tally: RID

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	if tally_on:
		live = self
	RenderingServer.call_on_render_thread(_setup)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _shader.is_valid() and _rd:
		# freeing the shader frees its pipeline too
		_rd.free_rid(_shader)
		if _tally.is_valid():
			_rd.free_rid(_tally)

func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = GLSL.replace("#version 450", "#version 450\n#define COUNT") if tally_on else GLSL
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_warning("NanGuard: " + spirv.compile_error_compute)
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)
		if tally_on:
			_tally = _rd.storage_buffer_create(16, PackedInt32Array([0, 0, 0, 0]).to_byte_array())

## Test: the pixels repaired up to now in all the frames together: [broken, far too bright, where the last one was, below black].
## Empty if nothing has been counted (no screen, or counting is off).
func tally() -> PackedInt32Array:
	return _rd.buffer_get_data(_tally).to_int32_array() if _rd and _tally.is_valid() else PackedInt32Array()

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
		var us: Array[RDUniform] = [u]
		if _tally.is_valid():
			var b := RDUniform.new()
			b.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
			b.binding = 1
			b.add_id(_tally)
			us.append(b)
		var uset := UniformSetCacheRD.get_cache(_shader, 0, us)
		var cl := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
		_rd.compute_list_bind_uniform_set(cl, uset, 0)
		_rd.compute_list_set_push_constant(cl, pc, pc.size())
		_rd.compute_list_dispatch(cl, (size.x - 1) / 8 + 1, (size.y - 1) / 8 + 1, 1)
		_rd.compute_list_end()
