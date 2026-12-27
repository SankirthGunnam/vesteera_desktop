#include "cutter.h"

#ifndef NATIVE_SIM

#include <Arduino.h>

void setup() {
  io_begin();
  stepper_init();
  settings_init();
  planner_init();
  protocol_init();
  stepper_enable(true);
  // Banner first so USB hosts can find the Mega before the blade lift finishes.
  protocol_banner();
  planner_lift();
}

void loop() { protocol_poll(); }

#endif
