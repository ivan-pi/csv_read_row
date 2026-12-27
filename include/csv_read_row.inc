! Error codes and interface of csv_read_row. Include or paste this among
! the declarations, after "implicit none". Works in free and fixed form.
      enum, bind(c)
        enumerator :: csv_ok = 0
        enumerator :: csv_bad_number = 1     ! or out of range
        enumerator :: csv_bad_separator = 2  ! unexpected character
        enumerator :: csv_row_too_wide = 3   ! call again to continue
        enumerator :: csv_no_stream = -1     ! empty or not associated
        enumerator :: csv_bad_target = -2    ! rank > 1 or unallocated
        enumerator :: csv_bad_type = -3      ! unsupported type of row
      end enum

      interface
        subroutine csv_read_row(stream, row, nread, ierr, delim) bind(c)
        use, intrinsic :: iso_c_binding, only: c_char, c_int
        implicit none
        character(len=:,kind=c_char), pointer, intent(inout) :: stream
        type(*), dimension(..), intent(inout) :: row
        integer(c_int), intent(out) :: nread, ierr
        character(len=1,kind=c_char), intent(in), optional :: delim
        end subroutine csv_read_row
      end interface
