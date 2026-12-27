#include "cutter.h"

#ifdef NATIVE_SIM

static long position[AXIS_COUNT];
static bool held;

void stepper_init(void) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    position[i] = 0;
  }
  held = false;
}

void stepper_enable(bool on) { (void)on; }

void stepper_set_invert_mask(uint8_t mask) { (void)mask; }

void stepper_set_position_steps(const long steps[AXIS_COUNT]) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    position[i] = steps[i];
  }
}

void stepper_get_position_steps(long steps[AXIS_COUNT]) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    steps[i] = position[i];
  }
}

void stepper_move_steps(const long dest[AXIS_COUNT], float step_rate_hz) {
  (void)step_rate_hz;
  if (held) {
    return;
  }
  for (int i = 0; i < AXIS_COUNT; i++) {
    position[i] = dest[i];
  }
}

bool stepper_busy(void) { return false; }

void stepper_hold(bool hold) { held = hold; }

void stepper_stop(void) {}

void stepper_poll(void) {}

#endif
