# fmmap has no CMake build, so its two source files are compiled here
enable_language(C)
include(FetchContent)
FetchContent_Declare(fmmap
  GIT_REPOSITORY https://github.com/PierUgit/fmmap
  GIT_TAG v1.3.0)
FetchContent_MakeAvailable(fmmap)

add_library(fmmap STATIC
  "${fmmap_SOURCE_DIR}/src/fmmap.F90"
  "${fmmap_SOURCE_DIR}/src/fmmap_c.c")
set_target_properties(fmmap PROPERTIES
  Fortran_MODULE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/modules")
target_include_directories(fmmap PUBLIC "${CMAKE_CURRENT_BINARY_DIR}/modules")
if(WIN32)
  # gfortran does not define it by itself
  target_compile_definitions(fmmap PRIVATE $<$<COMPILE_LANGUAGE:Fortran>:_WIN32>)
endif()
# By default ifx stores .true. as -1, but fmmap passes logicals to C, which expects 1.
# PUBLIC, because the flag also changes the names of module procedures.
target_compile_options(fmmap PUBLIC
  $<$<COMPILE_LANG_AND_ID:Fortran,Intel,IntelLLVM>:-standard-semantics>)

add_executable(column_stats column_stats.f90)
target_link_libraries(column_stats PRIVATE csv_read_row fmmap)
set_target_properties(column_stats PROPERTIES LINKER_LANGUAGE Fortran)

if(CSV_READ_ROW_BUILD_TESTS)
  add_test(NAME example_mmap
    COMMAND column_stats "${CMAKE_CURRENT_SOURCE_DIR}/data.csv")
  set_tests_properties(example_mmap PROPERTIES
    PASS_REGULAR_EXPRESSION "4 rows, 3 columns")
endif()
