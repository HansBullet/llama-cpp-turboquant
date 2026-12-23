/* Compiled inside the CPU backend so it sees the same ISA flags as kernels. */
#if !defined(__clang__) || !defined(_M_X64) || !defined(_MSC_VER)
#error "Polaris-FX requires clang-cl for Windows x86-64."
#endif
#if !defined(__AVX__) || !defined(__F16C__) || !defined(__FMA__)
#error "Piledriver compile profile is missing AVX1, F16C or FMA3."
#endif
#if defined(__AVX2__) || defined(__BMI2__) || defined(__AVX512F__) || defined(__AVXVNNI__)
#error "Unsupported CPU instructions enabled in the Polaris-FX backend."
#endif
typedef int ggml_piledriver_isa_flags_are_valid;
