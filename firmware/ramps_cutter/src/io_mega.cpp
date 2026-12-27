#include "cutter.h"

#ifndef NATIVE_SIM

#include <Arduino.h>

void io_begin(void) { Serial.begin(115200); }

void io_write(const char *text) { Serial.print(text); }

void io_write_line(const char *text) { Serial.println(text); }

int io_available(void) { return Serial.available(); }

int io_read(void) { return Serial.read(); }

#endif
