cmake_minimum_required(VERSION 3.20)
project(csv_read_row VERSION 0.1.0 LANGUAGES CXX Fortran)

option(CSV_READ_ROW_BUILD_TESTS "Build the tests" ${PROJECT_IS_TOP_LEVEL})
option(CSV_READ_ROW_BUILD_BENCHMARK "Build the benchmark" OFF)
option(CSV_READ_ROW_BUILD_EXAMPLES "Build the examples" ${PROJECT_IS_TOP_LEVEL})
option(CSV_READ_ROW_BUILD_MMAP_EXAMPLE "Build the mmap example (downloads fmmap)" OFF)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release)
endif()

# ISO_Fortran_binding.h has to be the one that belongs to the Fortran compiler. The C++
# compiler only finds it by itself when both come from the same vendor.
if(NOT CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
  get_filename_component(_fc "${CMAKE_Fortran_COMPILER}" REALPATH)
  get_filename_component(_fc_dir "${_fc}" DIRECTORY)
  find_path(ISO_FORTRAN_BINDING_DIR ISO_Fortran_binding.h
    HINTS "${_fc_dir}/../include/flang" "${_fc_dir}/../opt/compiler/include"
    NO_DEFAULT_PATH REQUIRED)
  # Copied, so that the compiler's other headers stay out of the search path
  file(COPY "${ISO_FORTRAN_BINDING_DIR}/ISO_Fortran_binding.h"
    DESTINATION "${PROJECT_BINARY_DIR}/binding")
endif()

add_library(csv_read_row
  src/csv_read_row.cpp
  src/csv_read_row_setcharpointer.f90)
add_library(csv_read_row::csv_read_row ALIAS csv_read_row)
target_compile_features(csv_read_row PUBLIC cxx_std_17)
target_include_directories(csv_read_row
  PUBLIC include
  PRIVATE $<$<COMPILE_LANGUAGE:CXX>:${PROJECT_BINARY_DIR}/binding>)

if(CSV_READ_ROW_BUILD_TESTS)
  enable_testing()
  add_executable(test_targets test/test_targets.f90)
  target_link_libraries(test_targets PRIVATE csv_read_row)
  set_target_properties(test_targets PROPERTIES LINKER_LANGUAGE Fortran)
  add_test(NAME test_targets COMMAND test_targets)

  add_executable(test_scanner test/test_scanner.cpp)
  target_compile_features(test_scanner PRIVATE cxx_std_17)
  target_include_directories(test_scanner PRIVATE "${PROJECT_BINARY_DIR}/binding")
  add_test(NAME test_scanner COMMAND test_scanner)
endif()

if(CSV_READ_ROW_BUILD_BENCHMARK)
  add_executable(bench_real benchmark/bench_read.F90)
  target_compile_definitions(bench_real PRIVATE "ELEM=real(c_double)" "ROWFMT='(*(f40.0))'")
  add_executable(bench_int benchmark/bench_read.F90)
  target_compile_definitions(bench_int PRIVATE "ELEM=integer(c_int32_t)" "ROWFMT='(*(i40))'")
  foreach(name bench_real bench_int)
    target_link_libraries(${name} PRIVATE csv_read_row)
    set_target_properties(${name} PROPERTIES LINKER_LANGUAGE Fortran)
  endforeach()
endif()

if(CSV_READ_ROW_BUILD_EXAMPLES)
  add_subdirectory(examples)
endif()
if(CSV_READ_ROW_BUILD_MMAP_EXAMPLE)
  add_subdirectory(examples/mmap)
endif()
