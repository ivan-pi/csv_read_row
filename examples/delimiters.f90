! Read a table with a comma, semicolon, tab or blanks between the columns
program delimiters
    use, intrinsic :: iso_c_binding
    implicit none

    include 'csv_read_row.inc'

    integer, parameter :: n = 3
    character(len=1), parameter :: nl = new_line('a')
    character(len=1), parameter :: tab = achar(9)

    character(len=:, kind=c_char), allocatable, target :: text
    character(len=:, kind=c_char), pointer :: stream

    real(c_double) :: a(n, 3)
    real(c_float)  :: f(n, 3)
    integer(c_int32_t) :: k(n, 3)

    integer(c_int) :: nread, ierr
    integer :: row

    ! 1. Default comma delimiter (delim omitted)
    text = "1.0, 2.5e-1, 3.14159" // nl // &
           "4.5, 5.5, 6.5"       // nl // &
           "7.25, 8.25, 9.25"
    stream => text
    row = 0
    do while (associated(stream))
        row = row + 1
        call csv_read_row(stream, a(row, :), nread, ierr)
        if (ierr /= 0) error stop "comma parse failed"
    end do
    print *, "1) Comma-delimited real(c_double) via fast_float:"
    do row = 1, n
        print '(3F10.5)', a(row, :)
    end do

    ! 2. Semicolon delimiter
    text = "1.25; 2.50; 3.75" // nl // &
           "4.00; 5.00; 6.00" // nl // &
           "7.50; 8.50; 9.50"
    stream => text
    row = 0
    do while (associated(stream))
        row = row + 1
        call csv_read_row(stream, f(row, :), nread, ierr, delim=';')
        if (ierr /= 0) error stop "semicolon parse failed"
    end do
    print *, "2) Semicolon-delimited real(c_float) via fast_float:"
    do row = 1, n
        print '(3F8.2)', f(row, :)
    end do

    ! 3. Tab delimiter (TSV)
    text = "10" // tab // "20" // tab // "30" // nl // &
           "40" // tab // "50" // tab // "60" // nl // &
           "70" // tab // "80" // tab // "90"
    stream => text
    row = 0
    do while (associated(stream))
        row = row + 1
        call csv_read_row(stream, k(row, :), nread, ierr, delim=tab)
        if (ierr /= 0) error stop "tab parse failed"
    end do
    print *, "3) Tab-delimited integer(c_int32_t):"
    do row = 1, n
        print '(3I6)', k(row, :)
    end do

    ! 4. Whitespace delimiter (multiple spaces + trailing spaces)
    text = "  1.1   2.2   3.3  " // nl // &
           "4.4     5.5   6.6"   // nl // &
           "7.7 8.8 9.9"
    stream => text
    row = 0
    do while (associated(stream))
        row = row + 1
        call csv_read_row(stream, a(row, :), nread, ierr, delim=' ')
        if (ierr /= 0) error stop "space parse failed"
    end do
    print *, "4) Space-delimited real(c_double) via fast_float:"
    do row = 1, n
        print '(3F8.2)', a(row, :)
    end do
end program
