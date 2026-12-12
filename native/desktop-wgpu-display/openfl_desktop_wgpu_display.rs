use std::borrow::Cow;
use std::cell::RefCell;
use std::collections::HashMap;
use std::future::Future;
use std::sync::Arc;
use std::task::{Context, Poll, Waker};

use flight_sdk::render_wgpu::{
    WgpuRenderState, get_wgpu_blend_state, get_wgpu_render_state_native_device,
    get_wgpu_render_state_runtime, get_wgpu_render_state_runtime_mut,
};
use flight_sdk::scene2d_wgpu::contract::flush_wgpu_quad_batch_writer;
use serde_json::Value;
use wgpu::{naga, util::DeviceExt};

use crate::openfl_desktop_wgpu_filter::{UniformBlock, parse_glsl, uniform_layout};

#[derive(Eq, Hash, PartialEq)]
pub(super) struct DisplaySource {
    vertex: String,
    fragment: String,
    pub(super) textures: Vec<String>,
}

impl DisplaySource {
    pub(super) fn from_json(value: &Value) -> Option<Self> {
        Some(Self {
            vertex: value["vertex"].as_str()?.to_owned(),
            fragment: value["fragment"].as_str()?.to_owned(),
            textures: value["textures"].as_array()?.iter()
                .filter_map(|input| input.as_str().map(str::to_owned)).collect(),
        })
    }
}

pub(super) struct DisplayPipeline {
    layout: wgpu::BindGroupLayout,
    pipeline: wgpu::RenderPipeline,
    attributes: Vec<(String, wgpu::VertexAttribute)>,
    vertex_stride: u64,
    vertex_uniforms: UniformBlock,
    fragment_uniforms: UniformBlock,
}

type PipelineKey = (Arc<DisplaySource>, Option<String>, wgpu::TextureFormat);
type Pipelines = HashMap<PipelineKey, Option<Arc<DisplayPipeline>>>;

thread_local! {
    static PROGRAMS: RefCell<HashMap<wgpu::Device, Pipelines>> = RefCell::new(HashMap::new());
}

pub(super) fn clear_programs(state: &mut WgpuRenderState) {
    let device = get_wgpu_render_state_native_device(state).device;
    PROGRAMS.with_borrow_mut(|programs| programs.remove(&device));
}

pub(super) fn get_pipeline(
    state: &WgpuRenderState, source: &Arc<DisplaySource>, blend: Option<&String>,
) -> Option<Arc<DisplayPipeline>> {
    let device = get_wgpu_render_state_native_device(state).device;
    let format = get_wgpu_render_state_runtime(state).current_color_format.unwrap_or(state.format);
    PROGRAMS.with_borrow_mut(|programs| {
        programs.entry(device.clone()).or_default()
            .entry((source.clone(), blend.cloned(), format))
            .or_insert_with(|| DisplayPipeline::compile(&device, source, blend, format)
                .inspect_err(|error| eprintln!("OpenFL Winit display shader: {error}")).ok().map(Arc::new))
            .clone()
    })
}

