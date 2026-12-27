#pragma once

#include <cassert>
#include <cstddef>
#include <string_view>
#include <system_error>
#include <type_traits>
#include <ISO_Fortran_binding.h>

#include "fast_float.h"

namespace csv {

// Keep in step with include/csv_read_row.fi
enum Status : int {
    ok            =  0,

    // Positive: the caller can continue
    row_too_wide  =  1,  // row has more columns than destination array

    // Negative: errors
    bad_number    = -1,  // not a number, or too large
    bad_separator = -2,  // unexpected character after number
    no_stream     = -3,  // empty / disassociated stream
    bad_target    = -4,  // not an allocated 1D array
    bad_type      = -5   // unsupported element type
};

// Cursor over the unread text. All whitespace and delimiter rules live here.
class Scanner {
public:
    explicit Scanner(std::string_view text, char delim = ',')
        : p_(text.data()), end_(text.data() + text.size()), delim_(delim)
    {
        assert(delim != '\n' && delim != '\r');
    }

    // Scan a Fortran character scalar
    explicit Scanner(const CFI_cdesc_t &text, char delim = ',')
        : Scanner(std::string_view(static_cast<const char *>(text.base_addr), text.elem_len), delim)
    {}

    // The text not consumed yet
    std::string_view rest() const { return {p_, static_cast<std::size_t>(end_ - p_)}; }

    bool at_eol() const { return p_ == end_ || *p_ == '\r' || *p_ == '\n'; }

    // Skip blanks, then consume "\n", "\r\n", "\r" or the end of the text.
    bool accept_eol() {
        skip_blanks();
        if (!at_eol()) return false;
        accept('\r');
        accept('\n');
        return true;
    }

    // Skip blanks, then consume a delimiter. For ' ' the skipped blanks were the delimiter.
    bool accept_delim() {
        if (delim_ != ' ' && accept(delim_)) return true; // the usual case, up to 10% faster
        const char *before = p_;
        skip_blanks();
        return accept(delim_) || (delim_ == ' ' && p_ != before);
    }

    // Consume the rest of the line, whatever it contains, and its end.
    void skip_line() {
        while (!at_eol()) ++p_;
        accept('\r');
        accept('\n');
    }

    // Is `word` next, possibly after blanks? Consumes nothing.
    bool at_word(std::string_view word) const {
        const char *q = p_;
        while (q != end_ && (*q == ' ' || *q == '\t')) ++q;
        return std::string_view(q, static_cast<std::size_t>(end_ - q)).substr(0, word.size()) == word;
    }

    // Consume a number, which may have a leading plus sign and a Fortran exponent, such as
    // 1.0d0 or 1.0+300. On failure nothing is consumed.
    template <typename T>
    bool accept_number(T &val) {
        constexpr auto format =
            fast_float::chars_format::fortran | fast_float::chars_format::allow_leading_plus;
        const auto [ptr, ec] = [&] {
            // from_chars_advanced takes both types, but is up to 20% slower for reals
            if constexpr (std::is_floating_point_v<T>)
                return fast_float::from_chars(p_, end_, val, format);
            else
                return fast_float::from_chars_advanced(p_, end_, val,
                                                       fast_float::parse_options(format));
        }();
        if (ec != std::errc{}) {
            if constexpr (std::is_floating_point_v<T>) return accept_underflow(ptr, ec, val);
            return false;
        }
        p_ = ptr;
        return true;
    }

private:
    // Too small for T: fast_float has set val to zero, which is what Fortran reads too.
    // Kept out of accept_number, where this rare case would make all reals up to 6% slower.
    template <typename T>
    [[gnu::noinline, gnu::cold]] bool accept_underflow(const char *ptr, std::errc ec, T val) {
        if (ec != std::errc::result_out_of_range || val != T(0)) return false;
        p_ = ptr;
        return true;
    }

    // A tab is padding unless it is the delimiter. A space is always skippable: when it is
    // the delimiter, a run of blanks counts as one separator (see accept_delim).
    bool at_blank() const {
        return p_ < end_ && (*p_ == ' ' || (*p_ == '\t' && delim_ != '\t'));
    }

    void skip_blanks() { while (at_blank()) ++p_; }

    bool accept(char c) {
        if (p_ == end_ || *p_ != c) return false;
        ++p_;
        return true;
    }

    const char *p_;
    const char *end_;
    char delim_;
};

// Typed, non-owning view of the descriptor of a Fortran 1D array: a cut-down Fcpp::cdesc_ptr
// (https://github.com/ivan-pi/Fcpp). csv_read_row has checked the descriptor by then.
// The descriptor is read once, up front: going back to it for every element costs about 20%.
template <typename T>
class cdesc_ptr {
public:
    explicit cdesc_ptr(const CFI_cdesc_t *ptr)
        : base_addr_(static_cast<char *>(ptr->base_addr)),
          extent_(ptr->dim[0].extent),
          stride_(ptr->dim[0].sm)
    {}

    // Contiguous C++ array, so that parse_row can be used without a descriptor
    cdesc_ptr(T *data, CFI_index_t n)
        : base_addr_(reinterpret_cast<char *>(data)), extent_(n), stride_(sizeof(T))
    {}

    CFI_index_t extent() const { return extent_; }

    T &operator[](CFI_index_t idx) const {
        return *reinterpret_cast<T *>(base_addr_ + idx * stride_);
    }

private:
    char *base_addr_;
    CFI_index_t extent_;
    CFI_index_t stride_;  // in bytes, and signed: row(n:1:-1) has a negative stride
};

// Read one row into `out`. On row_too_wide, `in` is left at the first number that did not fit.
template <typename T>
Status parse_row(Scanner &in, cdesc_ptr<T> out, int &nread) {
    nread = 0;
    while (!in.accept_eol()) {
        if (nread == out.extent()) return row_too_wide;

        T val{};
        if (!in.accept_number(val)) return bad_number;
        out[nread++] = val;

        if (!in.accept_delim() && !in.at_eol()) return bad_separator;
    }
    return ok;
}

// Skip `rows` lines, whatever they contain, then all lines that start with `comments`.
inline void skip(Scanner &in, int rows, std::string_view comments) {
    for (; rows > 0 && !in.rest().empty(); --rows) in.skip_line();
    if (comments.empty()) return;
    while (in.at_word(comments)) in.skip_line();
}

} // namespace csv
