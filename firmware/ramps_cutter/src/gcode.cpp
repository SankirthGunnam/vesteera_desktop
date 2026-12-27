#include "cutter.h"

#include <ctype.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void strip_comment(char *line) {
  char *semi = strchr(line, ';');
  if (semi) {
    *semi = 0;
  }
  char *paren = strchr(line, '(');
  if (paren) {
    *paren = 0;
  }
  // trim
  char *start = line;
  while (*start && isspace((unsigned char)*start)) {
    start++;
  }
  if (start != line) {
    memmove(line, start, strlen(start) + 1);
  }
  size_t n = strlen(line);
  while (n > 0 && isspace((unsigned char)line[n - 1])) {
    line[--n] = 0;
  }
}

static bool read_word(const char **p, char *letter, float *value) {
  while (**p && isspace((unsigned char)**p)) {
    (*p)++;
  }
  if (!**p) {
    return false;
  }
  *letter = (char)toupper((unsigned char)**p);
  (*p)++;
  char *end = 0;
  *value = (float)strtod(*p, &end);
  if (end == *p) {
    return false;
  }
  *p = end;
  return true;
}

static int gcode_error(int code) {
  char line[16];
  snprintf(line, sizeof(line), "error:%d", code);
  io_write_line(line);
  return code;
}

int gcode_execute(char *line);

int gcode_execute(char *line) {
  strip_comment(line);
  if (line[0] == 0) {
    io_write_line("ok");
    return 0;
  }

  if (line[0] == '$') {
    if (strcmp(line, "$") == 0) {
      io_write_line("[HLP: $$ $# $G $I $N $X $H]");
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$$") == 0) {
      settings_dump();
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$I") == 0) {
      io_write_line("[VER:1.1f.20170801:Vesteera RAMPS cutter]");
      io_write_line("[OPT:VL,15,128]");
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$G") == 0) {
      io_write_line(planner_absolute() ? "[GC:G0 G54 G17 G21 G90 G94 M5]"
                                       : "[GC:G0 G54 G17 G21 G91 G94 M5]");
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$X") == 0) {
      protocol_unlock();
      io_write_line("[MSG:Caution: Unlocked]");
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$H") == 0) {
      if (!settings_get()->homing) {
        return gcode_error(5);
      }
      planner_home();
      io_write_line("ok");
      return 0;
    }
    if (strcmp(line, "$RST=*") == 0) {
      settings_reset();
      io_write_line("ok");
      return 0;
    }
    if (strncmp(line, "$J=", 3) == 0) {
      bool saved_abs = planner_absolute();
      char *job = line + 3;
      int result = gcode_execute(job);
      planner_set_absolute(saved_abs);
      return result;
    }
    if (line[1] >= '0' && line[1] <= '9') {
      char *eq = strchr(line, '=');
      if (!eq) {
        return gcode_error(3);
      }
      int key = atoi(line + 1);
      float value = (float)strtod(eq + 1, 0);
      if (!settings_set(key, value)) {
        return gcode_error(3);
      }
      io_write_line("ok");
      return 0;
    }
    return gcode_error(3);
  }

  bool has_x = false, has_y = false, has_z = false, has_c = false;
  float x = 0, y = 0, z = 0, c = 0;
  int motion = -1;
  const char *p = line;
  char letter;
  float value;
  while (read_word(&p, &letter, &value)) {
    int iv = (int)lroundf(value);
    switch (letter) {
      case 'G':
        if (iv == 0) {
          motion = MOTION_RAPID;
        } else if (iv == 1) {
          motion = MOTION_FEED;
        } else if (iv == 20) {
          planner_set_inches(true);
        } else if (iv == 21) {
          planner_set_inches(false);
        } else if (iv == 90) {
          planner_set_absolute(true);
        } else if (iv == 91) {
          planner_set_absolute(false);
        } else if (iv == 92) {
          motion = 92;
        } else if (iv == 17 || iv == 54 || iv == 94) {
          // accepted modal no-ops
        } else {
          return gcode_error(20);
        }
        break;
      case 'M':
        if (iv == 3 || iv == 4) {
          planner_plunge();
        } else if (iv == 5) {
          planner_lift();
        } else if (iv == 2 || iv == 30) {
          planner_lift();
        } else {
          return gcode_error(20);
        }
        break;
      case 'X':
        has_x = true;
        x = value;
        break;
      case 'Y':
        has_y = true;
        y = value;
        break;
      case 'Z':
        has_z = true;
        z = value;
        break;
      case 'A':
      case 'C':
        has_c = true;
        c = value;
        break;
      case 'F':
        planner_set_feed(value);
        break;
      case 'S':
        break;
      case 'N':
        protocol_set_line(iv);
        break;
      default:
        return gcode_error(20);
    }
  }

  Pose pose = planner_pose();
  if (motion == 92) {
    if (has_x) {
      pose.x = x;
    }
    if (has_y) {
      pose.y = y;
    }
    if (has_z) {
      pose.z = z;
    }
    if (has_c) {
      pose.c = c;
    }
    planner_set_pose(pose);
    io_write_line("ok");
    return 0;
  }

  if (has_x || has_y || has_z || has_c) {
    if (motion < 0) {
      motion = MOTION_FEED;
    }
    bool absolute = planner_absolute();
    float tx = has_x ? x : (absolute ? pose.x : 0.0f);
    float ty = has_y ? y : (absolute ? pose.y : 0.0f);
    if (has_z || has_c) {
      float tz = has_z ? z : (absolute ? pose.z : 0.0f);
      float tc = has_c ? c : (absolute ? pose.c : 0.0f);
      planner_move_xyzc(tx, ty, tz, tc, motion);
    } else {
      planner_move_xy(tx, ty, motion);
    }
  }

  io_write_line("ok");
  return 0;
}
