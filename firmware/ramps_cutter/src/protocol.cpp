#include "cutter.h"

#include <stdio.h>
#include <string.h>

int gcode_execute(char *line);

static char buffer[96];
static uint8_t length;
static bool held;
static bool in_status;
static int line_number;

void protocol_init(void) {
  length = 0;
  held = false;
  in_status = false;
  line_number = 0;
  buffer[0] = 0;
}

void protocol_set_line(int line) { line_number = line; }

int protocol_line(void) { return line_number; }

bool protocol_held(void) { return held; }

void protocol_unlock(void) {
  held = false;
  stepper_hold(false);
  stepper_enable(true);
}

void protocol_banner(void) {
  io_write_line("Grbl 1.1f ['$' for help]");
  io_write_line("[MSG:Vesteera RAMPS blade cutter]");
}

static void send_status(void) {
  Pose p = planner_pose();
  const char *state = "Idle";
  if (held) {
    state = "Hold";
  } else if (stepper_busy()) {
    state = "Run";
  }
  char line[96];
  if (line_number > 0) {
    snprintf(line, sizeof(line), "<%s|MPos:%.3f,%.3f,%.3f|FS:%.0f,0|Ln:%d>",
             state, p.x, p.y, p.z, planner_feed(), line_number);
  } else {
    snprintf(line, sizeof(line), "<%s|MPos:%.3f,%.3f,%.3f|FS:%.0f,0>", state, p.x,
             p.y, p.z, planner_feed());
  }
  io_write_line(line);
}

void protocol_poll(void) {
  while (io_available() > 0) {
    int raw = io_read();
    if (raw < 0) {
      break;
    }
    char ch = (char)raw;
    if (ch == '?') {
      send_status();
      continue;
    }
    if (ch == '!') {
      held = true;
      stepper_hold(true);
      continue;
    }
    if (ch == '~') {
      held = false;
      stepper_hold(false);
      continue;
    }
    if ((unsigned char)ch == 0x18) {
      stepper_stop();
      planner_lift();
      protocol_unlock();
      length = 0;
      protocol_banner();
      continue;
    }
    if ((unsigned char)ch == 0x85) {
      stepper_stop();
      continue;
    }
    if (ch == '\r' || ch == '\n') {
      if (length == 0) {
        io_write_line("ok");
        continue;
      }
      buffer[length] = 0;
      length = 0;
      // GRBL keeps $-commands alive while held or locked. Motion stays blocked
      // until $X or ~ clears the hold.
      if (!held || buffer[0] == '$') {
        gcode_execute(buffer);
      } else {
        io_write_line("error:9");
      }
      continue;
    }
    if (length + 1 < sizeof(buffer)) {
      buffer[length++] = ch;
    }
  }
}
