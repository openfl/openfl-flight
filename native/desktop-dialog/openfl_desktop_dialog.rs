use std::ffi::{CStr, CString, c_char, c_void};
use std::future::{Future, poll_fn};
use std::pin::Pin;
use std::sync::mpsc::{self, Receiver, Sender, TryRecvError};
use std::task::{Context, Poll, Waker};

use flight_sdk::{
    DirectoryOpenDialogResult, FileDialogFilter, FileDialogHandle, FileOpenDialogResult,
    FileSaveDialogResult, OpenFileDialogOptions, Record, Ref, SaveFileDialogOptions,
    set_record_value, show_open_directory_dialog, show_open_file_dialog, show_save_file_dialog,
};

use super::{FfiSdlServiceHostHandle, ffi_find_sdl_service_host};

type DialogResult = Result<Vec<String>, String>;
type DialogFuture = Pin<Box<dyn Future<Output = DialogResult> + Send>>;

#[repr(C)]
struct SdlFileFilter {
    name: *const c_char,
    pattern: *const c_char,
}

struct SdlDialogRequest {
    result: Sender<DialogResult>,
    _filter_strings: Vec<(CString, CString)>,
    filters: Vec<SdlFileFilter>,
}

unsafe extern "C" {
    fn SDL_CreateProperties() -> u32;
    fn SDL_DestroyProperties(properties: u32);
    fn SDL_SetBooleanProperty(properties: u32, name: *const c_char, value: bool) -> bool;
    fn SDL_SetNumberProperty(properties: u32, name: *const c_char, value: i64) -> bool;
    fn SDL_SetPointerProperty(properties: u32, name: *const c_char, value: *const c_void) -> bool;
    fn SDL_SetStringProperty(properties: u32, name: *const c_char, value: *const c_char) -> bool;
    fn SDL_ShowFileDialogWithProperties(
        kind: i32,
        callback: unsafe extern "C" fn(*mut c_void, *const *const c_char, i32),
        request: *mut c_void,
        options: u32,
    );
}

pub struct DesktopDialog {
    future: DialogFuture,
    result: Option<Vec<u8>>,
}

fn path(handle: Ref<FileDialogHandle>) -> Result<String, String> {
    handle
        .read()
        .ok()
        .and_then(|handle| handle.path.clone())
        .ok_or_else(|| "The selected item has no local path.".into())
}

fn filter_fields(options: &str) -> impl Iterator<Item = (&str, &str)> {
    let mut fields = options.split('\0');
    std::iter::from_fn(move || Some((fields.next()?, fields.next()?)))
}

unsafe extern "C" fn sdl_dialog_complete(
    request: *mut c_void,
    files: *const *const c_char,
    _selected_filter: i32,
) {
    let request = unsafe { Box::from_raw(request.cast::<SdlDialogRequest>()) };
    let result = std::panic::catch_unwind(|| -> DialogResult {
        if files.is_null() {
            return Err("Unable to open the native file dialog.".into());
        }
        let mut files = files;
        let mut paths = Vec::new();
        loop {
            let file = unsafe { *files };
            if file.is_null() {
                return Ok(paths);
            }
            let path = unsafe { CStr::from_ptr(file) }
                .to_str()
                .map_err(|_| "The selected path is not valid UTF-8.")?;
            paths.push(path.into());
            files = unsafe { files.add(1) };
        }
    })
    .unwrap_or_else(|_| Err("The native dialog failed.".into()));
    let _ = request.result.send(result);
}

fn start_sdl_dialog(
    kind: i32,
    multiple: bool,
    title: &CStr,
    location: &CStr,
    filter_strings: Vec<(CString, CString)>,
) -> Option<Receiver<DialogResult>> {
    let filters = filter_strings.iter().map(|(name, pattern)| SdlFileFilter {
        name: name.as_ptr(),
        pattern: pattern.as_ptr(),
    }).collect();
    let (result, receiver) = mpsc::channel();
    let request = Box::new(SdlDialogRequest { result, _filter_strings: filter_strings, filters });
    let properties = unsafe { SDL_CreateProperties() };
    if properties == 0 {
        return None;
    }
    unsafe {
        let has_filters = !request.filters.is_empty();
        let configured = SDL_SetBooleanProperty(properties, c"SDL.filedialog.many".as_ptr(), multiple)
            && (title.is_empty() || SDL_SetStringProperty(properties, c"SDL.filedialog.title".as_ptr(), title.as_ptr()))
            && (location.is_empty() || SDL_SetStringProperty(properties, c"SDL.filedialog.location".as_ptr(), location.as_ptr()))
            && (!has_filters || (
                SDL_SetPointerProperty(properties, c"SDL.filedialog.filters".as_ptr(), request.filters.as_ptr().cast())
                && SDL_SetNumberProperty(properties, c"SDL.filedialog.nfilters".as_ptr(), request.filters.len() as i64)
            ));
        if configured {
            SDL_ShowFileDialogWithProperties(kind, sdl_dialog_complete, Box::into_raw(request).cast(), properties);
        }
        SDL_DestroyProperties(properties);
        configured.then_some(receiver)
    }
}

