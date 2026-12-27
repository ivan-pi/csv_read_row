! Interface of csv_read_row and csv_skip. Include or paste this among
! the declarations, after "implicit none". Works in free and fixed form.
      enum, bind(c)
        enumerator :: csv_ok = 0
        ! Positive: not an error, call again to continue with the row
        enumerator :: csv_row_too_wide = 1
        ! Negative: errors
        enumerator :: csv_bad_number = -1     ! or out of range
        enumerator :: csv_bad_separator = -2  ! unexpected character
        enumerator :: csv_no_stream = -3      ! empty or not associated
        enumerator :: csv_bad_target = -4     ! not a scalar or 1D array
        enumerator :: csv_bad_type = -5       ! unsupported type of row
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

        ! Skip skiprows lines, then all lines starting with comments
        subroutine csv_skip(stream, skiprows, comments) bind(c)
        use, intrinsic :: iso_c_binding, only: c_char, c_int
        implicit none
        character(len=:,kind=c_char), pointer, intent(inout) :: stream
        integer(c_int), intent(in), optional :: skiprows
        character(len=*,kind=c_char), intent(in), optional :: comments
        end subroutine csv_skip
      end interface
