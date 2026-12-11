use bevy::prelude::*;
use bevy::render::render_resource::AsBindGroup;
use bevy::shader::ShaderRef;
use bevy::sprite_render::{Material2d, Material2dPlugin};
use waves::Squircle;

const COLUMNS: u32 = 5;
const ROWS: u32 = 4;
const SIZE: f32 = 150.0;
const GAP: f32 = 8.0;
/// Corner shape: 2 is a circle, higher is boxier.
const EXPONENT: f32 = 14.0;

fn main() {
    App::new()
        .insert_resource(ClearColor(Color::WHITE))
        .add_plugins((
            DefaultPlugins,
            Material2dPlugin::<SquircleMaterial>::default(),
        ))
        .add_systems(Startup, setup)
        .run();
}

/// Colors the squircle with `assets/shaders/loading.wgsl`.
#[derive(Asset, TypePath, AsBindGroup, Clone)]
struct SquircleMaterial {
    #[uniform(0)]
    speed: f32,
    /// 0.0 to 1.0: offsets the timing and random choices.
    #[uniform(1)]
    variation: f32,
    /// Shape in the field: 0 dots, 1 squares, 2 diamonds, 3 rings, 4 dashes.
    #[uniform(2)]
    shape: u32,
    /// Tint: 0 neutral, 1 cool, 2 warm, 3 lilac.
    #[uniform(3)]
    palette: u32,
    /// Sweep goes: 0 right, 1 left, 2 down, 3 up.
    #[uniform(4)]
    direction: u32,
    /// Must match the mesh, so the shader can find its edges.
    #[uniform(5)]
    exponent: f32,
}

impl Material2d for SquircleMaterial {
    fn fragment_shader() -> ShaderRef {
        "shaders/loading.wgsl".into()
    }
}

fn setup(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<SquircleMaterial>>,
) {
    commands.spawn(Camera2d);

    // Every squircle has the same shape, so they can share one mesh.
    let mesh = meshes.add(Squircle::new(SIZE).exponent(EXPONENT));
    let spacing = SIZE + GAP;

    for row in 0..ROWS {
        for column in 0..COLUMNS {
            // Offset by half the grid so it's centered on the screen.
            let x = (column as f32 - (COLUMNS - 1) as f32 / 2.0) * spacing;
            let y = ((ROWS - 1) as f32 / 2.0 - row as f32) * spacing;
            let index = row * COLUMNS + column;
            let variation = index as f32 / (ROWS * COLUMNS - 1).max(1) as f32;

            commands.spawn((
                Mesh2d(mesh.clone()),
                MeshMaterial2d(materials.add(SquircleMaterial {
                    // Between 0.8 and 1.2, so neighbors drift out of step.
                    speed: 0.8 + (index * 7 % 5) as f32 * 0.1,
                    variation,
                    // 5 shapes and 4 colors: all 20 combinations appear once.
                    shape: index % 5,
                    palette: index % 4,
                    direction: row % 4,
                    exponent: EXPONENT,
                })),
                Transform::from_xyz(x, y, 0.0),
            ));
        }
    }
}
