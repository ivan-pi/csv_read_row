cmake_minimum_required(VERSION 3.20)
project(csv_read_row VERSION 0.4.3 LANGUAGES CXX Fortran)

option(CSV_READ_ROW_BUILD_TESTS "Build the tests" ${PROJECT_IS_TOP_LEVEL})
option(CSV_READ_ROW_BUILD_BENCHMARK "Build the benchmark" OFF)
option(CSV_READ_ROW_BUILD_EXAMPLES "Build the examples" ${PROJECT_IS_TOP_LEVEL})
option(CSV_READ_ROW_BUILD_MMAP_EXAMPLE "Build the mmap example (downloads fmmap)" OFF)
option(CSV_READ_ROW_USE_CFI_SETPOINTER "Needs a runtime with the Fortran 2023 CFI_setpointer" OFF)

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
  src/csv_read_row_mod.f90)
if(CSV_READ_ROW_USE_CFI_SETPOINTER)
  target_compile_definitions(csv_read_row PRIVATE CSV_READ_ROW_USE_CFI_SETPOINTER)
else()
  target_sources(csv_read_row PRIVATE src/csv_read_row_advance.f90)
endif()
add_library(csv_read_row::csv_read_row ALIAS csv_read_row)
set_target_properties(csv_read_row PROPERTIES
  Fortran_MODULE_DIRECTORY "${PROJECT_BINARY_DIR}/modules")
target_compile_features(csv_read_row PUBLIC cxx_std_17)
target_include_directories(csv_read_row
  PUBLIC include "${PROJECT_BINARY_DIR}/modules"
  PRIVATE $<$<COMPILE_LANGUAGE:CXX>:${PROJECT_BINARY_DIR}/binding>)

if(CSV_READ_ROW_BUILD_TESTS)
  enable_testing()
  add_executable(test_targets test/test_targets.f90)
  target_link_libraries(test_targets PRIVATE csv_read_row)
  set_target_properties(test_targets PROPERTIES LINKER_LANGUAGE Fortran)
  add_test(NAME test_targets COMMAND test_targets)

  add_executable(test_include test/test_include.f90)
  target_link_libraries(test_include PRIVATE csv_read_row)
  set_target_properties(test_include PROPERTIES LINKER_LANGUAGE Fortran)
  add_test(NAME test_include COMMAND test_include)

  add_executable(test_scanner test/test_scanner.cpp)
  target_compile_features(test_scanner PRIVATE cxx_std_17)
  target_include_directories(test_scanner PRIVATE "${PROJECT_BINARY_DIR}/binding")
  add_test(NAME test_scanner COMMAND test_scanner)
endif()

if(CSV_READ_ROW_BUILD_BENCHMARK)
  add_executable(bench_read benchmark/bench_read.f90)
  target_link_libraries(bench_read PRIVATE csv_read_row)
  set_target_properties(bench_read PROPERTIES LINKER_LANGUAGE Fortran)
endif()

if(CSV_READ_ROW_BUILD_EXAMPLES)
  add_subdirectory(examples)
endif()
if(CSV_READ_ROW_BUILD_MMAP_EXAMPLE)
  add_subdirectory(examples/mmap)
endif()
