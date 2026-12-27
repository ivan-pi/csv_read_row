! The Fortran interface: kinds of target, delimiters, reading several rows, status codes
program test_targets
    use, intrinsic :: iso_c_binding
    implicit none

    include 'csv_read_row.inc'

    ! The interface up to v0.2.0 was assumed-rank, and callers can still have a copy of it
    interface
        subroutine old_read_row(stream, row, nread, ierr, delim) bind(c, name="csv_read_row")
            import :: c_char, c_int
            character(len=:, kind=c_char), pointer, intent(inout) :: stream
            type(*), dimension(..), intent(inout) :: row
            integer(c_int), intent(out) :: nread, ierr
            character(len=1, kind=c_char), intent(in), optional :: delim
        end subroutine
    end interface

    type, bind(c) :: point
        real(c_double) :: x
        integer(c_int32_t) :: k
    end type

    character(len=:, kind=c_char), allocatable, target :: text
    character(len=:, kind=c_char), pointer :: stream
    real(c_double) :: d(4), x(1), m(2,2)
    real(c_float) :: f(4)
    integer(c_int8_t) :: i1(4)
    integer(c_int16_t) :: i2(4)
    integer(c_int32_t) :: i4(4)
    integer(c_int64_t) :: i8(4)
    real(c_long_double) :: q(4)
    complex(c_double) :: z(4)
    type(point) :: p(4)
    integer(c_int) :: nread, ierr
    integer :: nrows

    text = "1,2,3,4"

    stream => text; call csv_read_row(stream, d, nread, ierr)
    call check("real64", nread == 4 .and. all(d == [1, 2, 3, 4]))
    call check("stream is nullified at the end", .not. associated(stream))
    stream => text; call csv_read_row(stream, f, nread, ierr)
    call check("real32", nread == 4 .and. all(f == [1, 2, 3, 4]))
    stream => text; call csv_read_row(stream, i4, nread, ierr)
    call check("int32", nread == 4 .and. all(i4 == [1, 2, 3, 4]))
    stream => text; call csv_read_row(stream, i8, nread, ierr)
    call check("int64", nread == 4 .and. all(i8 == [1, 2, 3, 4]))

    stream => text; call csv_read_row(stream, i1, nread, ierr)
    call check("int8", nread == 4 .and. all(i1 == [1, 2, 3, 4]))
    stream => text; call csv_read_row(stream, i2, nread, ierr)
    call check("int16", nread == 4 .and. all(i2 == [1, 2, 3, 4]))

    text = "-128,127,128"
    stream => text; call csv_read_row(stream, i1, nread, ierr)
    call check("int8 range", nread == 2 .and. all(i1(1:2) == [-128, 127]), csv_bad_number)
    text = "-32768,32767,-32769"
    stream => text; call csv_read_row(stream, i2, nread, ierr)
    call check("int16 range", nread == 2 .and. all(i2(1:2) == [-32768, 32767]), csv_bad_number)

    text = "1,2,3,4"
    stream => text; call csv_read_row(stream, d(4:1:-1), nread, ierr)
    call check("reversed section", nread == 4 .and. all(d == [4, 3, 2, 1]))

    p%x = 0; p%k = -1
    stream => text; call csv_read_row(stream, p%x, nread, ierr)
    call check("component", nread == 4 .and. all(p%x == [1, 2, 3, 4]) .and. all(p%k == -1))

    d = 0
    stream => text; call csv_read_row(stream, d(1:4:2), nread, ierr)
    call check("row too wide", nread == 2 .and. ierr == csv_row_too_wide .and. all(d == [1, 0, 2, 0]), csv_row_too_wide)
    call check("stream continues the row", stream == "3,4", csv_row_too_wide)

    call csv_read_row(stream, d(3:4), nread, ierr)
    call check("rest of the row", nread == 2 .and. all(d == [1, 0, 3, 4]) .and. .not. associated(stream))

    text = "1;2;3;4"
    stream => text; call csv_read_row(stream, d, nread, ierr, delim=';')
    call check("semicolon", nread == 4 .and. all(d == [1, 2, 3, 4]))
    text = "4" // achar(9) // "3" // achar(9) // "2" // achar(9) // "1"
    stream => text; call csv_read_row(stream, d, nread, ierr, delim=achar(9))
    call check("tab", nread == 4 .and. all(d == [4, 3, 2, 1]))
    text = "  1   2 3  4 "
    stream => text; call csv_read_row(stream, d, nread, ierr, delim=' ')
    call check("blanks", nread == 4 .and. all(d == [1, 2, 3, 4]))

    text = "1,2" // new_line('a') // new_line('a') // "3" // new_line('a')
    stream => text; call csv_read_row(stream, d, nread, ierr)
    call check("first row", nread == 2 .and. all(d(1:2) == [1, 2]) .and. associated(stream))
    call csv_read_row(stream, d, nread, ierr)
    call check("empty row", nread == 0 .and. associated(stream))
    call csv_read_row(stream, d, nread, ierr)
    call check("last row", nread == 1 .and. d(1) == 3 .and. .not. associated(stream))

    text = "# from a logger" // new_line('a') // "time,x" // new_line('a') // &
           "1,2" // new_line('a') // "  # restarted" // new_line('a') // &
           "3,4" // new_line('a') // "# end" // new_line('a')
    d = 0; nrows = 0
    stream => text
    call csv_skip(stream, skiprows=2, comments='#')
    do while (associated(stream))
        nrows = nrows + 1
        call csv_read_row(stream, d(2*nrows-1:2*nrows), nread, ierr)
        call check("row between comments", nread == 2)
        call csv_skip(stream, comments='#')
    end do
    call check("skip rows and comments", nrows == 2 .and. all(d == [1, 2, 3, 4]))

    stream => text
    call csv_skip(stream)
    call check("skip nothing", len(stream) == len(text))
    call csv_skip(stream, 1)
    call check("skip one row", stream(1:6) == "time,x")
    call csv_skip(stream, 100)
    call check("skip past the end", .not. associated(stream))
    call csv_skip(stream, 1, '#')
    call check("skip without a stream", .not. associated(stream))

    text = "// note" // new_line('a') // "1"
    stream => text; call csv_skip(stream, comments="//")
    call check("longer comment marker", stream == "1")

    text = "7.5"
    stream => text; call csv_read_row(stream, x, nread, ierr)
    call check("one element", nread == 1 .and. x(1) == 7.5_c_double)

    call csv_read_row(stream, x, nread, ierr)
    call check("no stream", nread == 0, csv_no_stream)
    stream => text; call csv_read_row(stream, z, nread, ierr)
    call check("unsupported type", nread == 0 .and. associated(stream), csv_bad_type)

    if (c_long_double /= c_double) then
        ! ifx gives real128 the type code of real64, so only the element size tells them apart
        call csv_read_row(stream, q, nread, ierr)
        call check("extended or quadruple precision", nread == 0 .and. associated(stream), csv_bad_type)
    end if

    stream => text; call old_read_row(stream, d, nread, ierr)
    call check("old interface", nread == 1 .and. d(1) == 7.5_c_double)
    stream => text; call old_read_row(stream, d(1), nread, ierr)
    call check("old interface, scalar", nread == 0 .and. associated(stream), csv_bad_target)
    stream => text; call old_read_row(stream, m, nread, ierr)
    call check("old interface, rank 2", nread == 0 .and. associated(stream), csv_bad_target)
    stream => text; call read_assumed_size(d)
    call check("old interface, assumed size", nread == 0 .and. associated(stream), csv_bad_target)

    text = "1,x"
    stream => text; call csv_read_row(stream, d, nread, ierr)
    call check("bad number", nread == 1 .and. stream == "x", csv_bad_number)
    text = "1 2"
    stream => text; call csv_read_row(stream, d, nread, ierr)
    call check("bad separator", nread == 1 .and. stream == "2", csv_bad_separator)

    print '(a)', "All tests passed"

contains

    subroutine read_assumed_size(a)
        real(c_double), intent(inout) :: a(*)
        call old_read_row(stream, a, nread, ierr)
    end subroutine

    subroutine check(name, passed, expected_ierr)
        character(len=*), intent(in) :: name
        logical, intent(in) :: passed
        integer(c_int), intent(in), optional :: expected_ierr
        integer(c_int) :: expected
        expected = csv_ok
        if (present(expected_ierr)) expected = expected_ierr
        if (passed .and. ierr == expected) return
        print '(3a,i0)', "FAILED: ", name, ", ierr = ", ierr
        error stop 1
    end subroutine

end program
