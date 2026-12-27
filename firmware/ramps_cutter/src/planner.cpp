#include "cutter.h"

#include <math.h>
#include <stdio.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static Pose pose;
static bool blade_down;
static bool absolute_mode = true;
static bool inches = false;
static float feed_mm_min = 1200.0f;
static bool have_heading = false;
static float heading_deg = 0.0f;

static float unit_scale(void) { return inches ? 25.4f : 1.0f; }

static float wrap180(float deg) {
  while (deg > 180.0f) {
    deg -= 360.0f;
  }
  while (deg < -180.0f) {
    deg += 360.0f;
  }
  return deg;
}

// A rotary wheel cuts the same line at heading and heading+180.
static float wrap90(float deg) {
  deg = wrap180(deg);
  if (deg > 90.0f) {
    deg -= 180.0f;
  } else if (deg < -90.0f) {
    deg += 180.0f;
  }
  return deg;
}

static float heading_of(float dx, float dy) {
  return (float)(atan2((double)dy, (double)dx) * 180.0 / M_PI);
}

static long to_steps(int axis, float value) {
  return lroundf(value * settings_get()->steps_per_mm[axis]);
}

static void pose_from_steps(void) {
  long steps[AXIS_COUNT];
  stepper_get_position_steps(steps);
  Settings *s = settings_get();
  pose.x = steps[AXIS_X] / s->steps_per_mm[AXIS_X];
  pose.y = steps[AXIS_Y] / s->steps_per_mm[AXIS_Y];
  pose.z = steps[AXIS_Z] / s->steps_per_mm[AXIS_Z];
  pose.c = steps[AXIS_C] / s->steps_per_mm[AXIS_C];
}

static void run_to(Pose target, float feed) {
  Settings *s = settings_get();
  long now[AXIS_COUNT];
  long dest[AXIS_COUNT];
  stepper_get_position_steps(now);
  dest[AXIS_X] = to_steps(AXIS_X, target.x);
  dest[AXIS_Y] = to_steps(AXIS_Y, target.y);
  dest[AXIS_Z] = to_steps(AXIS_Z, target.z);
  dest[AXIS_C] = to_steps(AXIS_C, target.c);

  float dx = target.x - pose.x;
  float dy = target.y - pose.y;
  float dz = target.z - pose.z;
  float dc = target.c - pose.c;
  float dist = sqrtf(dx * dx + dy * dy + dz * dz);
  if (dist < 0.0001f) {
    dist = fabsf(dc) * 0.2f;  // treat 1 deg as 0.2 mm so C-only turns still move
  }
  float rate = feed;
  if (rate < 1.0f) {
    rate = 1.0f;
  }
  float hz = (rate / 60.0f) * s->steps_per_mm[AXIS_X];
  if (hz < 20.0f) {
    hz = 20.0f;
  }

#ifdef NATIVE_SIM
  char line[96];
  snprintf(line, sizeof(line), "MOVE X%.3f Y%.3f Z%.3f C%.3f F%.1f blade=%d",
           target.x, target.y, target.z, target.c, rate, blade_down ? 1 : 0);
  io_write_line(line);
#endif

  stepper_move_steps(dest, hz);
  planner_wait();
  pose = target;
}

void planner_init(void) {
  pose.x = pose.y = pose.z = pose.c = 0.0f;
  blade_down = false;
  absolute_mode = true;
  inches = false;
  feed_mm_min = 1200.0f;
  have_heading = false;
  heading_deg = 0.0f;
  long zero[AXIS_COUNT] = {0, 0, 0, 0};
  stepper_set_position_steps(zero);
}

Pose planner_pose(void) {
  // Status must follow the steppers while a line is still running. The cached
  // pose only snaps to the target after the move finishes, which left the
  // canvas head frozen for the whole G0/G1.
  if (stepper_busy()) {
    pose_from_steps();
  }
  return pose;
}

void planner_set_pose(Pose next) {
  pose = next;
  long steps[AXIS_COUNT];
  steps[AXIS_X] = to_steps(AXIS_X, pose.x);
  steps[AXIS_Y] = to_steps(AXIS_Y, pose.y);
  steps[AXIS_Z] = to_steps(AXIS_Z, pose.z);
  steps[AXIS_C] = to_steps(AXIS_C, pose.c);
  stepper_set_position_steps(steps);
}

