import 'dart:ffi';
import 'dart:io';

/// Android's allocator retains free native pages for reuse. Return only unused
/// pages after sustained backgrounding; never change allocator policy or touch
/// live buffers. No timer/threads are kept between app switches.
void releaseUnusedNativePages() {
  if (!Platform.isAndroid) return;
  try {
    final libc = DynamicLibrary.open('libc.so');
    final sdk = libc.lookupFunction<Int32 Function(), int Function()>(
      'android_get_device_api_level',
    )();
    if (sdk < 28) return;
    // Stable public Android NDK <malloc.h> ABI. A zero return simply means
    // the active allocator declined. Skip platforms without either symbol.
    libc.lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
      'mallopt',
    )(sdk >= 34 ? -104 /* M_PURGE_ALL */ : -101 /* M_PURGE */, 0);
  } on ArgumentError {
    // Older/custom Android libc; the app must work without this hint.
  }
}
