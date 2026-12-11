#import bevy_sprite::mesh2d_vertex_output::VertexOutput
#import bevy_sprite::mesh2d_view_bindings::globals

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> speed: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var<uniform> variation: f32;

// Runs once per pixel of the squircle, every frame.
@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    // uv goes 0..1 across the face; shift so p is -1..1 with (0, 0) in the middle.
    let p = in.uv * 2.0 - 1.0;
    let t = globals.time * speed;
    // let d = length(p);

    // The pattern: overlapping waves. Change this to change the shapes.
    // `variation` is 0.0 to 1.0 and differs per squircle.
    let wave = sin(p.x * (4.0 + variation * 3.0) + t)
        + sin(p.y * (5.0 - variation * 3.0) - t * 1.3)
        + sin(length(p) * (4.0 + variation * 8.0) - t * 2.0);

    // The palette: maps the wave value to a color.
    let color = 0.5 + 0.5 * cos(6.28318 * (wave * 0.25 + variation + vec3<f32>(0.0, 0.33, 0.67)));

    return vec4<f32>(color, 1.0);
}