impl DisplayPipeline {
    fn compile(device: &wgpu::Device, source: &DisplaySource, blend: Option<&String>, format: wgpu::TextureFormat) -> Result<Self, String> {
        let vertex = parse_glsl(&source.vertex, naga::ShaderStage::Vertex)?;
        let fragment = parse_glsl(&source.fragment, naga::ShaderStage::Fragment)?;
        let entry = vertex.entry_points.first().ok_or("Display GLSL has no vertex entry point")?;
        let mut attributes = Vec::new();
        let mut vertex_stride = 0;
        for argument in &entry.function.arguments {
            let Some(naga::Binding::Location { location, .. }) = &argument.binding else {
                continue;
            };
            let name = argument.name.clone().ok_or("Unnamed display vertex input")?;
            let format = match vertex.types[argument.ty].inner {
                naga::TypeInner::Scalar(naga::Scalar { kind: naga::ScalarKind::Float, width: 4 }) => wgpu::VertexFormat::Float32,
                naga::TypeInner::Vector { size, scalar: naga::Scalar { kind: naga::ScalarKind::Float, width: 4 } } => {
                    match size {
                        naga::VectorSize::Bi => wgpu::VertexFormat::Float32x2,
                        naga::VectorSize::Tri => wgpu::VertexFormat::Float32x3,
                        naga::VectorSize::Quad => wgpu::VertexFormat::Float32x4,
                    }
                }
                _ => return Err(format!("Unsupported display vertex input {name}")),
            };
            attributes.push((name, wgpu::VertexAttribute { format, offset: vertex_stride, shader_location: *location }));
            vertex_stride += format.size();
        }
        let vertex_attributes: Vec<_> = attributes.iter().map(|(_, attribute)| *attribute).collect();
        let vertex_uniforms = uniform_layout(&vertex, 0)?;
        let fragment_uniforms = uniform_layout(&fragment, 1)?;
        let scope = device.push_error_scope(wgpu::ErrorFilter::Validation);
        let mut entries = Vec::new();
        for (binding, block, visibility) in [
            (0, &vertex_uniforms, wgpu::ShaderStages::VERTEX),
            (1, &fragment_uniforms, wgpu::ShaderStages::FRAGMENT),
        ] {
            if let Some(size) = wgpu::BufferSize::new(block.size as u64) {
                entries.push(wgpu::BindGroupLayoutEntry {
                    binding, visibility, count: None,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: Some(size),
                    },
                });
            }
        }
        let visibility = wgpu::ShaderStages::VERTEX_FRAGMENT;
        for index in 0..source.textures.len() as u32 {
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: index * 2 + 2, visibility, count: None,
                ty: wgpu::BindingType::Texture {
                    sample_type: wgpu::TextureSampleType::Float { filterable: true },
                    view_dimension: wgpu::TextureViewDimension::D2, multisampled: false,
                },
            });
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: index * 2 + 3, visibility, count: None,
                ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
            });
        }
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("OpenFL display shader bindings"), entries: &entries,
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
        });
        let vertex = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("OpenFL display vertex"), source: wgpu::ShaderSource::Naga(Cow::Owned(vertex)),
        });
        let fragment = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("OpenFL display fragment"), source: wgpu::ShaderSource::Naga(Cow::Owned(fragment)),
        });
        let stencil = wgpu::StencilFaceState { compare: wgpu::CompareFunction::Equal, ..Default::default() };
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("OpenFL display shader"),
            layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &vertex, entry_point: Some("main"), compilation_options: Default::default(),
                buffers: &[Some(wgpu::VertexBufferLayout {
                    array_stride: vertex_stride, step_mode: wgpu::VertexStepMode::Vertex,
                    attributes: &vertex_attributes,
                })],
            },
            fragment: Some(wgpu::FragmentState {
                module: &fragment, entry_point: Some("main"), compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState {
                    format, blend: Some(get_wgpu_blend_state(blend)), write_mask: wgpu::ColorWrites::ALL,
                })],
            }),
            depth_stencil: Some(wgpu::DepthStencilState {
                format: wgpu::TextureFormat::Depth24PlusStencil8, depth_write_enabled: Some(false),
                depth_compare: Some(wgpu::CompareFunction::Always),
                stencil: wgpu::StencilState { front: stencil, back: stencil, read_mask: 0xff, write_mask: 0 },
                bias: Default::default(),
            }),
            primitive: Default::default(), multisample: Default::default(), multiview_mask: None, cache: None,
        });
        // The native WebGPU implementation resolves its error scopes synchronously.
        let mut error = std::pin::pin!(scope.pop());
        match error.as_mut().poll(&mut Context::from_waker(Waker::noop())) {
            Poll::Ready(None) => Ok(Self { layout, pipeline, attributes, vertex_stride, vertex_uniforms, fragment_uniforms }),
            Poll::Ready(Some(error)) => Err(error.to_string()),
            Poll::Pending => Err("Display shader validation did not complete".to_owned()),
        }
    }

    pub(super) fn draw(
        &self, state: &mut WgpuRenderState, positions: &[f32], indices: &[u16],
        textures: &[(wgpu::TextureView, wgpu::Sampler)], value: impl Fn(&str, usize) -> f64,
        attribute_value: impl Fn(&str, usize, usize, usize) -> f32,
    ) {
        if indices.is_empty() {
            return;
        }
        flush_wgpu_quad_batch_writer(state);
        let device = get_wgpu_render_state_native_device(state).device;
        let uniform_buffer = |block: &UniformBlock| {
            (block.size > 0).then(|| device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("OpenFL display uniforms"), contents: &block.encode(&value), usage: wgpu::BufferUsages::UNIFORM,
            }))
        };
        let vertex = uniform_buffer(&self.vertex_uniforms);
        let fragment = uniform_buffer(&self.fragment_uniforms);
        let mut entries = Vec::new();
        for (binding, uniform) in [vertex.as_ref(), fragment.as_ref()].into_iter().enumerate() {
            if let Some(uniform) = uniform {
                entries.push(wgpu::BindGroupEntry { binding: binding as u32, resource: uniform.as_entire_binding() });
            }
        }
        for (i, (view, sampler)) in textures.iter().enumerate() {
            entries.push(wgpu::BindGroupEntry { binding: 2 + 2 * i as u32, resource: wgpu::BindingResource::TextureView(view) });
            entries.push(wgpu::BindGroupEntry { binding: 3 + 2 * i as u32, resource: wgpu::BindingResource::Sampler(sampler) });
        }
        let group = device.create_bind_group(&wgpu::BindGroupDescriptor { label: None, layout: &self.layout, entries: &entries });
        let mut bytes = Vec::with_capacity(positions.len() / 2 * self.vertex_stride as usize);
        for (vertex, position) in positions.chunks_exact(2).enumerate() {
            for (name, attribute) in &self.attributes {
                let components = attribute.format.size() as usize / 4;
                for component in 0..components {
                    let value = if name == "a_position" {
                        position[component]
                    } else {
                        attribute_value(name, components, vertex, component)
                    };
                    bytes.extend(value.to_le_bytes());
                }
            }
        }
        let vertices = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("OpenFL display vertices"), contents: &bytes, usage: wgpu::BufferUsages::VERTEX,
        });
        let index_bytes: Vec<_> = indices.iter().copied().flat_map(u16::to_le_bytes).collect();
        let index_buffer = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("OpenFL display triangles"), contents: &index_bytes, usage: wgpu::BufferUsages::INDEX,
        });
        let runtime = get_wgpu_render_state_runtime_mut(state);
        if let Some(pass) = runtime.render_pass.as_mut() {
            pass.set_pipeline(&self.pipeline);
            pass.set_stencil_reference(runtime.current_mask_depth);
            pass.set_bind_group(0, &group, &[]);
            pass.set_vertex_buffer(0, vertices.slice(..));
            pass.set_index_buffer(index_buffer.slice(..), wgpu::IndexFormat::Uint16);
            pass.draw_indexed(0..indices.len() as u32, 0, 0..1);
        }
    }
}
