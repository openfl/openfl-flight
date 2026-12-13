use std::ffi::c_void;
use std::ptr;

use flight_sdk::compression::contract::decompress_zlib_member;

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
