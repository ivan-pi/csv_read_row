! Called from csv_read_row.cpp to move the stream past the first n characters, or to nullify it
! if nothing is left. Not meant to be called by users.
subroutine csv_read_row_advance(stream, n) bind(c)
    use, intrinsic :: iso_c_binding, only: c_char, c_size_t
    implicit none
    character(len=:, kind=c_char), pointer, intent(inout) :: stream
    integer(c_size_t), value :: n

    if (n < len(stream, kind=c_size_t)) then
        stream => stream(n+1:)
    else
        nullify(stream)
    end if
end subroutine
