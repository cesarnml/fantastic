// fanwrite: the only probe that changes anything. Needs root.
//   fanwrite hold <left rpm> <right rpm> <seconds>   take the fans, hold, give them back
//   fanwrite minimum                                 try to raise F0Mn, then put it back
//   fanwrite ladder                                  step up until you press Return
//
// It never asks for less than Apple's target at takeover or the advertised minimum.
// The fans go back to macOS on every exit. A second process does it if this one is killed.
#include "smc.h"
#include <poll.h>
#include <signal.h>
#include <time.h>

static volatile sig_atomic_t stopping;
static void onSignal(int s) { (void)s; stopping = 1; }

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_REALTIME, &t);
  return t.tv_sec + t.tv_nsec / 1e9;
}

static int writeKey(const char *name, const void *bytes, UInt32 size) {
  SMCParam in = {0}, out;
  UInt32 type, actual;
  if (!readKey(code(name), &out, &type, &actual) || actual != size) return 0;
  in.key = code(name);
  in.data8 = 6;
  in.info.size = size;
  memcpy(in.bytes, bytes, size);
  int ok = call(&in, &out);
  printf("%.2f write %s %s (smc 0x%02x)\n", now(), name, ok ? "accepted" : "REFUSED", out.result);
  return ok;
}

static int setMode(int fan, UInt8 mode) {
  return writeKey(fan ? "F1Md" : "F0Md", &mode, 1);
}

static int setTarget(int fan, float rpm) {
  return writeKey(fan ? "F1Tg" : "F0Tg", &rpm, 4);
}

static int isManual(void) { return value("F0Md") == 1 || value("F1Md") == 1; }

// A mode write can land a moment after it is accepted, so keep checking for a while.
static int release(void) {
  double start = now(), clear = 0;
  setMode(0, 0);
  setMode(1, 0);
  while (now() - start < 30) {
    usleep(50000);
    if (!isManual()) {
      if (!clear) clear = now();
      if (now() - clear > 1) {
        printf("%.2f released after %.2f s, modes %.0f/%.0f\n", now(), clear - start, value("F0Md"), value("F1Md"));
        return 1;
      }
    } else {
      clear = 0;
      if (value("F0Md") == 1) setMode(0, 0);
      if (value("F1Md") == 1) setMode(1, 0);
    }
  }
  fprintf(stderr, "THE FANS ARE STILL IN MANUAL MODE. Restart the Mac to reset them.\n");
  return 0;
}

static void startGuard(void) {
  int fd[2];
  if (pipe(fd)) exit(1);
  pid_t child = fork();
  if (child < 0) exit(1);
  if (child == 0) {
    char c;
    setsid();
    close(fd[1]);
    while (read(fd[0], &c, 1) < 0) {}
    sleep(1);
    if (isManual()) release();
    _exit(0);
  }
  close(fd[0]);
}

static double hottest(void) {
  const char *keys[] = {"Tp02", "Tp06", "Tp0A", "Tp0E", "Tp0I", "Tp0M", "Tp0Q", "Tp0U", "Tp0Y", "Tp0c", "Tg05", "Tg0D"};
  double top = 0;
  for (size_t i = 0; i < sizeof keys / sizeof *keys; i++) {
    double v = value(keys[i]);
    if (v > top) top = v;
  }
  return top;
}

static int take(float left, float right) {
  double start = now();
  if (!setMode(0, 1) || !setMode(1, 1)) return 0;
  while (value("F0Md") != 1 || value("F1Md") != 1) {
    if (stopping || now() - start > 2) return 0;
    usleep(10000);
  }
  printf("%.2f manual mode after %.2f s\n", now(), now() - start);
  return setTarget(0, left) && setTarget(1, right);
}

int main(int argc, char **argv) {
  setvbuf(stdout, NULL, _IOLBF, 0);
  if (geteuid()) return fprintf(stderr, "needs sudo\n"), 1;
  if (argc < 2 || !openSMC()) return 1;
  if (isManual()) return fprintf(stderr, "another app is controlling the fans; quit it first\n"), 1;
  double low[2] = {fmax(value("F0Tg"), value("F0Mn")), fmax(value("F1Tg"), value("F1Mn"))};
  double high[2] = {value("F0Mx"), value("F1Mx")};
  if (!(low[0] > 0 && low[1] > 0 && high[0] > low[0] && high[1] > low[1])) return fprintf(stderr, "cannot read the fan limits\n"), 1;

  signal(SIGINT, onSignal);
  signal(SIGTERM, onSignal);
  signal(SIGHUP, onSignal);
  signal(SIGPIPE, SIG_IGN);

  if (!strcmp(argv[1], "minimum")) {
    float old = (float)value("F0Mn"), wanted = old + 200;
    writeKey("F0Mn", &wanted, 4);
    for (int i = 0; i < 6; i++) {
      usleep(500000);
      printf("%.2f F0Mn %.0f F0Tg %.0f F0Ac %.0f\n", now(), value("F0Mn"), value("F0Tg"), value("F0Ac"));
    }
    writeKey("F0Mn", &old, 4);
    usleep(500000);
    printf("F0Mn is now %.0f\n", value("F0Mn"));
    return 0;
  }

  int ok = 0;
  if (!strcmp(argv[1], "hold") && argc == 5) {
    double want[2] = {atof(argv[2]), atof(argv[3])}, seconds = atof(argv[4]);
    for (int f = 0; f < 2; f++)
      if (!(want[f] >= low[f] && want[f] <= high[f])) return fprintf(stderr, "fan %d must be between %.0f and %.0f\n", f, low[f], high[f]), 2;
    if (!(seconds > 0 && seconds <= 300)) return 2;
    startGuard();
    ok = take((float)want[0], (float)want[1]);
    double start = now();
    int full = 0;
    while (ok && !stopping && now() - start < seconds) {
      usleep(250000);
      if (!full && hottest() >= 97) {
        printf("%.2f hot, going to full speed\n", now());
        full = 1;
        ok = setTarget(0, (float)high[0]) && setTarget(1, (float)high[1]);
      }
    }
  } else if (!strcmp(argv[1], "ladder")) {
    startGuard();
    double rpm = fmax(low[0], low[1]);
    ok = take((float)rpm, (float)rpm);
    printf("\nPress Return the moment you can hear the fans.\n\n");
    while (ok && !stopping && rpm <= high[0]) {
      printf("  %.0f RPM\n", rpm);
      struct pollfd in = {STDIN_FILENO, POLLIN, 0};
      if (poll(&in, 1, 8000) > 0) { printf("\nHeard at %.0f RPM (actual %.0f and %.0f)\n", rpm, value("F0Ac"), value("F1Ac")); break; }
      rpm += 150;
      if (rpm <= high[0]) ok = setTarget(0, (float)rpm) && setTarget(1, (float)rpm);
    }
  } else return 2;
  return release() && ok ? 0 : 1;
}
