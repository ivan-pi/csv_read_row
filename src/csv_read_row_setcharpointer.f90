! Called from csv_read_row.cpp to move the stream pointer. Not meant to be called by users.
subroutine csv_read_row_setcharpointer(result, src, len) bind(c)
    use, intrinsic :: iso_c_binding, only: c_char, c_size_t, c_ptr, c_f_pointer
    implicit none
    character(len=:, kind=c_char), pointer, intent(inout) :: result
    type(c_ptr), value :: src
    integer(c_size_t), value :: len

    if (len == 0_c_size_t) then
        nullify(result)
        return
    end if

    block
        character(len=len, kind=c_char), pointer :: tmp
        call c_f_pointer(src, tmp)
        result => tmp
    end block
end subroutine
