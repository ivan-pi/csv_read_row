#include <cassert>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string_view>

#include "csv_parse.hpp"

// Point the stream at the text that was not consumed, or nullify it if there is none.
#ifdef CSV_READ_ROW_USE_CFI_SETPOINTER

// Since Fortran 2023, CFI_setpointer can change the length of a deferred-length character pointer.
static void advance(CFI_cdesc_t *stream, const csv::Scanner &in) {
    const std::string_view rest = in.rest();
    int status;
    if (rest.empty()) { // CFI_establish does not take a length of zero
        status = CFI_setpointer(stream, nullptr, nullptr);
    } else {
        CFI_CDESC_T(0) buffer; /* character scalar */
        auto *target = reinterpret_cast<CFI_cdesc_t *>(&buffer);
        status = CFI_establish(target, const_cast<char *>(rest.data()), CFI_attribute_pointer,
                               stream->type, rest.size(), 0, nullptr);
        if (status == CFI_SUCCESS) status = CFI_setpointer(stream, target, nullptr);
    }
    // A Fortran 2018 runtime reports an error, or leaves the length as it was. Not an assertion:
    // release builds need the check too, or the next call could read past the end of the text.
    if (status != CFI_SUCCESS || (!rest.empty() && stream->elem_len != rest.size())) {
        std::fputs("csv_read_row: CFI_setpointer cannot change the length of a string. "
                   "Build without CSV_READ_ROW_USE_CFI_SETPOINTER.\n", stderr);
        std::abort();
    }
}

#else

// Implemented in csv_read_row_setcharpointer.f90: before Fortran 2023, only Fortran could change
// the length of a deferred-length pointer, and most compilers still follow the old rule.
extern "C" void csv_read_row_setcharpointer(CFI_cdesc_t *result, const char *src, size_t len);

static void advance(CFI_cdesc_t *stream, const csv::Scanner &in) {
    const std::string_view rest = in.rest();
    csv_read_row_setcharpointer(stream, rest.empty() ? nullptr : rest.data(), rest.size());
}

#endif

// Read one delimited row into a Fortran 1D array (contiguous or strided) of float, double, int8,
// int16, int32, or int64. `delim` is optional (NULL defaults to ',').
extern "C" void csv_read_row(
        CFI_cdesc_t *stream,
        CFI_cdesc_t *row,
        int *nread,
        int *ierr,
        const char *delim)
{
    // Otherwise ISO_Fortran_binding.h belongs to another compiler than the caller's
    assert(stream->version == CFI_VERSION);

    *nread = 0;

    if (stream->base_addr == nullptr || stream->elem_len == 0) {
        *ierr = csv::no_stream;
        return;
    }
    // The interface only takes rank 1, but up to v0.2.0 it was assumed-rank, and callers can have
    // a copy of it. There, an assumed-size array has extent -1: no telling where it ends.
    if (row->base_addr == nullptr || row->rank != 1 || row->dim[0].extent < 0) {
        *ierr = csv::bad_target;
        return;
    }

    csv::Scanner in(*stream, delim ? *delim : ',');

    // The argument only carries the element type. The type code alone does not identify it:
    // ifx also uses CFI_type_double for real128.
    const auto parse_as = [&](auto tag) {
        if (row->elem_len != sizeof(tag)) return csv::bad_type;
        return csv::parse_row(in, csv::cdesc_ptr<decltype(tag)>(row), *nread);
    };

    switch (row->type) {
        case CFI_type_float:   *ierr = parse_as(float{});        break;
        case CFI_type_double:  *ierr = parse_as(double{});       break;
        case CFI_type_int8_t:  *ierr = parse_as(std::int8_t{});  break;
        case CFI_type_int16_t: *ierr = parse_as(std::int16_t{}); break;
        case CFI_type_int32_t: *ierr = parse_as(std::int32_t{}); break;
        case CFI_type_int64_t: *ierr = parse_as(std::int64_t{}); break;
        default:               *ierr = csv::bad_type;            return;
    }

    advance(stream, in);
}

// Skip `skiprows` lines, then all lines starting with `comments`. Both are optional (NULL).
extern "C" void csv_skip(
        CFI_cdesc_t *stream,
        const int *skiprows,
        const CFI_cdesc_t *comments)
{
    assert(stream->version == CFI_VERSION);

    if (stream->base_addr == nullptr) return;

    csv::Scanner in(*stream);
    csv::skip(in, skiprows ? *skiprows : 0,
              comments ? csv::Scanner(*comments).rest() : std::string_view());
    advance(stream, in);
}
