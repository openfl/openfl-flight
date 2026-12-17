use std::future::Future;
use std::pin::Pin;
use std::task::{Context, Poll, Waker};

use flight_sdk::{
    DirectoryOpenDialogResult, FileDialogFilter, FileDialogHandle, FileOpenDialogResult,
    FileSaveDialogResult, OpenDirectoryDialogOptions, OpenFileDialogOptions, Record, Ref, SaveFileDialogOptions,
    set_record_value, show_open_directory_dialog, show_open_file_dialog, show_save_file_dialog,
};

use super::{FfiSdlServiceHostHandle, ffi_find_sdl_service_host};

type DialogResult = Result<Vec<String>, String>;
type DialogFuture = Pin<Box<dyn Future<Output = DialogResult> + Send>>;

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

fn dialog_filters(spec: &str) -> Vec<FileDialogFilter> {
    filter_fields(spec).map(|(name, pattern)| {
        let mut accept = Record::default();
        let extensions = pattern.split(';').filter(|part| !part.is_empty());
        set_record_value(&mut accept, "".into(), extensions.map(String::from).collect());
        FileDialogFilter { name: name.into(), accept }
    }).collect()
}

fn non_empty(value: &str) -> Option<String> {
    (!value.is_empty()).then(|| value.into())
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
    // Operations 4 to 6 repeat 1 to 3 with a title and a starting location ahead of the payload.
    let (operation, title, start_path, payload) = if (4..=6).contains(&operation) {
        let mut fields = options.splitn(3, '\0');
        (operation - 3, non_empty(fields.next()?), non_empty(fields.next()?), fields.next()?)
    } else {
        (operation, None, None, options)
    };
    match operation {
        1 => {
            let options = OpenFileDialogOptions {
                title,
                starting_directory: start_path,
                filters: Some(dialog_filters(payload)),
                multiple: Some(multiple),
                signal: None,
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
            let (default_name, filters) = payload.split_once('\0').unwrap_or((payload, ""));
            // A starting location is the whole suggested path, so the default name is not joined to it.
            let options = SaveFileDialogOptions {
                title,
                default_name: if start_path.is_some() { None } else { non_empty(default_name) },
                starting_directory: start_path,
                filters: (!filters.is_empty()).then(|| dialog_filters(filters)),
                signal: None,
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
            let options = OpenDirectoryDialogOptions { title, starting_directory: start_path, signal: None };
            let future = show_open_directory_dialog(capabilities.directory_open.as_ref()?, Some(&options));
            Some(Box::pin(async move {
                match future.await.map_err(|error| error.message)? {
                    DirectoryOpenDialogResult::Selected(result) => Ok(vec![path(result.handle)?]),
                    DirectoryOpenDialogResult::Cancelled => Ok(Vec::new()),
                    _ => Err("Unable to open the folder dialog.".into()),
                }
            }))
        }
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
