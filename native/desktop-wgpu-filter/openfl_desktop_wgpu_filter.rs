use std::borrow::Cow;

use flight_sdk::effects_wgpu::contract::{
    EFFECT_VERTEX_WGSL, get_wgpu_effect_pass_state,
};
use flight_sdk::render_wgpu::{WgpuRenderState, WgpuTextureRenderTarget, get_wgpu_render_state_native_device};
use serde_json::Value;
use wgpu::{naga, util::DeviceExt};

struct Uniform {
    name: String,
    offset: usize,
    slots: Vec<(usize, naga::ScalarKind)>,
}

pub(super) struct UniformBlock {
    pub(super) size: usize,
    uniforms: Vec<Uniform>,
}

impl UniformBlock {
    pub(super) fn encode(&self, mut value: impl FnMut(&str, usize) -> f64) -> Vec<u8> {
        let mut bytes = vec![0; self.size];
        for uniform in &self.uniforms {
            for (index, &(offset, kind)) in uniform.slots.iter().enumerate() {
                let number = value(&uniform.name, index);
                let encoded = match kind {
                    naga::ScalarKind::Sint => (number as i32).to_le_bytes(),
                    naga::ScalarKind::Uint => (number as u32).to_le_bytes(),
                    _ => (number as f32).to_le_bytes(),
                };
                let start = uniform.offset + offset;
                bytes[start..start + 4].copy_from_slice(&encoded);
            }
        }
        bytes
    }
}

pub(crate) struct ShaderPipeline {
    layout: wgpu::BindGroupLayout,
    pipeline: wgpu::RenderPipeline,
    uniforms: UniformBlock,
}

impl ShaderPipeline {
    pub(crate) fn compile(
        state: &WgpuRenderState,
        source: &str,
        texture_count: usize,
        format: wgpu::TextureFormat,
        blend: &str,
    ) -> Result<Self, String> {
        let module = parse_glsl(source, naga::ShaderStage::Fragment)?;
        let uniforms = uniform_layout(&module, 0)?;
        let native = get_wgpu_render_state_native_device(state);
        let device = &native.device;
        let visible = wgpu::ShaderStages::FRAGMENT;
        let mut entries = Vec::with_capacity(texture_count * 2 + 1);
        if uniforms.size > 0 {
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: 0, visibility: visible, count: None,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false,
                    min_binding_size: wgpu::BufferSize::new(uniforms.size as u64),
                },
            });
        }
        for index in 0..texture_count as u32 {
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: index * 2 + 1, visibility: visible, count: None,
                ty: wgpu::BindingType::Texture {
                    sample_type: wgpu::TextureSampleType::Float { filterable: true },
                    view_dimension: wgpu::TextureViewDimension::D2, multisampled: false,
                },
            });
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: index * 2 + 2, visibility: visible, count: None,
                ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
            });
        }
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("OpenFL ShaderFilter bindings"), entries: &entries,
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
        });
        let vertex = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: None, source: wgpu::ShaderSource::Wgsl(EFFECT_VERTEX_WGSL.into()),
        });
        let fragment = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("OpenFL ShaderFilter"), source: naga_wgsl(&module)?,
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("OpenFL ShaderFilter"),
            layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &vertex, entry_point: Some("vs_main"),
                compilation_options: Default::default(), buffers: &[],
            },
            fragment: Some(wgpu::FragmentState {
                module: &fragment, entry_point: Some("main"), compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState {
                    format, blend: Some(filter_blend(blend)), write_mask: wgpu::ColorWrites::ALL,
                })],
            }),
            primitive: wgpu::PrimitiveState::default(),
            depth_stencil: None, multisample: wgpu::MultisampleState::default(),
            multiview_mask: None, cache: None,
        });
        Ok(Self { layout, pipeline, uniforms })
    }

    pub(crate) fn draw(
        &self,
        state: &mut WgpuRenderState,
        source: &WgpuTextureRenderTarget,
        destination: &WgpuTextureRenderTarget,
        textures: &[(wgpu::TextureView, wgpu::Sampler)],
        values: &Value,
    ) {
        let native = get_wgpu_render_state_native_device(state);
        let uniform_buffer = if self.uniforms.size > 0 {
            let bytes = self.uniforms.encode(|name, index| {
                if name == "openfl_TextureSize" {
                    if index == 0 { f64::from(source.width) } else { f64::from(source.height) }
                } else {
                    uniform_number(values, name, index)
                }
            });
            Some(native.device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("OpenFL ShaderFilter uniforms"), contents: &bytes, usage: wgpu::BufferUsages::UNIFORM,
            }))
        } else {
            None
        };
        let mut entries = Vec::new();
        if let Some(buffer) = &uniform_buffer {
            entries.push(wgpu::BindGroupEntry { binding: 0, resource: buffer.as_entire_binding() });
        }
        for (index, (view, sampler)) in textures.iter().enumerate() {
            entries.push(wgpu::BindGroupEntry { binding: 1 + index as u32 * 2,
                resource: wgpu::BindingResource::TextureView(view),
            });
            entries.push(wgpu::BindGroupEntry { binding: 2 + index as u32 * 2,
                resource: wgpu::BindingResource::Sampler(sampler),
            });
        }
        let group = native.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None, layout: &self.layout, entries: &entries,
        });
        let resources = get_wgpu_effect_pass_state(state);
        let mut pass = (resources.begin_pass)(state, Some(destination), wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT));
        pass.set_pipeline(&self.pipeline);
        pass.set_bind_group(0, &group, &[]);
        pass.draw(0..6, 0..1);
    }
}

