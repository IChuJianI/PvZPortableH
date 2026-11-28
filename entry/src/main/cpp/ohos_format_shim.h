#ifndef PVZP_OHOS_FORMAT_SHIM_H
#define PVZP_OHOS_FORMAT_SHIM_H

#ifdef __cplusplus

// OpenHarmony's libc++ 15 ships <format> disabled in both the headers and the
// runtime library. PvZ-Portable relies on std::format, so route those names to
// {fmt}, which implements the same specification.

#include <string>
#include <string_view>

#include <fmt/format.h>

namespace std {

template <typename... Args>
using format_string = fmt::format_string<Args...>;

using fmt::format;
using fmt::format_args;
using fmt::make_format_args;
using fmt::vformat;

} // namespace std

#endif // __cplusplus

#endif // PVZP_OHOS_FORMAT_SHIM_H