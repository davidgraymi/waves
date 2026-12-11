#import bevy_sprite::mesh2d_vertex_output::VertexOutput
#import bevy_sprite::mesh2d_view_bindings::globals

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> speed: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var<uniform> variation: f32;

const PERIOD: f32 = 4.0;     // seconds per pulse
const HOLD: f32 = 0.2;       // fraction of each pulse spent shining at the edge
const WOBBLE: f32 = 0.06;    // how uneven the ring gets while moving
const EXPONENT: f32 = 18.0;  // match .exponent() in main.rs

// Like smoothstep, but with an even gentler start and stop.
fn ease(x: f32) -> f32 {
    let c = clamp(x, 0.0, 1.0);
    return c * c * c * (c * (c * 6.0 - 15.0) + 10.0);
}

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let p = in.uv * 2.0 - 1.0;
    let t = globals.time * speed;
    let angle = atan2(p.y, p.x);

    // Like length(p), but squircle-shaped: 0.0 at the center, 1.0 on the whole edge.
    let q = abs(p);
    let d = pow(pow(q.x, EXPONENT) + pow(q.y, EXPONENT), 1.0 / EXPONENT);

    // Where we are in the current pulse, 0.0 to 1.0.
    let cycle = fract(t / PERIOD);
    // 0.0 while holding at the edge, then glides to 1.0 as the light travels in.
    let travel = ease((cycle - HOLD) / (0.95 - HOLD));

    // Slow, broad ripples make the ring irregular without any jitter.
    let uneven = sin(angle * 2.0 + t * 1.3) * 0.6 + sin(angle * 3.0 - t * 0.9) * 0.4;
    // Zero at the start and end, so all sides leave and arrive together.
    let envelope = sin(travel * 3.14159);
    let radius = 1.0 - travel + uneven * WOBBLE * envelope;

    // Brightness falls off with distance from the ring.
    let dist = abs(d - radius);
    let core = exp(-dist * 24.0);
    let halo = exp(-dist * 6.0);

    // A soft glint that sweeps around the ring.
    let glint = pow(0.5 + 0.5 * cos(angle - t * 2.5), 6.0) * (1.0 - travel);

    // Ease in at the edge and ease out at the center.
    let fade = smoothstep(0.0, 0.25, cycle) * (1.0 - smoothstep(0.75, 1.0, cycle));
    // A gentle bloom when everything meets in the middle.
    let bloom = exp(-d * d * 12.0) * smoothstep(0.65, 0.85, cycle) * (1.0 - smoothstep(0.85, 1.0, cycle));

    // Slightly different tint per squircle.
    let tint = mix(vec3<f32>(0.1, 0.6, 1.0), vec3<f32>(0.7, 0.2, 1.0), variation);
    let background = vec3<f32>(0.01, 0.01, 0.03);

    let ring_light = (tint * halo * 0.7 + vec3<f32>(core) * (0.5 + glint * 0.6)) * fade;
    let color = background + ring_light + (tint + 0.2) * bloom * 0.8;

    return vec4<f32>(color, 1.0);
}
