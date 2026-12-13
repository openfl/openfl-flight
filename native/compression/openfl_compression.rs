use std::ffi::c_void;
use std::ptr;

use flight_sdk::compression::contract::{ZlibMemberStatus, decompress_raw_deflate_checked, decompress_zlib_member, inspect_zlib_member};

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_raw_deflate(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    match decompress_raw_deflate_checked(input, 0) {
        Some(bytes) => Box::into_raw(Box::new(bytes)).cast(),
        None => ptr::null_mut(),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_zlib_member(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    match decompress_zlib_member(input, 0) {
        Some((bytes, _)) => Box::into_raw(Box::new(bytes)).cast(),
        None => ptr::null_mut(),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_lime_zlib(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    let mut member = inspect_zlib_member(input, 0);
    match member.status {
        ZlibMemberStatus::Complete | ZlibMemberStatus::Incomplete => {}
        ZlibMemberStatus::OutputLimit => return ptr::null_mut(),
        _ => {
            // Lime discards the 64 KiB output chunk in progress when inflate reports an error.
            const CHUNK: usize = 1 << 16;
            member.bytes.truncate(member.bytes.len().saturating_sub(1) / CHUNK * CHUNK);
        }
    }
    Box::into_raw(Box::new(member.bytes.into_boxed_slice())).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_member_length(member: *const c_void) -> i32 {
    let Some(bytes) = (unsafe { member.cast::<Box<[u8]>>().as_ref() }) else { return 0; };
    bytes.len() as i32
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_copy_member(member: *const c_void, output: *mut u8, length: i32) -> bool {
    let Some(bytes) = (unsafe { member.cast::<Box<[u8]>>().as_ref() }) else { return false; };
    if length as usize != bytes.len() || output.is_null() { return false; }
    unsafe { ptr::copy_nonoverlapping(bytes.as_ptr(), output, bytes.len()) };
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_free_member(member: *mut c_void) {
    if !member.is_null() { unsafe { drop(Box::from_raw(member.cast::<Box<[u8]>>())) }; }
}
