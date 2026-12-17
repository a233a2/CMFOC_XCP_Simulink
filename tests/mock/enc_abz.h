#pragma once
#include <stdint.h>
typedef struct {uint32_t z_pulses;} mock_diag;
extern mock_diag g_abz_diag[2];
#define enc_abz_ensure_init(x)
extern int32_t counts[2];
#define enc_abz_read_count(x) counts[x]
