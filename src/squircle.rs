//! A squircle (superellipse) usable from both Bevy and nannou.
//!
//! Bevy:   `Mesh2d(meshes.add(Squircle::new(200.0)))`
//! nannou: `draw.squircle(Squircle::new(200.0)).color(WHITE);`

use std::f32::consts::TAU;

use bevy::asset::RenderAssetUsages;
use bevy::mesh::{Indices, PrimitiveTopology};
use bevy::prelude::*;
use nannou::prelude::{Draw, Drawing, primitive::Polygon};

/// The shape `|x/a|^n + |y/b|^n = 1`, centred on the origin.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Squircle {
    /// Half of the width and height (`a` and `b`).
    pub half_size: Vec2,
    /// `n`: 2 is an ellipse, 4 is the classic squircle, higher is boxier.
    /// Must be greater than zero.
    pub exponent: f32,
    /// Number of points around the outline (at least 3).
    pub resolution: usize,
}

impl Default for Squircle {
    fn default() -> Self {
        Self {
            half_size: Vec2::splat(50.0),
            exponent: 4.0,
            resolution: 128,
        }
    }
}

impl Squircle {
    /// A squircle `size` wide and `size` tall.
    pub fn new(size: f32) -> Self {
        Self::from_size(Vec2::splat(size))
    }

    /// A squircle with independent width and height.
    pub fn from_size(size: Vec2) -> Self {
        Self {
            half_size: size / 2.0,
            ..default()
        }
    }

    pub fn exponent(mut self, exponent: f32) -> Self {
        self.exponent = exponent;
        self
    }

    pub fn resolution(mut self, resolution: usize) -> Self {
        self.resolution = resolution;
        self
    }

    /// Outline points, counter-clockwise, starting at the rightmost point.
    pub fn points(&self) -> impl Iterator<Item = Vec2> + use<> {
        let Self {
            half_size,
            exponent,
            resolution,
        } = *self;
        let resolution = resolution.max(3);
        let power = 2.0 / exponent;

        (0..resolution).map(move |i| {
            let (sin, cos) = (i as f32 / resolution as f32 * TAU).sin_cos();
            half_size
                * Vec2::new(
                    cos.abs().powf(power).copysign(cos),
                    sin.abs().powf(power).copysign(sin),
                )
        })
    }
}

impl From<Squircle> for Mesh {
    /// A filled triangle fan around the centre.
    fn from(squircle: Squircle) -> Self {
        let outline: Vec<Vec2> = squircle.points().collect();
        let count = outline.len() as u32;
        let vertices = std::iter::once(Vec2::ZERO).chain(outline);
        let size = squircle.half_size * 2.0;

        let positions: Vec<[f32; 3]> = vertices.clone().map(|p| p.extend(0.0).into()).collect();
        let uvs: Vec<[f32; 2]> = vertices
            .map(|p| (Vec2::new(p.x, -p.y) / size + 0.5).into())
            .collect();
        let normals = vec![[0.0, 0.0, 1.0]; positions.len()];
        let indices = (0..count)
            .flat_map(|i| [0, i + 1, (i + 1) % count + 1])
            .collect();

        Mesh::new(
            PrimitiveTopology::TriangleList,
            RenderAssetUsages::default(),
        )
        .with_inserted_attribute(Mesh::ATTRIBUTE_POSITION, positions)
        .with_inserted_attribute(Mesh::ATTRIBUTE_NORMAL, normals)
        .with_inserted_attribute(Mesh::ATTRIBUTE_UV_0, uvs)
        .with_inserted_indices(Indices::U32(indices))
    }
}

/// Adds `draw.squircle(..)` to nannou.
pub trait DrawSquircle {
    /// Draw a squircle. Chain `.xy()`, `.color()`, `.rotate()` etc. as usual.
    fn squircle(&self, squircle: Squircle) -> Drawing<'_, Polygon>;
}

impl DrawSquircle for Draw {
    fn squircle(&self, squircle: Squircle) -> Drawing<'_, Polygon> {
        self.polygon().points(squircle.points())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn points_lie_on_the_curve() {
        let s = Squircle::from_size(Vec2::new(200.0, 100.0));
        for p in s.points() {
            let q = (p / s.half_size).abs();
            let value = q.x.powf(s.exponent) + q.y.powf(s.exponent);
            assert!((value - 1.0).abs() < 1e-4, "{p} gave {value}");
        }
    }

    #[test]
    fn mesh_has_one_triangle_per_outline_point() {
        let mesh = Mesh::from(Squircle::new(10.0).resolution(16));
        assert_eq!(mesh.count_vertices(), 17);
        assert_eq!(mesh.indices().unwrap().len(), 48);
    }
}
