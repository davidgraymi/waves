#import bevy_sprite::mesh2d_vertex_output::VertexOutput
#import bevy_sprite::mesh2d_view_bindings::globals

@group(#{MATERIAL_BIND_GROUP}) @binding(0) var<uniform> speed: f32;
@group(#{MATERIAL_BIND_GROUP}) @binding(1) var<uniform> variation: f32;

// Runs once per pixel of the squircle, every frame.
@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let p = in.uv * 2.0 - 1.0;
    let d = length(p);              // 0.0 at the center, 1.0 at the middle of each edge
    let t = globals.time * speed;

    let wave = sin(d * 20.0 + t * 5.0);

    let ring = smoothstep(0.6, 0.9, wave);
    let color = mix(vec3<f32>(0.05, 0.05, 0.2), vec3<f32>(1.0, 0.5, 0.2), ring);

    return vec4<f32>(color, 1.0);
}
