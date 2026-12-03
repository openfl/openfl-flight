use std::ffi::{CStr, c_char, c_void};

#[repr(C)]
struct SdlLocale {
    language: *const c_char,
    country: *const c_char,
}

unsafe extern "C" {
    fn SDL_GetPreferredLocales(count: *mut i32) -> *mut *mut SdlLocale;
    fn SDL_free(memory: *mut c_void);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_locale(output: *mut u8, capacity: i32) -> i32 {
    let mut count = 0;
    let locales = unsafe { SDL_GetPreferredLocales(&mut count) };
    if locales.is_null() {
        return 0;
    }
    let mut length = 0;
    if count > 0 && let Some(locale) = unsafe { (*locales).as_ref() } && !locale.language.is_null() {
        let language = unsafe { CStr::from_ptr(locale.language) }.to_bytes();
        let country = if locale.country.is_null() { &[] } else {
            unsafe { CStr::from_ptr(locale.country) }.to_bytes()
        };
        let separator = usize::from(!country.is_empty());
        length = language.len() + separator + country.len();
        if !output.is_null() && capacity >= length as i32 {
            let bytes = unsafe { std::slice::from_raw_parts_mut(output, length) };
            bytes[..language.len()].copy_from_slice(language);
            if separator != 0 {
                bytes[language.len()] = b'-';
                bytes[language.len() + 1..].copy_from_slice(country);
            }
        }
    }
    unsafe { SDL_free(locales.cast()) };
    length as i32
}
