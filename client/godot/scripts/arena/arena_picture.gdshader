shader_type canvas_item;

// Red: piece. Green: position across it. Blue: 128 plus half the distance below it, or minus above it.
uniform sampler2D pieces : filter_nearest, repeat_disable;
// Per piece: look, piece on the left gone, piece on the right gone.
uniform sampler2D states : filter_nearest, repeat_disable;

const vec2 SIZE = vec2(1600.0, 900.0);
const vec3 INK = vec3(0.17, 0.11, 0.13);
const int CRUMBLING = 3;
const int GONE = 4;

int look_of(vec3 state) {
	return int(state.r * 255.0 / 50.0 + 0.5);
}

float ragged(float t) {
	float k = floor(t);
	vec2 ends = fract(sin(vec2(k, k + 1.0) * 91.7) * 4375.5);
	return mix(ends.x, ends.y, t - k);
}

// Whether something is left of the piece at this point.
bool stands(vec4 at, vec3 state) {
	if (look_of(state) == GONE) {
		return false;
	}
	float depth = (at.b * 255.0 - 128.0) * 2.0;
	float reach = abs(depth) * (depth > 0.0 ? 0.0052 : 0.0036);
	if (reach < 0.02) {
		return true;
	}
	reach += (ragged(depth / 11.0 + at.r * 255.0) - 0.5) * 0.3;
	return !(state.g > 0.5 && at.g < reach) && !(state.b > 0.5 && at.g > 1.0 - reach);
}

vec3 state_at(vec4 at) {
	return texelFetch(states, ivec2(int(at.r * 255.0 + 0.5), 0), 0).rgb;
}

void fragment() {
	vec2 uv = UV;
	vec4 here = texture(pieces, uv);
	vec3 state = state_at(here);
	bool crumbling = look_of(state) == CRUMBLING;
	if (crumbling) {
		float phase = TIME * 47.0 + here.r * 433.0;
		uv += vec2(sin(phase) * 2.2, cos(phase * 1.3) * 1.6) / SIZE;
		vec4 moved = texture(pieces, uv);
		here = moved.r == here.r ? moved : vec4(0.0);
	}
	if (here.r == 0.0 || !stands(here, state)) {
		discard;
	}
	vec4 color = texture(TEXTURE, uv);
	// Ink where something broke off, thicker than the drawing's own lines.
	float edge = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		vec4 other = texture(pieces, uv + vec2(cos(angle), sin(angle)) * 3.2 / SIZE);
		if (other.r > 0.0 && !stands(other, state_at(other))) {
			edge += 0.34;
		}
	}
	color.rgb = mix(color.rgb, INK, min(edge, 1.0));
	if (crumbling) {
		color.rgb = mix(color.rgb, vec3(1.0, 0.25, 0.15), 0.28 + 0.2 * sin(TIME * 14.0));
	}
	COLOR = vec4(color.rgb, 1.0);
}
