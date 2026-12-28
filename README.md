# csv_read_row

[![CI](https://github.com/ivan-pi/csv_read_row/actions/workflows/ci.yml/badge.svg)](https://github.com/ivan-pi/csv_read_row/actions/workflows/ci.yml)

Read numeric CSV data into Fortran arrays, one row at a time.

- Works on text in memory, and stores into an array you provide. It allocates nothing.
- Reads 32- and 64-bit reals, and 8-, 16-, 32- and 64-bit integers.
- The target can be a 1D array, or an array section such as `a(i, :)`.
- Uses a comma, semicolon, tab, space or any other single character as the delimiter.
- Rows can have different lengths.

It reads **numbers only**. Quoted strings and empty fields (`1,,3`) are errors. Skip header and
comment lines with [`csv_skip`](#skipping-headers-and-comments).

Numbers can have a leading `+`, and reals can have a Fortran exponent: `1.0d0`, or `1.0+300` as
Fortran writes three-digit exponents. As in Fortran, this means that `2026-12` is read into a real
as 2026e-12. A real that is too small for its type becomes zero.

## Example

```fortran
program example
    use, intrinsic :: iso_c_binding, only: c_char, c_double, c_int, c_int64_t
    use csv_read_row_mod, only: csv_read_row, csv_ok
    implicit none

    character(len=:, kind=c_char), allocatable, target :: text
    real(c_double) :: row(3)
    integer(c_int) :: nread, ierr
    integer(c_int64_t) :: nbytes
    integer :: u

    ! Load the whole file
    open(newunit=u, file="data.csv", access="stream", form="unformatted", &
         status="old", action="read")
    inquire(unit=u, size=nbytes)
    allocate(character(len=nbytes) :: text)
    read(u) text
    close(u)

    block
        character(len=:, kind=c_char), pointer :: stream
        stream => text
        do while (associated(stream))
            call csv_read_row(stream, row, nread, ierr)
            if (ierr /= csv_ok) error stop "cannot read data.csv"
            print *, row(1:nread)
        end do
    end block
end program
```

## Interface

```fortran
use csv_read_row_mod
call csv_read_row(stream, row, nread, ierr [, delim])
```

The module [csv_read_row_mod](src/csv_read_row_mod.f90) exports `csv_read_row`, `csv_skip` and the
status codes below (`csv_ok`, `csv_row_too_wide`, `csv_bad_number`, `csv_bad_separator`,
`csv_no_stream`, `csv_bad_target`, `csv_bad_type`).

If you prefer not to depend on a compiled `.mod` file (or are writing fixed-form Fortran), put
`include 'csv_read_row.fi'` after `implicit none`, or paste the contents of
[csv_read_row.fi](include/csv_read_row.fi) there instead. The module includes `csv_read_row.fi`
directly, so both always expose the same interface:

```fortran
      interface
        subroutine csv_read_row(stream, row, nread, ierr, delim) bind(c)
        use, intrinsic :: iso_c_binding, only: c_char, c_int
        implicit none
        character(len=:,kind=c_char), pointer, intent(inout) :: stream
        type(*), dimension(:), intent(inout) :: row
        integer(c_int), intent(out) :: nread, ierr
        character(len=1,kind=c_char), intent(in), optional :: delim
        end subroutine csv_read_row

        ! Skip skiprows lines, then all lines starting with comments
        subroutine csv_skip(stream, skiprows, comments) bind(c)
        use, intrinsic :: iso_c_binding, only: c_char, c_int
        implicit none
        character(len=:,kind=c_char), pointer, intent(inout) :: stream
        integer(c_int), intent(in), optional :: skiprows
        character(len=*,kind=c_char), intent(in), optional :: comments
        end subroutine csv_skip
      end interface

      ! Values of ierr
      enum, bind(c)
        enumerator :: csv_ok = 0
        ! Positive: not an error, call again to continue with the row
        enumerator :: csv_row_too_wide = 1
        ! Negative: errors
        enumerator :: csv_bad_number = -1     ! or too large
        enumerator :: csv_bad_separator = -2  ! unexpected character
        enumerator :: csv_no_stream = -3      ! empty or not associated
        enumerator :: csv_bad_target = -4     ! not a usable 1D array
        enumerator :: csv_bad_type = -5       ! unsupported type of row
      end enum
```

| Argument | Meaning |
|---|---|
| `stream` | Pointer to the text. It moves past the row that was read, and is nullified at the end. |
| `row` | Where the values go: a `real` of kind `c_float` or `c_double`, or an `integer` of kind `c_int8_t`, `c_int16_t`, `c_int32_t` or `c_int64_t` |
| `nread` | Number of values stored |
| `ierr` | Status, one of the codes below |
| `delim` | Delimiter, `','` by default. With `' '`, a run of blanks is one delimiter. |

> [!WARNING]
> `stream` only marks the position in the text, it does not own it. Something else has to keep hold
> of the text until you are done: an `allocatable, target` variable, which is freed automatically,
> or another pointer, which you deallocate yourself. Do not allocate `stream` itself: once it has
> moved, the memory can no longer be deallocated.

A `block` is a good place to declare `stream`, as in the example above, because it is only needed
while reading.

`ierr` is zero if all went well, positive if you can continue, and negative for an error:

| `ierr` | Value | Meaning |
|---|---|---|
| `csv_ok` | 0 | The row was read |
| `csv_row_too_wide` | 1 | More columns than elements in `row`. Call again to continue with the same row. |
| `csv_bad_number` | -1 | A field is not a number, or is too large for the type of `row` |
| `csv_bad_separator` | -2 | Unexpected character after a number |
| `csv_no_stream` | -3 | `stream` is empty or not associated |
| `csv_bad_target` | -4 | `row` is not allocated, or was passed as something other than a 1D array through an old copy of the interface |
| `csv_bad_type` | -5 | The type of `row` is not supported |

`row` has to be a 1D array, which the compiler checks. For a single value, use an array with one
element (`real :: a(1)`). For an assumed-size array (`a(*)`), pass a section such as `a(1:n)`.

> [!WARNING]
> With ifx, `logical` arrays are not rejected, because ifx describes them as integers.

## Skipping headers and comments

```fortran
call csv_skip(stream [, skiprows] [, comments])
```

This skips the first `skiprows` lines, whatever they contain, and then every line that starts with
the text in `comments`. If nothing is left, `stream` is nullified. Call it before the first row, and
again after each row if there can be comments between them or at the end:

```fortran
call csv_skip(stream, skiprows=1, comments='#')
do while (associated(stream))
    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_ok) error stop "cannot read data.csv"
    print *, row(1:nread)
    call csv_skip(stream, comments='#')
end do
```

As in NumPy's `loadtxt`, `skiprows` counts comment lines too. There can be blanks before a comment,
but a comment after the numbers on a line (`1,2 # note`) is an error.

## More examples

- [delimiters.f90](examples/delimiters.f90) reads tables separated by commas, semicolons, tabs
  and blanks.
- [ragged_to_csr.f90](examples/ragged_to_csr.f90) uses `csv_row_too_wide` to read rows of unknown
  length into a growing array.
- [column_stats.f90](examples/mmap/column_stats.f90) prints statistics of each column of a
  memory-mapped file, which can be larger than the memory of the machine. It uses
  [fmmap](https://github.com/PierUgit/fmmap), which only this example needs.

Run one with, for example, `fpm run --example delimiters`. CMake builds them too, but the last one
only with `-DCSV_READ_ROW_BUILD_MMAP_EXAMPLE=ON`.

## Building

You need a C++17 compiler and a Fortran compiler that supports Fortran 2018 C descriptors.
gfortran 11 and older cannot compile it; it is tested with gfortran 13 and newer, flang and ifx.

```bash
cmake -S . -B build && cmake --build build && ctest --test-dir build
```

Then link to the `csv_read_row` target, which also adds the module and include directories. With gfortran, `fpm build` also works.

The C++ code has assertions for two mistakes: compiling it with the `ISO_Fortran_binding.h` of
another compiler, and using a line break as the delimiter. They have no measurable cost. CMake
turns them off in release builds, fpm does not.

## Background

The idea of a string pointer that moves through the text as it is read comes from the Fortran
Discourse thread
[Internal I/O with stream access?](https://fortran-lang.discourse.group/t/internal-i-o-with-stream-access/8439)

## Licence

BSD 3-Clause, see [LICENSE](LICENSE).

Numbers are parsed by [fast_float](https://github.com/fastfloat/fast_float), included as
`src/fast_float.h` under its own licence (Apache 2.0, MIT or Boost; the texts are in the file).
