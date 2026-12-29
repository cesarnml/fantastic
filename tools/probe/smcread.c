// smcread: read-only look at the Mac's SMC. It contains no write command at all.
//   smcread list [prefix]         every key, with type and value
//   smcread watch <seconds> KEY…  one CSV line per interval
#include "smc.h"

int main(int argc, char **argv) {
  if (!openSMC()) return fprintf(stderr, "cannot open the SMC\n"), 1;
  SMCParam in = {0}, out;
  UInt32 type, size;
  if (argc >= 2 && !strcmp(argv[1], "list")) {
    const char *prefix = argc > 2 ? argv[2] : "";
    if (!readKey(code("#KEY"), &out, &type, &size)) return 1;
    UInt32 count = (UInt32)out.bytes[0] << 24 | (UInt32)out.bytes[1] << 16 | (UInt32)out.bytes[2] << 8 | out.bytes[3];
    for (UInt32 i = 0; i < count; i++) {
      in.data8 = kReadIndex;
      in.data32 = i;
      if (!call(&in, &out)) continue;
      char name[5], t[5];
      UInt32 key = out.key;
      text(key, name);
      if (strncmp(name, prefix, strlen(prefix))) continue;
      if (!readKey(key, &out, &type, &size)) { printf("%s ? unreadable\n", name); continue; }
      text(type, t);
      double v = number(&out, type, size);
      printf("%s %s %u ", name, t, size);
      if (!isnan(v)) printf("%.3f\n", v);
      else { for (UInt32 b = 0; b < size && b < 32; b++) printf("%02x", out.bytes[b]); printf("\n"); }
    }
    return 0;
  }
  if (argc >= 4 && !strcmp(argv[1], "watch")) {
    double interval = atof(argv[2]);
    if (!(interval >= 0.1)) return 2;
    printf("time");
    for (int i = 3; i < argc; i++) printf(",%s", argv[i]);
    printf("\n");
    for (;;) {
      struct timeval now;
      gettimeofday(&now, NULL);
      printf("%.1f", now.tv_sec + now.tv_usec / 1e6);
      for (int i = 3; i < argc; i++) {
        if (strlen(argv[i]) == 4 && readKey(code(argv[i]), &out, &type, &size)) printf(",%.2f", number(&out, type, size));
        else printf(",");
      }
      printf("\n");
      fflush(stdout);
      usleep((useconds_t)(interval * 1e6));
    }
  }
  return fprintf(stderr, "usage: smcread list [prefix] | watch <seconds> KEY...\n"), 2;
}
