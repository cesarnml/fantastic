// Reading Apple's SMC. Shared by the probe tools; it holds no write command.
#pragma once
#include <IOKit/IOKitLib.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <unistd.h>

typedef struct {
  UInt32 key;
  struct { UInt8 major, minor, build, reserved; UInt16 release; } vers;
  struct { UInt16 version, length; UInt32 cpu, gpu, mem; } limits;
  struct { UInt32 size, type; UInt8 attributes; } info;
  UInt8 result, status, data8;
  UInt32 data32;
  UInt8 bytes[32];
} SMCParam;

enum { kReadBytes = 5, kReadIndex = 8, kReadInfo = 9 };
static io_connect_t conn;

static int call(SMCParam *in, SMCParam *out) {
  size_t size = sizeof *out;
  memset(out, 0, sizeof *out);
  return IOConnectCallStructMethod(conn, 2, in, sizeof *in, out, &size) == 0 && out->result == 0;
}

static UInt32 code(const char *s) {
  return (UInt32)(UInt8)s[0] << 24 | (UInt32)(UInt8)s[1] << 16 | (UInt32)(UInt8)s[2] << 8 | (UInt8)s[3];
}

static void text(UInt32 c, char *s) {
  for (int i = 0; i < 4; i++) s[i] = (char)(c >> (24 - 8 * i));
  s[4] = 0;
}

static int readKey(UInt32 key, SMCParam *out, UInt32 *type, UInt32 *size) {
  SMCParam in = {0};
  in.key = key;
  in.data8 = kReadInfo;
  if (!call(&in, out)) return 0;
  *type = out->info.type;
  *size = out->info.size;
  in.info.size = *size;
  in.data8 = kReadBytes;
  return call(&in, out);
}

// Apple Silicon stores multi-byte SMC values little-endian.
static double number(const SMCParam *p, UInt32 type, UInt32 size) {
  char t[5];
  text(type, t);
  if (!strcmp(t, "flt ") && size == 4) { float f; memcpy(&f, p->bytes, 4); return f; }
  if (!strcmp(t, "ioft") && size == 8) { UInt64 v; memcpy(&v, p->bytes, 8); return v / 65536.0; }
  if (size <= 8 && (!strncmp(t, "ui", 2) || !strncmp(t, "si", 2) || !strcmp(t, "flag"))) {
    UInt64 v = 0;
    memcpy(&v, p->bytes, size);
    if (t[0] == 's' && size < 8 && v >> (8 * size - 1)) return (double)v - pow(2, 8.0 * size);
    return (double)v;
  }
  return NAN;
}

static int openSMC(void) {
  io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
  if (!service) return 0;
  kern_return_t r = IOServiceOpen(service, mach_task_self(), 0, &conn);
  IOObjectRelease(service);
  return r == 0;
}

static double value(const char *name) {
  SMCParam out;
  UInt32 type, size;
  return readKey(code(name), &out, &type, &size) ? number(&out, type, size) : NAN;
}
