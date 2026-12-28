! Minimum, mean and maximum of each column of a CSV file, without loading the file:
! it is memory-mapped with fmmap (https://github.com/PierUgit/fmmap) and read in place.
! The operating system brings in pages as they are needed, so the file can be larger
! than the memory of the machine.
!
! Usage: column_stats file.csv
!    or: fpm run --example column_stats -- examples/mmap/data.csv
!
! With ifx, compile fmmap and the code that uses it with -standard-semantics. fmmap passes
! logicals to C, and the default value ifx has for .true. can make the mapping fail.
program column_stats
    use, intrinsic :: iso_c_binding, only: c_char, c_double, c_f_pointer, c_int, c_size_t
    use fmmap, only: fmmap_t, FMMAP_OLD, fmmap_errmsg
    use csv_read_row_mod, only: csv_read_row, csv_row_too_wide
    implicit none

    integer, parameter :: max_columns = 1000

    type(fmmap_t) :: map
    character(len=:, kind=c_char), pointer :: stream
    character(len=1024) :: file
    integer(c_size_t) :: nbytes, nrows
    integer :: stat, ncols, j
    integer(c_int) :: nread, ierr
    real(c_double) :: row(max_columns)
    real(c_double), allocatable :: low(:), high(:), total(:)

    if (command_argument_count() /= 1) error stop "usage: column_stats file.csv"
    call get_command_argument(1, file)

    ! Map the file. A private mapping can never change it, but fmmap still opens it for
    ! reading and writing, so you need write permission.
    call map%create(FMMAP_OLD, trim(file), nbytes, mold=c_char_"x", private=.true., stat=stat)
    if (stat /= 0) then
        print '(4a)', "cannot map ", trim(file), ": ", fmmap_errmsg(stat)
        error stop 1
    end if

    ! View the mapped bytes as one long string
    block
        character(len=nbytes, kind=c_char), pointer :: text
        call c_f_pointer(map%cptr(), text)
        stream => text
    end block

    nrows = 0
    ncols = 0
    do while (associated(stream))
        call csv_read_row(stream, row, nread, ierr)
        if (ierr == csv_row_too_wide) then
            print '(2(a,i0),a)', "row ", nrows + 1, ": more than ", max_columns, " columns"
            error stop 1
        else if (ierr < 0) then
            print '(a,i0,a,i0)', "row ", nrows + 1, ": error ", ierr
            error stop 1
        end if

        if (nrows == 0) then
            ncols = nread
            low = row(:ncols)
            high = row(:ncols)
            total = row(:ncols)
        else if (nread /= ncols) then
            print '(3(a,i0))', "row ", nrows + 1, ": expected ", ncols, " columns, found ", nread
            error stop 1
        else
            low = min(low, row(:ncols))
            high = max(high, row(:ncols))
            total = total + row(:ncols)
        end if
        nrows = nrows + 1
    end do

    ! Unmap only when stream is no longer needed: it points into the mapping
    call map%destroy()

    print '(i0,a,i0,a)', nrows, " rows, ", ncols, " columns"
    print '(a6,3a16)', "column", "minimum", "mean", "maximum"
    do j = 1, ncols
        print '(i6,3g16.6)', j, low(j), total(j) / nrows, high(j)
    end do
end program
