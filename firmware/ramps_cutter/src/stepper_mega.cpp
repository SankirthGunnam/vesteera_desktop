#include "cutter.h"

#ifndef NATIVE_SIM

#include <Arduino.h>
#include <avr/interrupt.h>

// RAMPS 1.4 on Mega 2560. C is the E0 driver.
static const uint8_t kStepPin[AXIS_COUNT] = {54, 60, 46, 26};
static const uint8_t kDirPin[AXIS_COUNT] = {55, 61, 48, 28};
static const uint8_t kEnablePin[AXIS_COUNT] = {38, 56, 62, 24};

static volatile long position[AXIS_COUNT];
static volatile long target[AXIS_COUNT];
static volatile long delta[AXIS_COUNT];
static volatile long abs_delta[AXIS_COUNT];
static volatile long error[AXIS_COUNT];
static volatile long master;
static volatile uint8_t dir_bits;
static volatile bool busy;
static volatile bool held;
static uint8_t invert_mask;

static void write_dir(void) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    bool forward = (dir_bits & (1 << i)) != 0;
    if (invert_mask & (1 << i)) {
      forward = !forward;
    }
    digitalWrite(kDirPin[i], forward ? HIGH : LOW);
  }
}

void stepper_init(void) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    pinMode(kStepPin[i], OUTPUT);
    pinMode(kDirPin[i], OUTPUT);
    pinMode(kEnablePin[i], OUTPUT);
    digitalWrite(kStepPin[i], LOW);
    digitalWrite(kEnablePin[i], HIGH);  // disabled
    position[i] = 0;
  }
  busy = false;
  held = false;
  invert_mask = 0;

  noInterrupts();
  TCCR1A = 0;
  TCCR1B = 0;
  TCNT1 = 0;
  OCR1A = 2000;
  TCCR1B |= (1 << WGM12);              // CTC
  TCCR1B |= (1 << CS11);               // prescaler 8, 2 MHz
  TIMSK1 |= (1 << OCIE1A);
  interrupts();
}

void stepper_enable(bool on) {
  for (int i = 0; i < AXIS_COUNT; i++) {
    digitalWrite(kEnablePin[i], on ? LOW : HIGH);
  }
}

void stepper_set_invert_mask(uint8_t mask) { invert_mask = mask; }

void stepper_set_position_steps(const long steps[AXIS_COUNT]) {
  noInterrupts();
  for (int i = 0; i < AXIS_COUNT; i++) {
    position[i] = steps[i];
  }
  interrupts();
}

void stepper_get_position_steps(long steps[AXIS_COUNT]) {
  noInterrupts();
  for (int i = 0; i < AXIS_COUNT; i++) {
    steps[i] = position[i];
  }
  interrupts();
}

void stepper_move_steps(const long dest[AXIS_COUNT], float step_rate_hz) {
  noInterrupts();
  master = 0;
  for (int i = 0; i < AXIS_COUNT; i++) {
    target[i] = dest[i];
    delta[i] = dest[i] - position[i];
    abs_delta[i] = delta[i] < 0 ? -delta[i] : delta[i];
    error[i] = 0;
    if (abs_delta[i] > master) {
      master = abs_delta[i];
    }
    if (delta[i] >= 0) {
      dir_bits |= (uint8_t)(1 << i);
    } else {
      dir_bits &= (uint8_t)~(1 << i);
    }
  }
  write_dir();
  if (master == 0) {
    busy = false;
    interrupts();
    return;
  }
  if (step_rate_hz < 20.0f) {
    step_rate_hz = 20.0f;
  }
  if (step_rate_hz > 20000.0f) {
    step_rate_hz = 20000.0f;
  }
  uint16_t ticks = (uint16_t)(2000000.0f / step_rate_hz);
  if (ticks < 100) {
    ticks = 100;
  }
  OCR1A = ticks;
  busy = true;
  interrupts();
}

bool stepper_busy(void) { return busy; }

void stepper_hold(bool hold) { held = hold; }

void stepper_stop(void) {
  noInterrupts();
  busy = false;
  interrupts();
}

void stepper_poll(void) {}

ISR(TIMER1_COMPA_vect) {
  if (!busy || held) {
    return;
  }
  bool any = false;
  for (int i = 0; i < AXIS_COUNT; i++) {
    if (position[i] == target[i]) {
      continue;
    }
    any = true;
    error[i] += abs_delta[i];
    if (error[i] >= master) {
      error[i] -= master;
      digitalWrite(kStepPin[i], HIGH);
      position[i] += (delta[i] > 0) ? 1 : -1;
    }
  }
  for (volatile uint8_t spin = 0; spin < 40; spin++) {
  }
  for (int i = 0; i < AXIS_COUNT; i++) {
    digitalWrite(kStepPin[i], LOW);
  }
  if (!any) {
    busy = false;
  }
}

#endif
