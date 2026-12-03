use std::ffi::c_void;

/// Returns an owned node handle to the root of an existing Flight Scene2D.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_scene_root(scene: *const c_void) -> *mut crate::FlightNode {
    let Some(scene) = (unsafe { scene.cast::<flight_sdk::Ref<flight_sdk::Scene2D>>().as_ref() }) else {
        return std::ptr::null_mut();
    };
    let Ok(scene) = scene.read() else { return std::ptr::null_mut() };
    return Box::into_raw(Box::new(crate::ffi_node_from_node2d_ref(scene.root.clone())));
}
