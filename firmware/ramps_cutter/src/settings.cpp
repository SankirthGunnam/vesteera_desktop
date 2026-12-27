#include "cutter.h"

#include <stdio.h>
#include <string.h>

#ifdef NATIVE_SIM
static void persist_load(Settings *out, bool *ok) {
  (void)out;
  *ok = false;
}
static void persist_save(const Settings *in) { (void)in; }
#else
#include <EEPROM.h>

static const uint16_t kMagic = 0x5652;
static const uint16_t kVersion = 1;

static void persist_load(Settings *out, bool *ok) {
  uint16_t magic = 0;
  uint16_t version = 0;
  EEPROM.get(0, magic);
  EEPROM.get(2, version);
  if (magic != kMagic || version != kVersion) {
    *ok = false;
    return;
  }
  EEPROM.get(4, *out);
  *ok = true;
}

static void persist_save(const Settings *in) {
  EEPROM.put(0, kMagic);
  EEPROM.put(2, kVersion);
  EEPROM.put(4, *in);
}
#endif

static Settings current;

static void defaults(Settings *s) {
  memset(s, 0, sizeof(*s));
  // GT2 belt, 20 tooth pulley, 1/16 microstep on A4988.
  s->steps_per_mm[AXIS_X] = 80.0f;
  s->steps_per_mm[AXIS_Y] = 80.0f;
  s->steps_per_mm[AXIS_Z] = 80.0f;
  // Direct-drive 200-step motor at 1/16. C is stored as steps per degree.
  s->steps_per_mm[AXIS_C] = (200.0f * 16.0f) / 360.0f;
  s->max_rate_mm_min[AXIS_X] = 3000.0f;
  s->max_rate_mm_min[AXIS_Y] = 3000.0f;
  s->max_rate_mm_min[AXIS_Z] = 600.0f;
  s->max_rate_mm_min[AXIS_C] = 7200.0f;  // degrees per minute
  s->accel_mm_s2[AXIS_X] = 150.0f;
  s->accel_mm_s2[AXIS_Y] = 150.0f;
  s->accel_mm_s2[AXIS_Z] = 80.0f;
  s->accel_mm_s2[AXIS_C] = 400.0f;
  s->max_travel_mm[AXIS_X] = 900.0f;
  s->max_travel_mm[AXIS_Y] = 600.0f;
  s->max_travel_mm[AXIS_Z] = 20.0f;
  s->max_travel_mm[AXIS_C] = 0.0f;
  s->z_up_mm = 5.0f;
  s->z_down_mm = 0.0f;
  s->corner_deg = 20.0f;
  s->seek_mm_min = 1500.0f;
  s->invert_mask = 0;
  s->homing = 0;
  s->laser_mode = 1;
}

void settings_init(void) {
  bool ok = false;
  persist_load(&current, &ok);
  if (!ok) {
    defaults(&current);
  }
  stepper_set_invert_mask(current.invert_mask);
}

Settings *settings_get(void) { return &current; }

void settings_save(void) { persist_save(&current); }

void settings_reset(void) {
  defaults(&current);
  settings_save();
  stepper_set_invert_mask(current.invert_mask);
}

bool settings_set(int key, float value) {
  Settings *s = &current;
  switch (key) {
    case 3:
      s->invert_mask = (uint8_t)value;
      stepper_set_invert_mask(s->invert_mask);
      break;
    case 22:
      s->homing = value != 0.0f;
      break;
    case 24:
      s->seek_mm_min = value;
      break;
    case 32:
      s->laser_mode = value != 0.0f;
      break;
    case 100:
      s->steps_per_mm[AXIS_X] = value;
      break;
    case 101:
      s->steps_per_mm[AXIS_Y] = value;
      break;
    case 102:
      s->steps_per_mm[AXIS_Z] = value;
      break;
    case 103:
      s->steps_per_mm[AXIS_C] = value;
      break;
    case 110:
      s->max_rate_mm_min[AXIS_X] = value;
      break;
    case 111:
      s->max_rate_mm_min[AXIS_Y] = value;
      break;
    case 112:
      s->max_rate_mm_min[AXIS_Z] = value;
      break;
    case 113:
      s->max_rate_mm_min[AXIS_C] = value;
      break;
    case 120:
      s->accel_mm_s2[AXIS_X] = value;
      break;
    case 121:
      s->accel_mm_s2[AXIS_Y] = value;
      break;
    case 122:
      s->accel_mm_s2[AXIS_Z] = value;
      break;
    case 123:
      s->accel_mm_s2[AXIS_C] = value;
      break;
    case 130:
      s->max_travel_mm[AXIS_X] = value;
      break;
    case 131:
      s->max_travel_mm[AXIS_Y] = value;
      break;
    case 132:
      s->max_travel_mm[AXIS_Z] = value;
      break;
    case 140:
      s->corner_deg = value;
      break;
    case 141:
      s->z_up_mm = value;
      break;
    case 142:
      s->z_down_mm = value;
      break;
    default:
      return false;
  }
  settings_save();
  return true;
}

void settings_dump(void) {
  Settings *s = &current;
  char line[48];
  snprintf(line, sizeof(line), "$3=%u", s->invert_mask);
  io_write_line(line);
  snprintf(line, sizeof(line), "$22=%u", s->homing);
  io_write_line(line);
  snprintf(line, sizeof(line), "$24=%.3f", s->seek_mm_min);
  io_write_line(line);
  snprintf(line, sizeof(line), "$32=%u", s->laser_mode);
  io_write_line(line);
  snprintf(line, sizeof(line), "$100=%.3f", s->steps_per_mm[AXIS_X]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$101=%.3f", s->steps_per_mm[AXIS_Y]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$102=%.3f", s->steps_per_mm[AXIS_Z]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$103=%.3f", s->steps_per_mm[AXIS_C]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$110=%.3f", s->max_rate_mm_min[AXIS_X]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$111=%.3f", s->max_rate_mm_min[AXIS_Y]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$112=%.3f", s->max_rate_mm_min[AXIS_Z]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$113=%.3f", s->max_rate_mm_min[AXIS_C]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$120=%.3f", s->accel_mm_s2[AXIS_X]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$121=%.3f", s->accel_mm_s2[AXIS_Y]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$122=%.3f", s->accel_mm_s2[AXIS_Z]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$123=%.3f", s->accel_mm_s2[AXIS_C]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$130=%.3f", s->max_travel_mm[AXIS_X]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$131=%.3f", s->max_travel_mm[AXIS_Y]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$132=%.3f", s->max_travel_mm[AXIS_Z]);
  io_write_line(line);
  snprintf(line, sizeof(line), "$140=%.3f", s->corner_deg);
  io_write_line(line);
  snprintf(line, sizeof(line), "$141=%.3f", s->z_up_mm);
  io_write_line(line);
  snprintf(line, sizeof(line), "$142=%.3f", s->z_down_mm);
  io_write_line(line);
}
