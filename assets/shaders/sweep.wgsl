#import bevy_sprite::mesh2d_vertex_output::VertexOutput
#import bevy_sprite::mesh2d_view_bindings::globals

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> speed: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var<uniform> variation: f32;

const PERIOD: f32 = 4.0;     // seconds per sweep
const HOLD: f32 = 0.18;      // fraction of a sweep spent shining at the edge
const GLIDE: f32 = 0.5;      // fraction of a sweep each part of the edge spends moving
const LAG: f32 = 0.17;       // how far the trailing left corner falls behind the leading one
const EXPONENT: f32 = 18.0;  // match .exponent() in main.rs

// A "random" number from 0.0 to 1.0. The same seed always gives the same number.
fn random(seed: f32) -> f32 {
    return fract(sin(seed * 12.9898) * 43758.5453);
}

// Like smoothstep, but with an even gentler start and stop.
fn ease(x: f32) -> f32 {
    let c = clamp(x, 0.0, 1.0);
    return c * c * c * (c * (c * 6.0 - 15.0) + 10.0);
}

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let p = in.uv * 2.0 - 1.0;

    // Offset each squircle's clock so they don't move in unison.
    let t = globals.time * speed / PERIOD + random(variation + 0.37);
    let cycle = fract(t);
    // Changes every sweep, so each one gets new random choices.
    let seed = floor(t) % 500.0 + variation * 71.0;

    // Which left corner leaves first: -1.0 is the top, 1.0 is the bottom.
    let leader = select(-1.0, 1.0, random(seed) > 0.5);
    // Where on the right it's headed: -1.0 top, 0.0 middle, 1.0 bottom.
    let goal = floor(random(seed * 3.1 + 17.3) * 3.0) - 1.0;

    // The outline is a squircle whose sides we move. The right side stays put.
    // First the top and bottom, which close in on the goal.
    let overall = ease((cycle - HOLD - LAG * 0.5) / GLIDE);
    let top = mix(-1.0, goal * 0.75 - 0.25, overall);
    let bottom = mix(1.0, goal * 0.75 + 0.25, overall);
    let middle_y = (top + bottom) * 0.5;
    let half_height = (bottom - top) * 0.5;

    // Then the left side. Each height along it leaves at a slightly different
    // time, so it peels away from the leading corner but stays in one piece.
    let along = clamp((p.y - middle_y) / half_height, -1.0, 1.0);
    let delay = LAG * (1.0 - along * leader) * 0.5;
    let travel = ease((cycle - HOLD - delay) / GLIDE);
    let left = mix(-1.0, 0.92, travel);
    let middle_x = (left + 1.0) * 0.5;
    let half_width = (1.0 - left) * 0.5;

    // 1.0 exactly on the moving outline.
    let q = abs(vec2<f32>((p.x - middle_x) / half_width, (p.y - middle_y) / half_height));
    let d = pow(pow(q.x, EXPONENT) + pow(q.y, EXPONENT), 1.0 / EXPONENT);
    // Turn that into a real distance, so the glow stays the same thickness
    // however squashed the shape gets.
    let slope = length(vec2<f32>(dpdx(d), dpdy(d))) / length(dpdx(p));
    let dist = abs(d - 1.0) / max(slope, 0.5);

    let core = exp(-dist * 24.0);
    let halo = exp(-dist * 6.0);

    // A soft glint that sweeps around the outline.
    let angle = atan2(p.y - middle_y, p.x - middle_x);
    let glint = pow(0.5 + 0.5 * cos(angle - globals.time * speed * 2.5), 6.0) * (1.0 - travel);

    // Ease in at the edge and ease out on the right.
    let fade = smoothstep(0.0, 0.15, cycle) * (1.0 - smoothstep(0.8, 1.0, cycle));

    let tint = mix(vec3<f32>(0.1, 0.6, 1.0), vec3<f32>(0.7, 0.2, 1.0), variation);
    let background = vec3<f32>(0.01, 0.01, 0.03);
    let color = background + (tint * halo * 0.7 + vec3<f32>(core) * (0.5 + glint * 0.6)) * fade;

    return vec4<f32>(color, 1.0);
}
