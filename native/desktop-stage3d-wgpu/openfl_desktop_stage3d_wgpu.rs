use std::{borrow::Cow, ffi::c_void, sync::mpsc, time::Duration};

use flight_sdk::{WgpuRenderState, get_wgpu_render_state_native_device};
use serde_json::Value;
use wgpu::{naga, util::DeviceExt};

use crate::openfl_desktop_wgpu_filter::{parse_glsl, uniform_layout, uniform_number};
use crate::wgpu_indexed_commands::{WgpuIndexedDraw, record_wgpu_indexed_draw};

const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;
const READ_TIMEOUT: Duration = Duration::from_secs(10);

fn extent(width: u32, height: u32) -> wgpu::Extent3d {
    wgpu::Extent3d { width, height, depth_or_array_layers: 1 }
}

fn texture_desc(size: wgpu::Extent3d, usage: wgpu::TextureUsages) -> wgpu::TextureDescriptor<'static> {
    wgpu::TextureDescriptor {
        label: None, size, mip_level_count: 1, sample_count: 1, dimension: wgpu::TextureDimension::D2,
        format: FORMAT, usage, view_formats: &[],
    }
}

fn render(state: &WgpuRenderState, commands: &Value, output: &mut [u8]) -> Result<(), String> {
    let native = get_wgpu_render_state_native_device(state);
    let device = &native.device;
    let queue = &native.queue;
    let shader = |name: &str, stage| parse_glsl(commands[name].as_str().ok_or("Missing shader source")?, stage);
    let vertex = shader("vertex", naga::ShaderStage::Vertex)?;
    let fragment = shader("fragment", naga::ShaderStage::Fragment)?;
    let vertex_uniforms = uniform_layout(&vertex, 0)?;
    let fragment_uniforms = uniform_layout(&fragment, 1)?;
    let vertex = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: None, source: wgpu::ShaderSource::Naga(Cow::Owned(vertex)),
    });
    let fragment = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: None, source: wgpu::ShaderSource::Naga(Cow::Owned(fragment)),
    });

    let arrays = |name: &str| commands[name].as_array().ok_or_else(|| format!("Missing {name} array"));
    let attributes = arrays("attributes")?.iter().enumerate().map(|(index, location)| {
        let shader_location = location.as_u64().and_then(|value| u32::try_from(value).ok()).ok_or("Invalid attribute location")?;
        Ok(wgpu::VertexAttribute { format: wgpu::VertexFormat::Float32x4, offset: index as u64 * 16, shader_location })
    }).collect::<Result<Vec<_>, &str>>()?;
    let vertex_layout = wgpu::VertexBufferLayout {
        array_stride: attributes.len() as u64 * 16, step_mode: wgpu::VertexStepMode::Vertex, attributes: &attributes,
    };

    let images = arrays("images")?;
    let layout_entries = [(0, wgpu::ShaderStages::VERTEX, vertex_uniforms.size), (1, wgpu::ShaderStages::FRAGMENT, fragment_uniforms.size)];
    let mut entries = Vec::new();
    for (binding, visibility, size) in layout_entries {
        if size != 0 {
            entries.push(wgpu::BindGroupLayoutEntry {
                binding, visibility, count: None, ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: wgpu::BufferSize::new(size as u64),
                },
            });
        }
    }
    for index in 0..images.len() as u32 {
        entries.push(wgpu::BindGroupLayoutEntry {
            binding: 2 + index * 2, visibility: wgpu::ShaderStages::FRAGMENT, count: None,
            ty: wgpu::BindingType::Texture {
                sample_type: wgpu::TextureSampleType::Float { filterable: true }, view_dimension: wgpu::TextureViewDimension::D2, multisampled: false,
            },
        });
        entries.push(wgpu::BindGroupLayoutEntry {
            binding: 3 + index * 2, visibility: wgpu::ShaderStages::FRAGMENT, count: None,
            ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
        });
    }
    let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: None, entries: &entries });
    let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
    });
    let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: None, layout: Some(&pipeline_layout),
        vertex: wgpu::VertexState {
            module: &vertex, entry_point: Some("main"), buffers: &[Some(vertex_layout)], compilation_options: Default::default(),
        },
        fragment: Some(wgpu::FragmentState {
            module: &fragment, entry_point: Some("main"), compilation_options: Default::default(),
            targets: &[Some(wgpu::ColorTargetState { format: FORMAT, blend: None, write_mask: wgpu::ColorWrites::ALL })],
        }),
        primitive: Default::default(), depth_stencil: None, multisample: Default::default(), multiview_mask: None, cache: None,
    });
    let vertices = arrays("vertices")?.iter().map(|value| value.as_f64().ok_or("Invalid vertex component"))
        .collect::<Result<Vec<_>, _>>()?;
    let vertex_bytes: Vec<_> = vertices.into_iter().flat_map(|value| (value as f32).to_le_bytes()).collect();
    let index_values = arrays("indices")?.iter().map(|value| value.as_u64().and_then(|value| u16::try_from(value).ok())
        .ok_or("Invalid index")).collect::<Result<Vec<_>, _>>()?;
    let index_count = u32::try_from(index_values.len()).map_err(|_| "Too many indices")?;
    let index_bytes: Vec<_> = index_values.into_iter().flat_map(u16::to_le_bytes).collect();
    let buffer = |contents: &[u8], usage| {
        device.create_buffer_init(&wgpu::util::BufferInitDescriptor { label: None, contents, usage })
    };
    let vertex_buffer = buffer(&vertex_bytes, wgpu::BufferUsages::VERTEX);
    let index_buffer = buffer(&index_bytes, wgpu::BufferUsages::INDEX);

    let dimension = |value: &Value, name: &str| -> Result<u32, String> {
        value[name].as_u64().and_then(|value| u32::try_from(value).ok())
            .filter(|value| *value > 0 && *value <= device.limits().max_texture_dimension_2d)
            .ok_or_else(|| format!("Invalid {name}"))
    };
    let views = images.iter().map(|image| {
        let size = extent(dimension(image, "width")?, dimension(image, "height")?);
        let pixels = image["pixels"].as_array().ok_or("Missing pixels")?.iter()
            .map(|value| value.as_u64().and_then(|value| u8::try_from(value).ok()).ok_or("Invalid pixel"))
            .collect::<Result<Vec<_>, _>>()?;
        if pixels.len() != size.width as usize * size.height as usize * 4 {
            return Err("Pixel data does not cover the texture".to_owned());
        }
        let texture = device.create_texture(&texture_desc(size, wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST));
        queue.write_texture(texture.as_image_copy(), &pixels, wgpu::TexelCopyBufferLayout {
            offset: 0, bytes_per_row: Some(size.width * 4), rows_per_image: None,
        }, size);
        Ok(texture.create_view(&Default::default()))
    }).collect::<Result<Vec<_>, String>>()?;
    let sampler = device.create_sampler(&wgpu::SamplerDescriptor::default());

    // Each draw owns its register storage, so queued uploads cannot change an earlier draw.
    let groups = arrays("draws")?.iter().map(|draw| {
        let uniform_buffer = |layout: &crate::openfl_desktop_wgpu_filter::UniformBlock, values: &Value| {
            (layout.size > 0).then(|| {
                let bytes = layout.encode(|name, index| uniform_number(values, name, index));
                buffer(&bytes, wgpu::BufferUsages::UNIFORM)
            })
        };
        let vertex = uniform_buffer(&vertex_uniforms, &draw["vertex"]);
        let fragment = uniform_buffer(&fragment_uniforms, &draw["fragment"]);
        let mut entries = Vec::new();
        if let Some(buffer) = &vertex {
            entries.push(wgpu::BindGroupEntry { binding: 0, resource: buffer.as_entire_binding() });
        }
        if let Some(buffer) = &fragment {
            entries.push(wgpu::BindGroupEntry { binding: 1, resource: buffer.as_entire_binding() });
        }
        for (index, view) in views.iter().enumerate() {
            entries.push(wgpu::BindGroupEntry { binding: 2 + index as u32 * 2, resource: wgpu::BindingResource::TextureView(view) });
            entries.push(wgpu::BindGroupEntry { binding: 3 + index as u32 * 2, resource: wgpu::BindingResource::Sampler(&sampler) });
        }
        device.create_bind_group(&wgpu::BindGroupDescriptor { label: None, layout: &layout, entries: &entries })
    }).collect::<Vec<_>>();

    let size = extent(dimension(commands, "width")?, dimension(commands, "height")?);
    let row = size.width * 4;
    if output.len() != row as usize * size.height as usize {
        return Err("Output does not cover the target".into());
    }
    let target = device.create_texture(&texture_desc(size, wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC));
    let view = target.create_view(&Default::default());
    let mut encoder = device.create_command_encoder(&Default::default());
    {
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &view, depth_slice: None, resolve_target: None,
                ops: wgpu::Operations { load: wgpu::LoadOp::Clear(wgpu::Color::BLACK), store: wgpu::StoreOp::Store },
            })],
            ..Default::default()
        });
        for group in &groups {
            record_wgpu_indexed_draw(&mut pass, WgpuIndexedDraw {
                pipeline: &pipeline, vertex_buffers: &[vertex_buffer.slice(..)], index_buffer: index_buffer.slice(..),
                index_format: wgpu::IndexFormat::Uint16, indices: 0..index_count, base_vertex: 0, instances: 0..1, groups: &[group],
            });
        }
    }
    let pitch = row.div_ceil(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT) * wgpu::COPY_BYTES_PER_ROW_ALIGNMENT;
    let staging = device.create_buffer(&wgpu::BufferDescriptor {
        label: None, size: u64::from(pitch) * u64::from(size.height),
        usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ, mapped_at_creation: false,
    });
    encoder.copy_texture_to_buffer(target.as_image_copy(), wgpu::TexelCopyBufferInfo {
        buffer: &staging, layout: wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(pitch), rows_per_image: None },
    }, size);
    let submission = queue.submit([encoder.finish()]);
    let (sender, receiver) = mpsc::channel();
    staging.slice(..).map_async(wgpu::MapMode::Read, move |result| { let _ = sender.send(result); });
    device.poll(wgpu::PollType::Wait { submission_index: Some(submission), timeout: Some(READ_TIMEOUT) })
        .map_err(|error| error.to_string())?;
    receiver.try_recv().map_err(|error| error.to_string())?.map_err(|error| error.to_string())?;
    let bytes = staging.slice(..).get_mapped_range().map_err(|error| error.to_string())?;
    for (source, destination) in bytes.chunks_exact(pitch as usize).zip(output.chunks_exact_mut(row as usize)) {
        destination.copy_from_slice(&source[..row as usize]);
    }
    Ok(())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw(
    state: *const c_void, commands: *const u8, length: i32, output: *mut u8, output_length: i32,
) -> bool {
    if state.is_null() || commands.is_null() || output.is_null() || length <= 0 || output_length <= 0 {
        return false;
    }
    let state = unsafe { &*state.cast::<WgpuRenderState>() };
    let commands = unsafe { std::slice::from_raw_parts(commands, length as usize) };
    let output = unsafe { std::slice::from_raw_parts_mut(output, output_length as usize) };
    let native = get_wgpu_render_state_native_device(state);
    let validation = native.device.push_error_scope(wgpu::ErrorFilter::Validation);
    let result = serde_json::from_slice::<Value>(commands).map_err(|error| error.to_string())
        .and_then(|commands| render(state, &commands, output));
    if let Some(error) = futures::executor::block_on(validation.pop()) {
        eprintln!("WGPU indexed render failed validation: {error}");
        return false;
    }
    if let Err(error) = result {
        eprintln!("WGPU indexed render failed: {error}");
        return false;
    }
    true
}
