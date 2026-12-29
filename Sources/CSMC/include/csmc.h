#pragma once
#include <stdint.h>

// The Mac's SMC: temperatures and fans. Not thread-safe; use it from one queue.
// Reading works for everyone. Writing works only for root.
int smc_open(void);
double smc_get(const char *key);              // NAN when the key is missing or not a number
int smc_set_float(const char *key, float v);  // 1 when the SMC accepted it
int smc_set_byte(const char *key, uint8_t v);
uint32_t smc_count(void);
int smc_key_at(uint32_t index, char name[5]);
