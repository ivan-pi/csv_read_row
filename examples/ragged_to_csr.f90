! Read rows of different lengths into compressed sparse row (CSR) storage, in two ways:
!
! 1. Nothing is known in advance (real values). When a row does not fit, csv_read_row returns
!    csv_row_too_wide, the array is doubled, and the next call continues with the same row.
! 2. The maximum row length is guaranteed (integers, the adjacency list of a graph). With
!    room for that many values before each call, a row always fits and takes one call.
program ragged_to_csr
    use, intrinsic :: iso_c_binding
    implicit none

    include 'csv_read_row.fi'

    character(len=1), parameter :: nl = new_line('a')
    integer, parameter :: max_neighbours = 3
    character(len=:, kind=c_char), allocatable, target :: ragged_csv
    character(len=:, kind=c_char), pointer :: stream

    real(c_double), allocatable :: values(:)
    integer, allocatable :: row_ptr(:), ja(:)

    integer(c_int) :: nread, ierr
    integer :: nrows, pos, r

    ! 1. Real values, rows of unknown length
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
    rows: do while (associated(stream))
        nrows = nrows + 1
        if (nrows + 1 > size(row_ptr)) call resize_int(row_ptr, 2 * size(row_ptr))

        ! Read current row, doubling `values` whenever capacity is exceeded mid-row
        within_row: do
            call csv_read_row(stream, values(pos:), nread, ierr)
            pos = pos + nread
            select case (ierr)
            case (csv_ok)
                exit within_row
            case (csv_row_too_wide)
                print '(A,I0,A,I0)', "  growing values: ", size(values), " -> ", 2 * size(values)
                call resize_double(values, 2 * size(values))
            case default
                print *, "Parse error ierr =", ierr
                error stop 1
            end select
        end do within_row

        row_ptr(nrows + 1) = pos
    end do rows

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

    ! 2. Integers, at most max_neighbours in a row
    ! Row i lists the neighbours of node i in a graph. Node 4 has none. In CSR terms they are
    ! the column indices ja of row i: ja(row_ptr(i) : row_ptr(i + 1) - 1)
    ragged_csv = "2, 3, 5" // nl // &
                 "1, 3"    // nl // &
                 "1, 2"    // nl // &
                 ""        // nl // &
                 "1"       // nl

    deallocate(row_ptr)
    allocate(row_ptr(2), ja(max_neighbours))
    row_ptr(1) = 1
    nrows = 0
    pos = 1

    stream => ragged_csv
    do while (associated(stream))
        nrows = nrows + 1
        if (nrows + 1 > size(row_ptr)) call resize_int(row_ptr, 2 * size(row_ptr))

        ! Make sure that a row of max_neighbours values fits
        if (pos + max_neighbours - 1 > size(ja)) call resize_int(ja, 2 * size(ja))

        call csv_read_row(stream, ja(pos:), nread, ierr)
        if (ierr /= csv_ok) error stop "cannot read the graph"
        pos = pos + nread
        row_ptr(nrows + 1) = pos
    end do
    call resize_int(ja, pos - 1)
    call resize_int(row_ptr, nrows + 1)

    print '(/,A,I0,A,I0)', "Graph: nodes = ", nrows, ", edges = ", size(ja) / 2
    print '(A,*(I0,1X))', "row_ptr = ", row_ptr
    print '(A,*(I0,1X))', "ja = ", ja
    do r = 1, nrows
        print '(A,I0,A,*(1X,I0))', "  node ", r, ":", ja(row_ptr(r) : row_ptr(r + 1) - 1)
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
