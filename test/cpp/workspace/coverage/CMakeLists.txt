add_executable(test-coverage-modalities EXCLUDE_FROM_ALL main.cpp decision.cpp)

# gcov-style instrumentation: GCC adds condition coverage (MC/DC), Clang and clang-cl only line and branch data.
if(CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
    target_compile_options(test-coverage-modalities PRIVATE -g -O0 -fno-inline --coverage -fcondition-coverage)
    target_link_options(test-coverage-modalities PRIVATE --coverage)
elseif(CMAKE_CXX_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC")
    target_compile_options(test-coverage-modalities PRIVATE /Od /clang:-fno-inline /clang:--coverage)
    target_link_options(test-coverage-modalities PRIVATE /clang:--coverage)
else()
    target_compile_options(test-coverage-modalities PRIVATE -g -O0 -fno-inline --coverage)
    target_link_options(test-coverage-modalities PRIVATE --coverage)
endif()

# Source-based coverage, reported by llvm-cov: Clang adds MC/DC and region coverage next to line and branch coverage.
add_executable(test-coverage-modalities-llvm EXCLUDE_FROM_ALL main.cpp decision.cpp)
if(CMAKE_CXX_COMPILER_FRONTEND_VARIANT STREQUAL "MSVC")
    target_compile_options(test-coverage-modalities-llvm PRIVATE /Od /clang:-fno-inline /clang:-fprofile-instr-generate /clang:-fcoverage-mapping /clang:-fcoverage-mcdc)
    target_link_options(test-coverage-modalities-llvm PRIVATE /clang:-fprofile-instr-generate)
elseif(CMAKE_CXX_COMPILER_ID STREQUAL "Clang")
    target_compile_options(test-coverage-modalities-llvm PRIVATE -g -O0 -fno-inline -fprofile-instr-generate -fcoverage-mapping -fcoverage-mcdc)
    target_link_options(test-coverage-modalities-llvm PRIVATE -fprofile-instr-generate)
endif()
