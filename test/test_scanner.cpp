// Unit tests for the parser, from C++ only: no Fortran compiler or runtime needed.
#include <cstdint>
#include <iostream>
#include <string_view>
#include <vector>

#include "../src/csv_parse.hpp"

using csv::Scanner;

static int failures = 0;

#define CHECK(...)                                                            \
    do {                                                                      \
        if (!(__VA_ARGS__)) {                                                 \
            ++failures;                                                       \
            std::cerr << __FILE__ << ':' << __LINE__ << ": " #__VA_ARGS__ "\n"; \
        }                                                                     \
    } while (0)

// Outcome of reading one row into an array of `n` elements
template <typename T>
struct Row {
    int status;
    std::vector<T> values;
    std::string_view rest;

    bool is(int s, std::vector<T> v, std::string_view r) const {
        return status == s && values == v && rest == r;
    }
};

template <typename T = double>
static Row<T> read_row(std::string_view text, char delim, int n) {
    std::vector<T> buffer(n);
    Scanner in(text, delim);
    int nread = 0;
    const int status = csv::parse_row(in, csv::cdesc_ptr<T>(buffer.data(), n), nread);
    buffer.resize(nread);
    return {status, buffer, in.rest()};
}

static void test_scanner() {
    { // line endings: one per call, and the end of the text counts as one
        Scanner in("\n\r\n\r  \nx", ',');
        CHECK(in.accept_eol() && in.rest() == "\r\n\r  \nx");
        CHECK(in.accept_eol() && in.rest() == "\r  \nx");
        CHECK(in.accept_eol() && in.rest() == "  \nx");
        CHECK(in.accept_eol() && in.rest() == "x");
        CHECK(!in.accept_eol() && in.rest() == "x");
        CHECK(Scanner("", ',').accept_eol());
        CHECK(Scanner(" \t ", ',').accept_eol());
    }
    { // blanks around a visible delimiter are padding, not separators
        Scanner in(" \t, 2", ',');
        CHECK(in.accept_delim() && in.rest() == " 2");
        CHECK(!in.accept_delim() && in.rest() == "2");
    }
    { // a run of blanks is a single space delimiter
        Scanner in(" \t  2", ' ');
        CHECK(in.accept_delim() && in.rest() == "2");
        CHECK(!in.accept_delim());
    }
    { // a tab delimiter is not skipped as padding, so tabs are counted
        Scanner in(" \t\t2", '\t');
        CHECK(in.accept_delim() && in.rest() == "\t2");
        CHECK(in.accept_delim() && in.rest() == "2");
    }
    { // a rejected number consumes nothing
        Scanner in("x1", ',');
        double val = 0;
        CHECK(!in.accept_number(val) && in.rest() == "x1");
    }
    { // the text need not end in NUL: parsing stops at the end of the view
        Scanner in(std::string_view("1234", 2), ',');
        int val = 0;
        CHECK(in.accept_number(val) && val == 12 && in.rest().empty());
    }
    { // from a descriptor, as passed by Fortran
        char text[] = "7;8";
        CFI_CDESC_T(0) storage{};
        auto *desc = reinterpret_cast<CFI_cdesc_t *>(&storage);
        desc->base_addr = text;
        desc->elem_len = 3;
        desc->type = CFI_type_char;
        Scanner in(*desc, ';');
        int val = 0;
        CHECK(in.rest() == "7;8");
        CHECK(in.accept_number(val) && val == 7 && in.accept_delim() && in.rest() == "8");
    }
}

static void test_rows() {
    CHECK(read_row("1, 2.5 ,3\n4", ',', 3).is(csv::ok, {1, 2.5, 3}, "4"));
    CHECK(read_row("  1   2  \r\n4", ' ', 3).is(csv::ok, {1, 2}, "4"));
    CHECK(read_row("1\t2", '\t', 2).is(csv::ok, {1, 2}, ""));
    CHECK(read_row<std::int64_t>("9999999999", ',', 1).is(csv::ok, {9999999999}, ""));

    // empty rows, also into an empty array
    CHECK(read_row("\n1", ',', 3).is(csv::ok, {}, "1"));
    CHECK(read_row("\n1", ',', 0).is(csv::ok, {}, "1"));

    // too wide: the rest can be read by a second call
    CHECK(read_row("1,2,3\n4", ',', 2).is(csv::row_too_wide, {1, 2}, "3\n4"));
    CHECK(read_row("1 2 3\n4", ' ', 2).is(csv::row_too_wide, {1, 2}, "3\n4"));
    CHECK(read_row("1", ',', 0).is(csv::row_too_wide, {}, "1"));

    // a trailing delimiter is ignored, whether or not the array is exactly full
    CHECK(read_row("1,2,\n4", ',', 2).is(csv::ok, {1, 2}, "4"));
    CHECK(read_row("1,2,\n4", ',', 3).is(csv::ok, {1, 2}, "4"));
    CHECK(read_row("1,2,", ',', 2).is(csv::ok, {1, 2}, ""));

    // malformed input
    CHECK(read_row("1,,3", ',', 3).is(csv::bad_number, {1}, ",3"));
    CHECK(read_row("1\t\t3", '\t', 3).is(csv::bad_number, {1}, "\t3"));
    CHECK(read_row("1,x", ',', 3).is(csv::bad_number, {1}, "x"));
    CHECK(read_row("1 2", ',', 3).is(csv::bad_separator, {1}, "2"));
    CHECK(read_row<int>("1.5", ',', 3).is(csv::bad_separator, {1}, ".5"));
    CHECK(read_row<int>("99999999999", ',', 1).is(csv::bad_number, {}, "99999999999"));
}

int main() {
    test_scanner();
    test_rows();
    if (failures == 0) std::cout << "All tests passed\n";
    return failures != 0;
}
