#include "cutter.h"

#ifdef NATIVE_SIM

#include <stdio.h>

void io_begin(void) {}

void io_write(const char *text) { fputs(text, stdout); }

void io_write_line(const char *text) {
  fputs(text, stdout);
  fputc('\n', stdout);
}

int io_available(void) { return 0; }

int io_read(void) { return -1; }

#endif
