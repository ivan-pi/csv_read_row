! Whole-file CSV reads: csv_read_row against native Fortran I/O.
!
! Usage: bench_read [--int] file ncols nrows
!
! Reads the file into 64-bit reals, or into 32-bit integers with --int.
! make_data.py writes suitable files.
program bench_read
    use, intrinsic :: iso_c_binding
    use, intrinsic :: iso_fortran_env, only: int64
    implicit none

    include 'csv_read_row.inc'

    character(len=*), parameter :: usage = "usage: bench_read [--int] file ncols nrows"
    integer, parameter :: nrep = 5
    character(len=256) :: file, arg
    integer :: ncols, nrows, first, stat
    logical :: use_int
    integer(int64) :: nbytes
    ! Only one pair is used, depending on --int
    real(c_double), allocatable :: a(:,:), a_ref(:,:)
    integer(c_int32_t), allocatable :: k(:,:), k_ref(:,:)
    real(c_double) :: t(nrep), t_load(nrep), base

    call get_command_argument(1, arg)
    use_int = arg == "--int"
    first = merge(2, 1, use_int)
    if (command_argument_count() /= first + 2) error stop usage
    call get_command_argument(first, file)
    call get_command_argument(first + 1, arg); read(arg, *, iostat=stat) ncols
    if (stat /= 0) error stop usage
    call get_command_argument(first + 2, arg); read(arg, *, iostat=stat) nrows
    if (stat /= 0) error stop usage

    inquire(file=file, size=nbytes)
    if (nbytes < 0) error stop "cannot find the file"
    if (use_int) then
        allocate(k(ncols, nrows))
    else
        allocate(a(ncols, nrows))
    end if

    print '(3a,f0.1,a)', "== ", trim(file), "  (", nbytes / 1e6, " MB)"
    call run("csv_read_row (load + parse)", 1); base = minval(t)
    print '(a,f9.1,a)', "     of which loading the file", 1e3 * minval(t_load), " ms"
    if (use_int) then
        k_ref = k
    else
        a_ref = a
    end if
    call run("read(u,*) whole array", 2)
    call run("read(u,*) per row", 3)
    call run("read line, then read(line,*)", 4)
    call run("explicit format, per row", 5)

contains

    subroutine run(name, method)
        character(len=*), intent(in) :: name
        integer, intent(in) :: method
        integer(int64) :: c0, c1, rate
        integer :: r, m
        character(len=12) :: check

        do r = 1, nrep
            if (use_int) then
                k = 0
            else
                a = 0
            end if
            call system_clock(c0, rate)
            select case (method)
            case (1); call read_fast(t_load(r))
            case (2); call read_whole()
            case (3); call read_rows()
            case (4); call read_lines()
            case (5); call read_format()
            end select
            call system_clock(c1)
            t(r) = real(c1 - c0, c_double) / rate
        end do
        check = "reference"
        if (method > 1) then
            check = "identical"
            if (use_int) then
                m = count(k /= k_ref)
            else
                m = count(a /= a_ref)
            end if
            if (m > 0) write(check, '(i0,a)') m, " differ"
        end if
        if (method == 1) base = minval(t)
        print '(2x,a30,f9.1,a,f8.1,a,f7.1,a,2x,a)', name, 1e3 * minval(t), " ms", &
            nbytes / 1e6 / minval(t), " MB/s", minval(t) / base, "x", check
    end subroutine

    subroutine read_fast(load_time)
        real(c_double), intent(out) :: load_time
        character(len=:, kind=c_char), allocatable, target :: text
        character(len=:, kind=c_char), pointer :: stream
        integer(int64) :: n, c0, c1, rate
        integer(c_int) :: nread, ierr
        integer :: u, i

        call system_clock(c0, rate)
        open(newunit=u, file=file, access="stream", form="unformatted", status="old", action="read")
        inquire(unit=u, size=n)
        allocate(character(len=n) :: text)
        read(u) text
        close(u)
        call system_clock(c1)
        load_time = real(c1 - c0, c_double) / rate

        stream => text
        i = 0
        do while (associated(stream))
            i = i + 1
            if (use_int) then
                call csv_read_row(stream, k(:, i), nread, ierr)
            else
                call csv_read_row(stream, a(:, i), nread, ierr)
            end if
            if (ierr /= csv_ok .or. nread /= ncols) error stop "parse failed"
        end do
        if (i /= nrows) error stop "wrong row count"
    end subroutine

    subroutine read_whole()
        integer :: u
        open(newunit=u, file=file, status="old", action="read")
        if (use_int) then
            read(u, *) k
        else
            read(u, *) a
        end if
        close(u)
    end subroutine

    subroutine read_rows()
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            if (use_int) then
                read(u, *) k(:, i)
            else
                read(u, *) a(:, i)
            end if
        end do
        close(u)
    end subroutine

    subroutine read_lines()
        character(len=1024) :: line
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            read(u, '(a)') line
            if (use_int) then
                read(line, *) k(:, i)
            else
                read(line, *) a(:, i)
            end if
        end do
        close(u)
    end subroutine

    ! Relies on a comma ending an over-wide numeric field early (a common extension)
    subroutine read_format()
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            if (use_int) then
                read(u, '(*(i40))') k(:, i)
            else
                read(u, '(*(f40.0))') a(:, i)
            end if
        end do
        close(u)
    end subroutine
end program
