#include "cutter.h"

#ifdef NATIVE_SIM

#include <stdio.h>
#include <string.h>

int gcode_execute(char *line);

int main(void) {
  io_begin();
  stepper_init();
  settings_init();
  planner_init();
  protocol_init();
  protocol_banner();

  char line[128];
  while (fgets(line, sizeof(line), stdin)) {
    size_t n = strlen(line);
    while (n > 0 && (line[n - 1] == '\n' || line[n - 1] == '\r')) {
      line[--n] = 0;
    }
    if (n == 0) {
      continue;
    }
    if (strcmp(line, "?") == 0) {
      Pose p = planner_pose();
      char status[96];
      snprintf(status, sizeof(status), "<Idle|MPos:%.3f,%.3f,%.3f|FS:%.0f,0>",
               p.x, p.y, p.z, planner_feed());
      io_write_line(status);
      continue;
    }
    gcode_execute(line);
  }
  return 0;
}

#endif