// Flight's file dialog options have no title or starting location. Use the
// same SDL dialog service for both desktop hosts when a File supplies them.
fn open_configured_dialog(operation: i32, multiple: bool, options: &str) -> Option<DialogFuture> {
    let mut fields = options.splitn(3, '\0');
    let title = CString::new(fields.next()?).ok()?;
    let start_path = fields.next()?;
    let payload = fields.next()?;
    let (default_name, filter_spec) = match operation {
        4 => ("", payload),
        5 => payload.split_once('\0').unwrap_or((payload, "")),
        _ => ("", ""),
    };
    let location = CString::new(if start_path.is_empty() { default_name } else { start_path }).ok()?;
    let filters = if !filter_spec.is_empty() {
        filter_fields(filter_spec)
            .map(|(name, pattern)| Some((CString::new(name).ok()?, CString::new(pattern).ok()?)))
            .collect::<Option<Vec<_>>>()?
    } else {
        Vec::new()
    };
    let mut filters = Some(filters);
    let mut started = None;
    Some(Box::pin(poll_fn(move |_| {
        if let Some(filters) = filters.take() {
            started = start_sdl_dialog(operation - 4, multiple, &title, &location, filters);
        }
        match started.as_ref().map(Receiver::try_recv) {
            Some(Ok(result)) => Poll::Ready(result),
            Some(Err(TryRecvError::Empty)) => Poll::Pending,
            _ => Poll::Ready(Err("Unable to open the native file dialog.".into())),
        }
    })))
}

fn open_dialog(
    host: *const FfiSdlServiceHostHandle,
    operation: i32,
    multiple: bool,
    options: &str,
) -> Option<DialogFuture> {
    let entry = ffi_find_sdl_service_host(host.addr())?;
    let host = entry.host.try_borrow().ok()?;
    let capabilities = flight_host_sdl::get_sdl_service_dialog_capabilities(host.as_ref()?);
    match operation {
        1 => {
            let filters = filter_fields(options).map(|(name, pattern)| {
                let mut accept = Record::default();
                let extensions = pattern.split(';').filter(|part| !part.is_empty());
                set_record_value(&mut accept, "".into(), extensions.map(String::from).collect());
                FileDialogFilter { name: name.into(), accept }
            }).collect();
            let options = OpenFileDialogOptions {
                filters: Some(filters),
                multiple: Some(multiple),
                signal: None,
                ..Default::default()
            };
            let future = show_open_file_dialog(capabilities.file_open.as_ref()?, &options);
            Some(Box::pin(async move {
                match future.await.map_err(|error| error.message)? {
                    FileOpenDialogResult::Selected(result) => result.handles.into_iter().map(path).collect(),
                    FileOpenDialogResult::Cancelled => Ok(Vec::new()),
                    _ => Err("Unable to open the file dialog.".into()),
                }
            }))
        }
        2 => {
            let options = SaveFileDialogOptions {
                default_name: (!options.is_empty()).then(|| options.into()),
                ..Default::default()
            };
            let future = show_save_file_dialog(capabilities.file_save.as_ref()?, &options);
            Some(Box::pin(async move {
                match future.await.map_err(|error| error.message)? {
                    FileSaveDialogResult::Selected(result) => Ok(vec![path(result.handle)?]),
                    FileSaveDialogResult::Cancelled => Ok(Vec::new()),
                    _ => Err("Unable to open the save dialog.".into()),
                }
            }))
        }
        3 => {
            let future = show_open_directory_dialog(capabilities.directory_open.as_ref()?, None);
            Some(Box::pin(async move {
                match future.await.map_err(|error| error.message)? {
                    DirectoryOpenDialogResult::Selected(result) => Ok(vec![path(result.handle)?]),
                    DirectoryOpenDialogResult::Cancelled => Ok(Vec::new()),
                    _ => Err("Unable to open the folder dialog.".into()),
                }
            }))
        }
        4..=6 => open_configured_dialog(operation, multiple, options),
        _ => None,
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_open_desktop_dialog(
    host: *const FfiSdlServiceHostHandle,
    operation: i32,
    multiple: bool,
    options: *const u8,
    length: i32,
) -> *mut DesktopDialog {
    let result = std::panic::catch_unwind(|| {
        let options = if length == 0 { &[][..] } else {
            if options.is_null() || length < 0 { return None; }
            unsafe { std::slice::from_raw_parts(options, length as usize) }
        };
        let options = std::str::from_utf8(options).ok()?;
        let future = open_dialog(host, operation, multiple, options)?;
        Some(Box::into_raw(Box::new(DesktopDialog { future, result: None })))
    });
    result.ok().flatten().unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_poll_desktop_dialog(
    dialog: *mut DesktopDialog,
    output: *mut u8,
    capacity: i32,
) -> i32 {
    let Some(dialog) = (unsafe { dialog.as_mut() }) else { return 0 };
    let result = match &dialog.result {
        Some(result) => result,
        None => {
            let poll = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                dialog.future.as_mut().poll(&mut Context::from_waker(Waker::noop()))
            }));
            let bytes = match poll {
                Ok(Poll::Pending) => return 0,
                Ok(Poll::Ready(Ok(paths))) if paths.is_empty() => vec![0],
                Ok(Poll::Ready(Ok(paths))) => {
                    let mut result = vec![1];
                    result.extend_from_slice(paths.join("\0").as_bytes());
                    result
                }
                Ok(Poll::Ready(Err(message))) => {
                    let mut result = vec![2];
                    result.extend_from_slice(message.as_bytes());
                    result
                }
                Err(_) => b"\x02The native dialog failed.".to_vec(),
            };
            dialog.result.insert(bytes)
        }
    };
    let length = result.len() as i32;
    if !output.is_null() && capacity >= length {
        unsafe { std::ptr::copy_nonoverlapping(result.as_ptr(), output, result.len()) };
    }
    length
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_close_desktop_dialog(dialog: *mut DesktopDialog) {
    if !dialog.is_null() {
        drop(unsafe { Box::from_raw(dialog) });
    }
}
