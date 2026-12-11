use bevy::prelude::*;
use bevy::render::render_resource::AsBindGroup;
use bevy::shader::ShaderRef;
use bevy::sprite_render::{Material2d, Material2dPlugin};
use waves::Squircle;

const COLUMNS: u32 = 5;
const ROWS: u32 = 4;
const SIZE: f32 = 140.0;
const GAP: f32 = 16.0;

fn main() {
    App::new()
        .add_plugins((
            DefaultPlugins,
            Material2dPlugin::<SquircleMaterial>::default(),
        ))
        .add_systems(Startup, setup)
        .run();
}

/// Colors the squircle with `assets/shaders/squircle.wgsl`.
#[derive(Asset, TypePath, AsBindGroup, Clone)]
struct SquircleMaterial {
    #[uniform(0)]
    speed: f32,
    /// 0.0 to 1.0: shifts the wave spacing and colors.
    #[uniform(1)]
    variation: f32,
}

impl Material2d for SquircleMaterial {
    fn fragment_shader() -> ShaderRef {
        "shaders/squircle.wgsl".into()
    }
}

fn setup(
    mut commands: Commands,
    mut meshes: ResMut<Assets<Mesh>>,
    mut materials: ResMut<Assets<SquircleMaterial>>,
) {
    commands.spawn(Camera2d);

    // Every squircle has the same shape, so they can share one mesh.
    let mesh = meshes.add(Squircle::new(SIZE).exponent(18.0));
    let spacing = SIZE + GAP;

    for row in 0..ROWS {
        for column in 0..COLUMNS {
            // Offset by half the grid so it's centered on the screen.
            let x = (column as f32 - (COLUMNS - 1) as f32 / 2.0) * spacing;
            let y = ((ROWS - 1) as f32 / 2.0 - row as f32) * spacing;
            let variation = (row * COLUMNS + column) as f32 / (ROWS * COLUMNS - 1) as f32;

            commands.spawn((
                Mesh2d(mesh.clone()),
                MeshMaterial2d(materials.add(SquircleMaterial {
                    speed: 1.0,
                    variation,
                })),
                Transform::from_xyz(x, y, 0.0),
            ));
        }
    }
}
