! The module-free include interface in include/csv_read_row.fi
program test_include
    use, intrinsic :: iso_c_binding, only: c_char, c_double, c_int
    implicit none

    include 'csv_read_row.fi'

    character(len=:, kind=c_char), allocatable, target :: text
    character(len=:, kind=c_char), pointer :: stream
    real(c_double) :: row(2)
    complex(c_double) :: z(2)
    integer(c_int) :: nread, ierr

    text = "# header" // new_line('a') // "1.5, 2.5, 3.5" // new_line('a')
    stream => text

    call csv_skip(stream, comments='#')
    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_row_too_wide .or. nread /= 2 .or. any(row /= [1.5_c_double, 2.5_c_double])) then
        error stop "include: partial row failed"
    end if

    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_ok .or. nread /= 1 .or. row(1) /= 3.5_c_double .or. associated(stream)) then
        error stop "include: remainder of row failed"
    end if

    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_no_stream) error stop "include: expected csv_no_stream"

    text = "x"
    stream => text
    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_bad_number) error stop "include: expected csv_bad_number"

    text = "1 2"
    stream => text
    call csv_read_row(stream, row, nread, ierr)
    if (ierr /= csv_bad_separator) error stop "include: expected csv_bad_separator"

    text = "1,2"
    stream => text
    call csv_read_row(stream, z, nread, ierr)
    if (ierr /= csv_bad_type) error stop "include: expected csv_bad_type"

    ! Ensure csv_bad_target is also defined by the include file
    if (csv_bad_target >= 0) error stop "include: unexpected csv_bad_target value"

    print '(a)', "All include tests passed"
end program
