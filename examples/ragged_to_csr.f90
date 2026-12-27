! Read rows of different lengths into compressed sparse row (CSR) storage. The length of
! the data is not known in advance: when a row does not fit, csv_read_row returns
! csv_row_too_wide, the array is doubled, and the next call continues with the same row.
program ragged_to_csr
    use, intrinsic :: iso_c_binding
    implicit none

    include 'csv_read_row.inc'

    character(len=1), parameter :: nl = new_line('a')
    character(len=:, kind=c_char), allocatable, target :: ragged_csv
    character(len=:, kind=c_char), pointer :: stream

    real(c_double), allocatable :: values(:)
    integer, allocatable :: row_ptr(:)

    integer(c_int) :: nread, ierr
    integer :: nrows, pos, r

    ! Ragged CSV with an empty row (row 2) and varying row lengths
    ragged_csv = "1.0, 2.0, 3.0"                // nl // &
                 ""                             // nl // &
                 "4.5"                          // nl // &
                 "6.0, 7.0, 8.0, 9.0, 10.0"     // nl

    ! Start intentionally tiny to exercise mid-row doubling
    allocate(values(2))
    allocate(row_ptr(2))
    row_ptr(1) = 1
    nrows = 0
    pos = 1

    stream => ragged_csv
    do while (associated(stream))
        nrows = nrows + 1
        if (nrows + 1 > size(row_ptr)) call resize_int(row_ptr, 2 * size(row_ptr))

        ! Read current row, doubling `values` whenever capacity is exceeded mid-row
        do
            call csv_read_row(stream, values(pos:), nread, ierr)
            pos = pos + nread
            if (ierr == 0) exit
            if (ierr == csv_row_too_wide) then
                print '(A,I0,A,I0)', "  growing values: ", size(values), " -> ", 2 * size(values)
                call resize_double(values, 2 * size(values))
            else
                print *, "Parse error ierr =", ierr
                error stop 1
            end if
        end do

        row_ptr(nrows + 1) = pos
    end do

    ! Shrink both arrays to exact final size
    print '(A,I0,A,I0)', "Shrinking values:  ", size(values),  " -> ", pos - 1
    print '(A,I0,A,I0)', "Shrinking row_ptr: ", size(row_ptr), " -> ", nrows + 1
    call resize_double(values, pos - 1)
    call resize_int(row_ptr, nrows + 1)

    print '(A,I0,A,I0)', "CSR rows = ", nrows, ", nnz = ", size(values)
    print '(A,*(I0,1X))', "row_ptr = ", row_ptr
    do r = 1, nrows
        print '(A,I0,A,*(F6.1))', "  row ", r, ":", values(row_ptr(r) : row_ptr(r + 1) - 1)
    end do

contains

    subroutine resize_double(arr, new_size)
        real(c_double), allocatable, intent(inout) :: arr(:)
        integer, intent(in) :: new_size
        real(c_double), allocatable :: tmp(:)
        integer :: ncopy

        allocate(tmp(new_size))
        ncopy = min(size(arr), new_size)
        if (ncopy > 0) tmp(1:ncopy) = arr(1:ncopy)
        call move_alloc(tmp, arr)
    end subroutine

    subroutine resize_int(arr, new_size)
        integer, allocatable, intent(inout) :: arr(:)
        integer, intent(in) :: new_size
        integer, allocatable :: tmp(:)
        integer :: ncopy

        allocate(tmp(new_size))
        ncopy = min(size(arr), new_size)
        if (ncopy > 0) tmp(1:ncopy) = arr(1:ncopy)
        call move_alloc(tmp, arr)
    end subroutine

end program
