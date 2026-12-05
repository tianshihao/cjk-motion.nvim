#include <unicode/ubrk.h>
#include <unicode/utext.h>
#include <unicode/uvernum.h>

#if defined(_WIN32)
#define CJK_API extern "C" __declspec(dllexport)
#else
#define CJK_API extern "C" __attribute__((visibility("default")))
#endif

static_assert(U_ICU_VERSION_MAJOR_NUM == 79 && U_ICU_VERSION_MINOR_NUM == 1,
              "cjk-motion requires ICU 79.1");

CJK_API UBreakIterator *cjk_open(const char *locale) {
  UErrorCode status = U_ZERO_ERROR;
  auto *iter = ubrk_open(UBRK_WORD, locale, nullptr, 0, &status);
  if (U_FAILURE(status)) {
    ubrk_close(iter);
    return nullptr;
  }
  return iter;
}

CJK_API void cjk_close(UBreakIterator *iter) {
  ubrk_close(iter);
}

// The caller provides one slot per byte, an upper bound on the number of breaks.
CJK_API int32_t cjk_breaks(UBreakIterator *iter, const char *text, int32_t length,
                           int32_t *offsets) {
  UErrorCode status = U_ZERO_ERROR;
  UText view = UTEXT_INITIALIZER;
  utext_openUTF8(&view, text, length, &status);
  if (U_SUCCESS(status)) ubrk_setUText(iter, &view, &status);
  utext_close(&view);
  int32_t count = 0;
  if (U_SUCCESS(status)) {
    for (int32_t end = ubrk_next(iter); end != UBRK_DONE; end = ubrk_next(iter)) {
      offsets[count++] = end;
    }
  }
  // The iterator must not retain a pointer into a Lua string between calls.
  UErrorCode reset = U_ZERO_ERROR;
  ubrk_setText(iter, nullptr, 0, &reset);
  return U_FAILURE(status) || U_FAILURE(reset) ? -1 : count;
}
