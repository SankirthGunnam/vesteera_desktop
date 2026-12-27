#pragma once

#include <stdbool.h>
#include <stdint.h>

enum {
  AXIS_X = 0,
  AXIS_Y = 1,
  AXIS_Z = 2,
  AXIS_C = 3,
  AXIS_COUNT = 4
};

enum {
  MOTION_RAPID = 0,
  MOTION_FEED = 1
};

typedef struct {
  float steps_per_mm[AXIS_COUNT];
  float max_rate_mm_min[AXIS_COUNT];
  float accel_mm_s2[AXIS_COUNT];
  float max_travel_mm[AXIS_COUNT];
  float z_up_mm;
  float z_down_mm;
  float corner_deg;
  float seek_mm_min;
  uint8_t invert_mask;
  uint8_t homing;
  uint8_t laser_mode;
} Settings;

typedef struct {
  float x;
  float y;
  float z;
  float c;
} Pose;

void io_begin(void);
void io_write(const char *text);
void io_write_line(const char *text);
int io_available(void);
int io_read(void);

void stepper_init(void);
void stepper_enable(bool on);
void stepper_set_invert_mask(uint8_t mask);
void stepper_set_position_steps(const long steps[AXIS_COUNT]);
void stepper_get_position_steps(long steps[AXIS_COUNT]);
void stepper_move_steps(const long target[AXIS_COUNT], float step_rate_hz);
bool stepper_busy(void);
void stepper_hold(bool hold);
void stepper_stop(void);
void stepper_poll(void);

void settings_init(void);
Settings *settings_get(void);
void settings_save(void);
void settings_reset(void);
bool settings_set(int key, float value);
void settings_dump(void);

void planner_init(void);
Pose planner_pose(void);
void planner_set_pose(Pose pose);
void planner_sync_from_steps(void);
bool planner_blade_down(void);
void planner_set_feed(float mm_min);
float planner_feed(void);
void planner_set_absolute(bool absolute);
bool planner_absolute(void);
void planner_set_inches(bool inches);
void planner_lift(void);
void planner_plunge(void);
void planner_move_xy(float x, float y, int motion);
void planner_move_xyzc(float x, float y, float z, float c, int motion);
void planner_home(void);
void planner_wait(void);

void protocol_init(void);
void protocol_poll(void);
void protocol_banner(void);
void protocol_unlock(void);
bool protocol_held(void);
void protocol_set_line(int line);
int protocol_line(void);
