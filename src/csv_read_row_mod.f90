! Fortran module for csv_read_row, csv_skip and the status codes.
!
! Includes include/csv_read_row.fi so the module and the standalone include file
! always expose the exact same interface and status codes.
!
! Usage:
!   use csv_read_row_mod, only: csv_read_row, csv_skip, csv_ok
!
! Procedures:
!   csv_read_row(stream, row, nread, ierr [, delim])
!     Read one delimited row of numbers from stream into the 1D array row
!     (real of kind c_float or c_double, or integer of kind c_int8_t, c_int16_t,
!     c_int32_t or c_int64_t). Advances stream past the consumed row and
!     nullifies it when nothing is left.
!
!   csv_skip(stream [, skiprows] [, comments])
!     Skip the first skiprows lines, then every line starting with comments.
!     Nullifies stream if nothing is left.
!
! Status codes (ierr):
!   csv_ok            ( 0)  The row was read.
!   csv_row_too_wide  ( 1)  More columns than elements in row; call again to continue.
!   csv_bad_number    (-1)  A field is not a number, or is too large for the type of row.
!   csv_bad_separator (-2)  Unexpected character after a number.
!   csv_no_stream     (-3)  stream is empty or not associated.
!   csv_bad_target    (-4)  row is not a usable 1D array.
!   csv_bad_type      (-5)  The type of row is not supported.
module csv_read_row_mod
    implicit none
    private

    public :: csv_read_row, csv_skip
    public :: csv_ok, csv_row_too_wide, &
              csv_bad_number, csv_bad_separator, csv_no_stream, &
              csv_bad_target, csv_bad_type

    include 'csv_read_row.fi'
end module csv_read_row_mod