void planner_sync_from_steps(void) { pose_from_steps(); }

bool planner_blade_down(void) { return blade_down; }

void planner_set_feed(float mm_min) {
  if (mm_min > 0.0f) {
    feed_mm_min = mm_min;
  }
}

float planner_feed(void) { return feed_mm_min; }

void planner_set_absolute(bool absolute) { absolute_mode = absolute; }

bool planner_absolute(void) { return absolute_mode; }

void planner_set_inches(bool use_inches) { inches = use_inches; }

void planner_wait(void) {
  while (stepper_busy()) {
    stepper_poll();
    protocol_poll();
  }
}

void planner_lift(void) {
  Settings *s = settings_get();
  blade_down = false;
  if (fabsf(pose.z - s->z_up_mm) < 0.001f) {
    return;
  }
  Pose target = pose;
  target.z = s->z_up_mm;
  run_to(target, s->max_rate_mm_min[AXIS_Z]);
}

void planner_plunge(void) {
  Settings *s = settings_get();
  blade_down = true;
  if (fabsf(pose.z - s->z_down_mm) < 0.001f) {
    return;
  }
  Pose target = pose;
  target.z = s->z_down_mm;
  run_to(target, s->max_rate_mm_min[AXIS_Z]);
}

static void orient_for_cut(float dx, float dy) {
  if (fabsf(dx) < 0.0001f && fabsf(dy) < 0.0001f) {
    return;
  }
  float want = heading_of(dx, dy);
  float delta = have_heading ? wrap90(want - heading_deg) : wrap90(want - pose.c);
  if (fabsf(delta) < 0.4f) {
    heading_deg = pose.c;
    have_heading = true;
    return;
  }

  Settings *s = settings_get();
  bool sharp = have_heading && fabsf(delta) >= s->corner_deg;
  bool was_down = blade_down;
  if (sharp && was_down) {
    planner_lift();
  }

  Pose turned = pose;
  turned.c = pose.c + delta;
  run_to(turned, s->max_rate_mm_min[AXIS_C]);
  heading_deg = turned.c;
  have_heading = true;

  if (sharp && was_down) {
    planner_plunge();
  }
}

void planner_move_xy(float x, float y, int motion) {
  float scale = unit_scale();
  float tx = absolute_mode ? x * scale : pose.x + x * scale;
  float ty = absolute_mode ? y * scale : pose.y + y * scale;
  float dx = tx - pose.x;
  float dy = ty - pose.y;

  if (motion == MOTION_RAPID) {
    planner_lift();
    if (fabsf(dx) > 0.0001f || fabsf(dy) > 0.0001f) {
      float want = heading_of(dx, dy);
      float delta = wrap90(want - pose.c);
      Pose ready = pose;
      ready.x = tx;
      ready.y = ty;
      ready.c = pose.c + delta;
      heading_deg = ready.c;
      have_heading = true;
      Settings *s = settings_get();
      float rapid = s->max_rate_mm_min[AXIS_X];
      if (s->max_rate_mm_min[AXIS_Y] < rapid) {
        rapid = s->max_rate_mm_min[AXIS_Y];
      }
      run_to(ready, rapid);
    }
    return;
  }

  orient_for_cut(dx, dy);
  Pose target = pose;
  target.x = tx;
  target.y = ty;
  run_to(target, feed_mm_min);
}

void planner_move_xyzc(float x, float y, float z, float c, int motion) {
  float scale = unit_scale();
  Pose target = pose;
  target.x = absolute_mode ? x * scale : pose.x + x * scale;
  target.y = absolute_mode ? y * scale : pose.y + y * scale;
  target.z = absolute_mode ? z * scale : pose.z + z * scale;
  target.c = absolute_mode ? c : pose.c + c;
  float feed = motion == MOTION_RAPID ? settings_get()->max_rate_mm_min[AXIS_X]
                                      : feed_mm_min;
  run_to(target, feed);
}

void planner_home(void) {
  bool saved_abs = absolute_mode;
  absolute_mode = true;
  planner_lift();
  planner_move_xy(0.0f, 0.0f, MOTION_RAPID);
  absolute_mode = saved_abs;
  have_heading = false;
}
