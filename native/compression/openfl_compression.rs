use std::ffi::c_void;
use std::ptr;

use flight_sdk::compression::contract::{CompressionFraming, DeflateDecodeFailureReason, decompress_deflate_member, inspect_deflate_member};

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_raw_deflate(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    match decompress_deflate_member(input, 0, CompressionFraming::Raw) {
        Some(member) => Box::into_raw(Box::new(member.data)).cast(),
        None => ptr::null_mut(),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_zlib_member(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    match decompress_deflate_member(input, 0, CompressionFraming::Rfc1950) {
        Some(member) => Box::into_raw(Box::new(member.data)).cast(),
        None => ptr::null_mut(),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_compression_decode_lime_zlib(input: *const u8, length: i32) -> *mut c_void {
    if input.is_null() || length <= 0 { return ptr::null_mut(); }
    let input = unsafe { std::slice::from_raw_parts(input, length as usize) };
    let member = inspect_deflate_member(input, 0, CompressionFraming::Rfc1950);
    let mut bytes = member.data.into_vec();
    match member.reason {
        DeflateDecodeFailureReason::None | DeflateDecodeFailureReason::Incomplete => {}
        DeflateDecodeFailureReason::OutputLimit => return ptr::null_mut(),
        _ => {
            // Lime discards the 64 KiB output chunk in progress when inflate reports an error.
            const CHUNK: usize = 1 << 16;
            bytes.truncate(bytes.len().saturating_sub(1) / CHUNK * CHUNK);
        }
    }
    Box::into_raw(Box::new(bytes.into_boxed_slice())).cast()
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