fn filter_blend(blend: &str) -> wgpu::BlendState {
    use wgpu::{BlendFactor as Factor, BlendOperation as Operation};
    let (src_factor, dst_factor, operation) = match blend {
        "add" => (Factor::One, Factor::One, Operation::Add),
        "multiply" => (Factor::Dst, Factor::OneMinusSrcAlpha, Operation::Add),
        "screen" => (Factor::One, Factor::OneMinusSrc, Operation::Add),
        "subtract" => (Factor::One, Factor::One, Operation::ReverseSubtract),
        "darken" => (Factor::One, Factor::One, Operation::Min),
        "lighten" => (Factor::One, Factor::One, Operation::Max),
        _ => return wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING,
    };
    let component = wgpu::BlendComponent { src_factor, dst_factor, operation };
    wgpu::BlendState { color: component, alpha: component }
}

pub(super) fn uniform_number(values: &Value, name: &str, index: usize) -> f64 {
    let value = &values[name];
    let value = value.as_array().and_then(|array| array.get(index)).unwrap_or(value);
    value.as_f64().or_else(|| value.as_bool().map(|value| if value { 1.0 } else { 0.0 })).unwrap_or(0.0)
}

pub(super) fn parse_glsl(source: &str, stage: naga::ShaderStage) -> Result<naga::Module, String> {
    let module = naga::front::glsl::Frontend::default()
        .parse(&naga::front::glsl::Options::from(stage), source)
        .map_err(|errors| errors.emit_to_string(source))?;
    naga::valid::Validator::new(naga::valid::ValidationFlags::all(), naga::valid::Capabilities::empty())
        .validate(&module).map_err(|error| error.emit_to_string(source))?;
    Ok(module)
}

/// Writes validated naga IR as WGSL for wgpu. Flight's `glsl-to-wgsl` feature supplies naga's
/// GLSL front end and WGSL writer, so wgpu needs neither its `glsl` nor its `naga-ir` feature.
pub(super) fn naga_wgsl(module: &naga::Module) -> Result<wgpu::ShaderSource<'static>, String> {
    let info = naga::valid::Validator::new(naga::valid::ValidationFlags::all(), naga::valid::Capabilities::all())
        .validate(module).map_err(|error| error.to_string())?;
    let wgsl = naga::back::wgsl::write_string(module, &info, naga::back::wgsl::WriterFlags::empty())
        .map_err(|error| error.to_string())?;
    Ok(wgpu::ShaderSource::Wgsl(Cow::Owned(wgsl)))
}

pub(super) fn uniform_layout(module: &naga::Module, binding: u32) -> Result<UniformBlock, String> {
    let Some((_, block)) = module.global_variables.iter()
        .find(|(_, global)| global.binding.as_ref().is_some_and(|slot| slot.group == 0 && slot.binding == binding))
    else { return Ok(UniformBlock { size: 0, uniforms: Vec::new() }); };
    let naga::TypeInner::Struct { members, span } = &module.types[block.ty].inner else {
        return Err("Invalid OpenFL shader uniform block".to_owned());
    };
    let mut uniforms = Vec::with_capacity(members.len());
    for member in members {
        let name = member.name.as_deref().ok_or_else(|| "Unnamed OpenFL shader uniform".to_owned())?;
        let mut slots = Vec::new();
        uniform_slots(module, member.ty, 0, &mut slots)?;
        uniforms.push(Uniform { name: name.strip_prefix("openflBool_").unwrap_or(name).to_owned(),
            offset: member.offset as usize, slots,
        });
    }
    Ok(UniformBlock { size: *span as usize, uniforms })
}

fn uniform_slots(
    module: &naga::Module,
    ty: naga::Handle<naga::Type>,
    offset: usize,
    slots: &mut Vec<(usize, naga::ScalarKind)>,
) -> Result<(), String> {
    match module.types[ty].inner {
        naga::TypeInner::Scalar(scalar) if scalar.width == 4 => slots.push((offset, scalar.kind)),
        naga::TypeInner::Vector { size, scalar } if scalar.width == 4 => {
            slots.extend((0..size as usize).map(|index| (offset + index * 4, scalar.kind)));
        }
        naga::TypeInner::Matrix { columns, rows, scalar } if scalar.width == 4 => {
            for column in 0..columns as usize {
                slots.extend((0..rows as usize).map(|row| (offset + column * 16 + row * 4, scalar.kind)));
            }
        }
        naga::TypeInner::Array { base, size: naga::ArraySize::Constant(size), stride } => {
            for index in 0..size.get() as usize {
                uniform_slots(module, base, offset + index * stride as usize, slots)?;
            }
        }
        _ => return Err("Unsupported ShaderFilter uniform type".to_owned()),
    }
    Ok(())
}
