! Whole-file CSV reads: csv_read_row against native Fortran I/O.
! Build once per element type: -DELEM="real(c_double)" -DROWFMT="'(*(f40.0))'"
!                          or: -DELEM="integer(c_int32_t)" -DROWFMT="'(*(i40))'"
! Usage: bench_read file ncols nrows
program bench_read
    use, intrinsic :: iso_c_binding
    use, intrinsic :: iso_fortran_env, only: int64
    implicit none

    include 'csv_read_row.inc'

    integer, parameter :: nrep = 5
    character(len=256) :: file, arg
    integer :: ncols, nrows, m
    integer(int64) :: nbytes
    ELEM, allocatable :: a(:,:), ref(:,:)
    real(c_double) :: t(nrep), t_load(nrep), base

    call get_command_argument(1, file)
    call get_command_argument(2, arg); read(arg, *) ncols
    call get_command_argument(3, arg); read(arg, *) nrows
    inquire(file=file, size=nbytes)
    allocate(a(ncols, nrows), ref(ncols, nrows))
    a = 0; ref = 0

    print '(3a,f0.1,a)', "== ", trim(file), "  (", nbytes / 1e6, " MB)"
    call run("csv_read_row (load + parse)", 1); base = minval(t)
    print '(a,f9.1,a)', "     of which loading the file", 1e3 * minval(t_load), " ms"
    ref = a
    call run("read(u,*) whole array", 2)
    call run("read(u,*) per row", 3)
    call run("read line, then read(line,*)", 4)
    call run("explicit format, per row", 5)

contains

    subroutine run(name, method)
        character(len=*), intent(in) :: name
        integer, intent(in) :: method
        integer(int64) :: c0, c1, rate
        integer :: r
        character(len=12) :: check

        do r = 1, nrep
            a = 0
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
            m = count(a /= ref)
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
            call csv_read_row(stream, a(:, i), nread, ierr)
            if (ierr /= 0 .or. nread /= ncols) error stop "parse failed"
        end do
        if (i /= nrows) error stop "wrong row count"
    end subroutine

    subroutine read_whole()
        integer :: u
        open(newunit=u, file=file, status="old", action="read")
        read(u, *) a
        close(u)
    end subroutine

    subroutine read_rows()
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            read(u, *) a(:, i)
        end do
        close(u)
    end subroutine

    subroutine read_lines()
        character(len=1024) :: line
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            read(u, '(a)') line
            read(line, *) a(:, i)
        end do
        close(u)
    end subroutine

    ! Relies on a comma ending an over-wide numeric field early (a common extension)
    subroutine read_format()
        integer :: u, i
        open(newunit=u, file=file, status="old", action="read")
        do i = 1, nrows
            read(u, ROWFMT) a(:, i)
        end do
        close(u)
    end subroutine
end program
