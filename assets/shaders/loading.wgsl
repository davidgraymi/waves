// An "image is generating" placeholder: drifting color, a field of dots,
// and a light that sweeps from one edge to the other.

#import bevy_sprite::mesh2d_vertex_output::VertexOutput
#import bevy_sprite::mesh2d_view_bindings::globals

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> speed: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var<uniform> variation: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(2) var<uniform> shape: u32;
@group(#{MATERIAL_BIND_GROUP}) @binding(3) var<uniform> palette: u32;
@group(#{MATERIAL_BIND_GROUP}) @binding(4) var<uniform> direction: u32;
@group(#{MATERIAL_BIND_GROUP}) @binding(5) var<uniform> exponent: f32;

const PERIOD: f32 = 2.6;     // seconds per sweep
const HOLD: f32 = 0.12;      // fraction of a sweep spent shining at the edge
const GLIDE: f32 = 0.58;     // fraction of a sweep each part of the edge spends moving
const LAG: f32 = 0.17;       // how far the trailing left corner falls behind the leading one
const RETURN: f32 = 0.78;    // when in a sweep the next edge starts easing back in
const SPACING: f32 = 4.0;   // distance between dots, the same on any size of card

// How far each card may stray from the values above: 0.3 means up to 30% either way.
const PERIOD_RANDOM: f32 = 0.3;
const HOLD_RANDOM: f32 = 0.4;
const GLIDE_RANDOM: f32 = 0.12;
const LAG_RANDOM: f32 = 0.5;
const RETURN_RANDOM: f32 = 0.05;
const SPACING_RANDOM: f32 = 0.35;

const WAVE: f32 = 0.48;      // how far the moving edge can ripple; 0.0 is a smooth curve

// This sweep's ripple, different every time.
var<private> wave_size: f32;
var<private> wave_bends: vec2<f32>;  // how many bends in each of two ripples
var<private> wave_shift: vec2<f32>;  // where along the edge each ripple starts

// This card's own values, set at the start of `fragment`.
var<private> period: f32;
var<private> hold: f32;
var<private> glide: f32;
var<private> lag: f32;
var<private> comeback: f32;
var<private> spacing: f32;

// A "random" number from 0.0 to 1.0. The same seed always gives the same number.
fn random(seed: f32) -> f32 {
    return fract(sin(seed * 12.9898) * 43758.5453);
}

// `base`, nudged up or down by a random share of up to `amount`.
// `key` makes each setting get a different random number.
fn jitter(base: f32, amount: f32, key: f32) -> f32 {
    return base * (1.0 + amount * (random(variation * 91.7 + key) * 2.0 - 1.0));
}

fn randomize() {
    period = jitter(PERIOD, PERIOD_RANDOM, 1.3);
    hold = jitter(HOLD, HOLD_RANDOM, 2.9);
    lag = jitter(LAG, LAG_RANDOM, 4.1);
    comeback = jitter(RETURN, RETURN_RANDOM, 5.7);
    spacing = jitter(SPACING, SPACING_RANDOM, 7.3);
    // Capped so the edge always finishes crossing before it has faded out.
    glide = min(jitter(GLIDE, GLIDE_RANDOM, 8.9), 0.9 - hold - lag);
}

// Smooth random blobs: random values on a grid, blended together.
fn noise(p: vec2<f32>) -> f32 {
    let cell = floor(p);
    let f = fract(p);
    let blend = f * f * (3.0 - 2.0 * f);
    let n = cell.x + cell.y * 57.0;
    return mix(
        mix(random(n), random(n + 1.0), blend.x),
        mix(random(n + 57.0), random(n + 58.0), blend.x),
        blend.y,
    );
}

// Like smoothstep, but with an even gentler start and stop.
fn ease(x: f32) -> f32 {
    let c = clamp(x, 0.0, 1.0);
    return c * c * c * (c * (c * 6.0 - 15.0) + 10.0);
}

fn squircle(q: vec2<f32>) -> f32 {
    let a = abs(q);
    return pow(pow(a.x, exponent) + pow(a.y, exponent), 1.0 / exponent);
}

// Picks a new ripple shape. `seed` changes once per sweep.
fn randomize_wave(seed: f32) {
    wave_size = WAVE * (0.6 + 0.4 * random(seed + 3.1));
    wave_bends = vec2<f32>(2.2 + 1.2 * random(seed + 5.3), 3.6 + 1.2 * random(seed + 7.7));
    wave_shift = vec2<f32>(random(seed + 9.2), random(seed + 11.4)) * 6.283;
}

// The lit shape is the card, minus everything left of the moving edge.
// Returns how far `p` is past (x) the card's outline and (y) the moving edge.
// Negative means inside.
fn sweep(p: vec2<f32>, cycle: f32, leader: f32) -> vec2<f32> {
    // Each height leaves at a slightly different time, leading corner first.
    let delay = lag * (1.0 - clamp(p.y, -1.0, 1.0) * leader) * 0.5;
    let travel = ease((cycle - hold - delay) / glide);
    // Half the card's width at this height.
    let width = pow(1.0 - pow(min(abs(p.y), 0.9999), exponent), 1.0 / exponent);
    // Starts exactly on the left edge and lands exactly on the right edge.
    // Two ripples that slide in opposite directions as the edge travels.
    let ripple = 0.8 * sin(p.y * wave_bends.x + wave_shift.x + cycle * 3.0)
        + 0.2 * sin(p.y * wave_bends.y + wave_shift.y - cycle * 4.0);
    // No ripple at the start or end, so it leaves and lands exactly on the edges.
    let loose = 4.0 * travel * (1.0 - travel);
    let front = width * (2.0 * travel - 1.0) + ripple * loose * wave_size;
    return vec2<f32>(squircle(p) - 1.0, front - p.x);
}

// Three off-white background washes, then a gray for the dots.
// The tints are barely there; the cards should read as white.
fn colors(index: u32) -> mat4x3<f32> {
    switch index {
        // cool
        case 1u: {
            return mat4x3<f32>(
                vec3<f32>(0.830, 0.845, 0.865), vec3<f32>(0.860, 0.870, 0.885),
                vec3<f32>(0.815, 0.830, 0.855), vec3<f32>(0.450, 0.480, 0.540));
        }
        // warm
        case 2u: {
            return mat4x3<f32>(
                vec3<f32>(0.865, 0.850, 0.832), vec3<f32>(0.885, 0.875, 0.860),
                vec3<f32>(0.855, 0.835, 0.815), vec3<f32>(0.540, 0.490, 0.450));
        }
        // lilac
        case 3u: {
            return mat4x3<f32>(
                vec3<f32>(0.848, 0.840, 0.865), vec3<f32>(0.875, 0.868, 0.885),
                vec3<f32>(0.835, 0.825, 0.855), vec3<f32>(0.490, 0.460, 0.540));
        }
        // neutral
        default: {
            return mat4x3<f32>(
                vec3<f32>(0.845, 0.845, 0.848), vec3<f32>(0.875, 0.875, 0.877),
                vec3<f32>(0.825, 0.825, 0.830), vec3<f32>(0.480, 0.480, 0.500));
        }
    }
}

// Turns the card so the same left-to-right sweep can run in any direction.
fn orient(p: vec2<f32>) -> vec2<f32> {
    switch direction {
        case 1u: { return vec2<f32>(-p.x, p.y); }
        case 2u: { return vec2<f32>(p.y, p.x); }
        case 3u: { return vec2<f32>(-p.y, p.x); }
        default: { return p; }
    }
}

// Distance from the edge of one mark in the field (negative means inside).
fn mark(p: vec2<f32>, size: f32) -> f32 {
    let a = abs(p);
    switch shape {
        case 1u: { return max(a.x, a.y) - size * 0.9; }                  // square
        case 2u: { return (a.x + a.y) - size * 1.35; }                   // diamond
        case 3u: { return abs(length(p) - size * 1.4) - size * 0.3; }         // ring
        case 4u: { return max(a.x - size * 1.7, a.y - size * 0.35); }    // dash
        default: { return length(p) - size; }                            // dot
    }
}

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    randomize();
    let p = in.uv * 2.0 - 1.0;
    // The offset keeps cards from moving in unison.
    let time = globals.time * speed + variation * 11.0;

    // --- The sweeping light ---
    let t = time / period;
    let cycle = fract(t);
    let seed = floor(t) % 500.0 + variation * 71.0;
    // Which left corner leaves first: -1.0 is the top, 1.0 is the bottom.
    // The size of the number is how slanted the edge is as it leaves.
    let leader = select(-1.0, 1.0, random(seed) > 0.5) * (0.2 + 0.8 * random(seed + 1.9));
    randomize_wave(seed);

    let d = sweep(orient(p), cycle, leader);
    // Turn both into real distances so the glow has an even thickness. This is
    // done before combining them, which avoids a seam where they meet.
    let pixel = length(dpdx(p));
    let slope = vec2<f32>(
        length(vec2<f32>(dpdx(d.x), dpdy(d.x))),
        length(vec2<f32>(dpdx(d.y), dpdy(d.y))),
    ) / pixel;
    let real = d / max(slope, vec2<f32>(0.5));
    let dist = abs(max(real.x, real.y));
    // The moving edge fades out as it lands on the right...
    let fade = 1.0 - smoothstep(0.76, 0.96, cycle);
    // ...while the next one is already easing in around the whole card. It hits
    // full brightness exactly as the sweep restarts, so there's no jump.
    let arriving = ease((cycle - comeback) / (1.0 - comeback));
    let edge_dist = abs(real.x);
    let core = max(exp(-dist * 60.0) * fade, exp(-edge_dist * 60.0) * arriving);
    let halo = max(exp(-dist * 7.0) * fade, exp(-edge_dist * 7.0) * arriving);

    // --- Soft color drifting underneath, like an image not yet in focus ---
    let drift = time * 0.18;
    let a = noise(p * 1.3 + vec2<f32>(drift, -drift * 0.7));
    let b = noise(p * 1.7 + vec2<f32>(-drift * 0.8, drift) + 11.0);
    let c = colors(palette);
    let hue = mix(mix(c[0], c[1], smoothstep(0.25, 0.75, a)), c[2], smoothstep(0.55, 0.9, b));
    // Mostly near-white, with soft patches of color.
    var color = mix(vec3<f32>(0.855, 0.855, 0.86), hue, smoothstep(0.25, 0.95, (a + b) * 0.6));

    // --- A quiet field of dots that breathes, and brightens as the sweep passes ---
    // Half the card's size in screen units, so dots don't scale with the card.
    let half_size = length(dpdx(in.world_position.xy)) / pixel;
    let dots = half_size / spacing;
    let grid = p * dots;
    let from_center = fract(grid) - 0.5;
    let spot = (floor(grid) + 0.5) / dots;
    let swell = smoothstep(0.3, 0.9, noise(spot * 2.0 + vec2<f32>(time * 0.3, time * 0.17)));
    let near = sweep(orient(spot), cycle, leader);
    let lit = max(exp(-abs(max(near.x, near.y)) * 8.0) * fade, exp(-abs(near.x) * 8.0) * arriving);
    let radius = 0.075 + 0.025 * swell + 0.03 * lit;
    let soft = length(fwidth(grid)) * 0.7;
    let dot_shape = 1.0 - smoothstep(-soft, soft, mark(from_center, radius));
    color = mix(color, c[3], dot_shape * (0.16 + 0.22 * swell + 0.45 * lit));

    // The shine is pure white, bright against the off-white card.
    color = mix(color, vec3<f32>(1.0), halo * 0.85);
    color = mix(color, vec3<f32>(1.0), core);

    // --- A faint border so the card's shape is always visible ---
    let edge = squircle(p);
    color = mix(color, vec3<f32>(0.76, 0.76, 0.78), smoothstep(1.0 - 2.5 * fwidth(edge), 1.0, edge));

    return vec4<f32>(color, 1.0);
}
