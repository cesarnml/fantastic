#include "csmc.h"
#include <IOKit/IOKitLib.h>
#include <math.h>
#include <string.h>

typedef struct {
  UInt32 key;
  struct { UInt8 major, minor, build, reserved; UInt16 release; } vers;
  struct { UInt16 version, length; UInt32 cpu, gpu, mem; } limits;
  struct { UInt32 size, type; UInt8 attributes; } info;
  UInt8 result, status, data8;
  UInt32 data32;
  UInt8 bytes[32];
} Param;

enum { kRead = 5, kWrite = 6, kIndex = 8, kInfo = 9 };
#define CODE(a, b, c, d) ((UInt32)(a) << 24 | (UInt32)(b) << 16 | (UInt32)(c) << 8 | (UInt32)(d))

static io_connect_t conn;
static struct { UInt32 key, size, type; } cache[128];
static int cached;

static int call(Param *in, Param *out) {
  size_t size = sizeof *out;
  memset(out, 0, sizeof *out);
  return IOConnectCallStructMethod(conn, 2, in, sizeof *in, out, &size) == KERN_SUCCESS && out->result == 0;
}

static UInt32 code(const char *s) {
  return strlen(s) == 4 ? CODE((UInt8)s[0], (UInt8)s[1], (UInt8)s[2], (UInt8)s[3]) : 0;
}

// A key's size and type never change, so each is asked for once.
static int describe(UInt32 key, UInt32 *size, UInt32 *type) {
  for (int i = 0; i < cached; i++)
    if (cache[i].key == key) { *size = cache[i].size; *type = cache[i].type; return 1; }
  Param in = {0}, out;
  in.key = key;
  in.data8 = kInfo;
  if (!key || !call(&in, &out) || out.info.size > 32) return 0;
  *size = out.info.size;
  *type = out.info.type;
  if (cached < 128) { cache[cached].key = key; cache[cached].size = *size; cache[cached++].type = *type; }
  return 1;
}

int smc_open(void) {
  if (conn) return 1;
  io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
  if (!service) return 0;
  kern_return_t r = IOServiceOpen(service, mach_task_self(), 0, &conn);
  IOObjectRelease(service);
  return r == KERN_SUCCESS;
}

double smc_get(const char *name) {
  Param in = {0}, out;
  UInt32 size, type;
  in.key = code(name);
  if (!describe(in.key, &size, &type)) return NAN;
  in.info.size = size;
  in.data8 = kRead;
  if (!call(&in, &out)) return NAN;
  if (type == CODE('f', 'l', 't', ' ') && size == 4) { float f; memcpy(&f, out.bytes, 4); return f; }
  if (type == CODE('u', 'i', '8', ' ') && size == 1) return out.bytes[0];
  return NAN;
}

static int set(const char *name, UInt32 wanted, const void *bytes, UInt32 length) {
  Param in = {0}, out;
  UInt32 size, type;
  in.key = code(name);
  if (!describe(in.key, &size, &type) || size != length || type != wanted) return 0;
  in.info.size = size;
  in.data8 = kWrite;
  memcpy(in.bytes, bytes, length);
  return call(&in, &out);
}

int smc_set_float(const char *key, float v) { return set(key, CODE('f', 'l', 't', ' '), &v, 4); }
int smc_set_byte(const char *key, uint8_t v) { return set(key, CODE('u', 'i', '8', ' '), &v, 1); }

uint32_t smc_count(void) {
  Param in = {0}, out;
  in.key = CODE('#', 'K', 'E', 'Y');
  in.info.size = 4;
  in.data8 = kRead;
  return call(&in, &out) ? CODE(out.bytes[0], out.bytes[1], out.bytes[2], out.bytes[3]) : 0;
}

int smc_key_at(uint32_t index, char name[5]) {
  Param in = {0}, out;
  in.data8 = kIndex;
  in.data32 = index;
  if (!call(&in, &out)) return 0;
  for (int i = 0; i < 4; i++) name[i] = (char)(out.key >> (24 - 8 * i));
  name[4] = 0;
  return 1;
}
