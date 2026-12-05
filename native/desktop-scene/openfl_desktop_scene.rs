use std::cell::Cell;
use std::ffi::c_void;

use flight_sdk::render_gl::{GlRenderState, with_gl_render_state};
use flight_sdk::scene2d::contract::{DisplayObject, create_node2d, publish_node2d};
use flight_sdk::scene2d_gl::contract::flush_gl_quad_batch_writer;
use flight_sdk::{NodeRenderer, RenderProxy2D};

const RENDER_EVENT_KIND: &str = "openfl-render-event";
type RenderCallback = unsafe extern "C" fn(*mut c_void, i32, *const f64);

thread_local! {
    static RENDER_CALLBACK: Cell<Option<(RenderCallback, *mut c_void)>> = const { Cell::new(None) };
}

unsafe extern "C" {
    #[link_name = "flight_render_gl_scene2d"]
    fn draw_gl_scene(state: *mut c_void, proxies: *mut c_void, pass: *mut c_void,
        root: *const crate::FlightNode, transform: *mut c_void);
}

/// Returns an owned node handle to the root of an existing Flight Scene2D.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_scene_root(scene: *const c_void) -> *mut crate::FlightNode {
    let Some(scene) = (unsafe { scene.cast::<flight_sdk::Ref<flight_sdk::Scene2D>>().as_ref() }) else {
        return std::ptr::null_mut();
    };
    let Ok(scene) = scene.read() else { return std::ptr::null_mut() };
    return Box::into_raw(Box::new(crate::ffi_node_from_node2d_ref(scene.root.clone())));
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_scene_clear(argb: u32) -> *mut flight_sdk::RenderTargetClear {
    let color = [16, 8, 0, 24].map(|shift| ((argb >> shift) & 0xff) as f32 / 255.0);
    Box::into_raw(Box::new(flight_sdk::RenderTargetClear { color: Some(color), ..Default::default() }))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_scene_clear_free(clear: *mut flight_sdk::RenderTargetClear) {
    if !clear.is_null() {
        drop(unsafe { Box::from_raw(clear) });
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_render_event_create(id: i32) -> *mut crate::FlightNode {
    let mut marker: DisplayObject = create_node2d(RENDER_EVENT_KIND.to_owned(), None);
    flight_sdk::attach_entity_binding(&mut marker, Box::new(id));
    Box::into_raw(Box::new(crate::ffi_node_from_concrete_2d(publish_node2d(marker))))
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_render_event_install(state: *const GlRenderState) -> bool {
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return false; };
    let state = unsafe { &mut *state };
    flight_sdk::register_node_renderer(state, RENDER_EVENT_KIND.to_owned(), &RENDER_EVENT_RENDERER);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_event_draw(
    state: *mut c_void, proxies: *mut c_void, pass: *mut c_void, root: *const crate::FlightNode,
    transform: *mut c_void, callback: RenderCallback, context: *mut c_void,
) {
    // The closure belongs to the synchronous caller and never lives on the native scene.
    let previous = RENDER_CALLBACK.replace(Some((callback, context)));
    unsafe { draw_gl_scene(state, proxies, pass, root, transform); }
    RENDER_CALLBACK.set(previous);
}

static RENDER_EVENT_RENDERER: NodeRenderer<GlRenderState> = NodeRenderer {
    format: None,
    create_data: flight_sdk::render::contract::noop_renderer_data,
    destroy_data: None,
    is_dirty: None,
    submit: submit_render_event,
};

fn submit_render_event(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    let Some((callback, context)) = RENDER_CALLBACK.get() else { return; };
    let id = {
        let source = proxy.proxy.source.read().unwrap();
        let Some(marker) = source.as_any().downcast_ref::<DisplayObject>() else { return; };
        let Some(id) = flight_sdk::get_entity_binding_as::<i32, _>(marker) else { return; };
        *id
    };
    let matrix = &proxy.transform_2d;
    let values = [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty];
    flush_gl_quad_batch_writer(state);
    with_gl_render_state(state, |_| unsafe { callback(context, id, values.as_ptr()) });
}
