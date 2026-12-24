//! Polygon and polyline helpers shared by panel construction, export, and G-code.

/// A 2D point in millimetres, in pattern space.
#[derive(Clone, Copy, Debug, PartialEq, Default)]
pub struct Point2 {
    pub x: f64,
    pub y: f64,
}

impl Point2 {
    pub fn new(x: f64, y: f64) -> Self {
        Self { x, y }
    }

    pub fn add(self, other: Point2) -> Point2 {
        Point2::new(self.x + other.x, self.y + other.y)
    }

    pub fn sub(self, other: Point2) -> Point2 {
        Point2::new(self.x - other.x, self.y - other.y)
    }

    pub fn scale(self, factor: f64) -> Point2 {
        Point2::new(self.x * factor, self.y * factor)
    }

    pub fn dot(self, other: Point2) -> f64 {
        self.x * other.x + self.y * other.y
    }

    pub fn length(self) -> f64 {
        (self.x * self.x + self.y * self.y).sqrt()
    }

    pub fn normalize(self) -> Point2 {
        let len = self.length();
        if len <= f64::EPSILON {
            Point2::new(0.0, 0.0)
        } else {
            self.scale(1.0 / len)
        }
    }

    /// Outward normal for a counter-clockwise polygon: the edge rotated 90 degrees clockwise.
    pub fn outward_normal(self) -> Point2 {
        Point2::new(self.y, -self.x)
    }
}

/// Mitre ratio cap, matching the default mitre limit used by Shapely's `join_style=2`.
const MITRE_LIMIT: f64 = 5.0;

/// Signed area; positive for counter-clockwise rings.
pub fn polygon_signed_area(points: &[Point2]) -> f64 {
    if points.len() < 3 {
        return 0.0;
    }
    let mut sum = 0.0;
    for i in 0..points.len() {
        let a = points[i];
        let b = points[(i + 1) % points.len()];
        sum += a.x * b.y - b.x * a.y;
    }
    sum * 0.5
}

/// Absolute area of a ring.
pub fn polygon_area(points: &[Point2]) -> f64 {
    polygon_signed_area(points).abs()
}

/// Total length of an open polyline.
pub fn polyline_length(points: &[Point2]) -> f64 {
    if points.len() < 2 {
        return 0.0;
    }
    points
        .windows(2)
        .map(|w| w[1].sub(w[0]).length())
        .sum()
}

/// Point at parameter `t` (0..=1) along an open polyline, measured by arc length.
pub fn point_at_parameter(points: &[Point2], t: f64) -> Option<Point2> {
    if points.is_empty() {
        return None;
    }
    if points.len() == 1 {
        return Some(points[0]);
    }
    let total = polyline_length(points);
    if total <= f64::EPSILON {
        return Some(points[0]);
    }
    let target = t.clamp(0.0, 1.0) * total;
    let mut walked = 0.0;
    for w in points.windows(2) {
        let seg = w[1].sub(w[0]).length();
        if walked + seg >= target && seg > f64::EPSILON {
            let local = (target - walked) / seg;
            return Some(w[0].add(w[1].sub(w[0]).scale(local)));
        }
        walked += seg;
    }
    points.last().copied()
}

/// Point at parameter `t` (0..=1) around a closed ring, measured by arc length.
///
/// Notch positions are specified against the seam perimeter, which includes the
/// closing edge, so ring sampling is distinct from [`point_at_parameter`].
pub fn point_on_ring(points: &[Point2], t: f64) -> Option<Point2> {
    let ring = dedupe(points);
    if ring.len() < 2 {
        return ring.first().copied();
    }
    let mut closed = ring;
    closed.push(closed[0]);
    point_at_parameter(&closed, t)
}

/// Drop repeated and nearly-coincident vertices.
fn dedupe(points: &[Point2]) -> Vec<Point2> {
    let mut out: Vec<Point2> = Vec::with_capacity(points.len());
    for p in points {
        match out.last() {
            Some(last) if last.sub(*p).length() < 1e-9 => {}
            _ => out.push(*p),
        }
    }
    while out.len() > 1 {
        let first = out[0];
        let last = *out.last().unwrap();
        if first.sub(last).length() < 1e-9 {
            out.pop();
        } else {
            break;
        }
    }
    out
}

/// Return the ring counter-clockwise so outward normals point away from the interior.
fn ensure_ccw(points: Vec<Point2>) -> Vec<Point2> {
    if polygon_signed_area(&points) < 0.0 {
        let mut reversed = points;
        reversed.reverse();
        reversed
    } else {
        points
    }
}

/// Offset a closed ring outward by `distance` millimetres using a mitre join.
///
/// This is the seam-allowance operation: the stitch line grows into the cut line.
/// Sharp reflex corners are capped at the mitre limit so a spike cannot run away.
pub fn offset_polygon(points: &[Point2], distance: f64) -> Vec<Point2> {
    let pts = ensure_ccw(dedupe(points));
    if pts.len() < 3 || distance == 0.0 {
        return pts;
    }

    let n = pts.len();
    let mut out = Vec::with_capacity(n);

    for i in 0..n {
        let prev = pts[(i + n - 1) % n];
        let cur = pts[i];
        let next = pts[(i + 1) % n];

        let dir_in = cur.sub(prev).normalize();
        let dir_out = next.sub(cur).normalize();
        if dir_in.length() <= f64::EPSILON || dir_out.length() <= f64::EPSILON {
            out.push(cur);
            continue;
        }

        let normal_in = dir_in.outward_normal();
        let normal_out = dir_out.outward_normal();
        let cos_between = normal_in.dot(normal_out);
        let denom = 1.0 + cos_between;

        if denom < 1e-6 {
            // The ring folds back on itself here; fall back to the incoming edge normal.
            out.push(cur.add(normal_in.scale(distance)));
            continue;
        }

        let mut mitre = normal_in.add(normal_out).scale(distance / denom);
        let cap = distance * MITRE_LIMIT;
        let mitre_len = mitre.length();
        if mitre_len > cap && mitre_len > f64::EPSILON {
            mitre = mitre.scale(cap / mitre_len);
        }

        out.push(cur.add(mitre));
    }

    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square(size: f64) -> Vec<Point2> {
        vec![
            Point2::new(0.0, 0.0),
            Point2::new(size, 0.0),
            Point2::new(size, size),
            Point2::new(0.0, size),
        ]
    }

    #[test]
    fn signed_area_positive_for_counter_clockwise_ring() {
        assert!((polygon_signed_area(&square(100.0)) - 10_000.0).abs() < 1e-9);
    }

    #[test]
    fn signed_area_negative_when_ring_is_clockwise() {
        let mut pts = square(100.0);
        pts.reverse();
        assert!(polygon_signed_area(&pts) < 0.0);
    }

    #[test]
    fn offsetting_a_square_grows_it_by_the_allowance_on_every_side() {
        let cut = offset_polygon(&square(100.0), 10.0);
        assert_eq!(cut.len(), 4);
        // 120 x 120 with mitred corners.
        assert!((polygon_area(&cut) - 14_400.0).abs() < 1e-6);

        let min_x = cut.iter().map(|p| p.x).fold(f64::MAX, f64::min);
        let max_x = cut.iter().map(|p| p.x).fold(f64::MIN, f64::max);
        assert!((min_x + 10.0).abs() < 1e-9);
        assert!((max_x - 110.0).abs() < 1e-9);
    }

    #[test]
    fn offset_honours_input_orientation() {
        let mut clockwise = square(100.0);
        clockwise.reverse();
        let cut = offset_polygon(&clockwise, 10.0);
        // Still grows outward rather than collapsing inward.
        assert!((polygon_area(&cut) - 14_400.0).abs() < 1e-6);
    }

    #[test]
    fn zero_distance_returns_the_original_ring() {
        let cut = offset_polygon(&square(50.0), 0.0);
        assert_eq!(cut.len(), 4);
        assert!((polygon_area(&cut) - 2_500.0).abs() < 1e-9);
    }

    #[test]
    fn straight_through_vertices_keep_the_ring_size() {
        // A square with an extra midpoint on the bottom edge is still 100 x 100.
        let pts = vec![
            Point2::new(0.0, 0.0),
            Point2::new(50.0, 0.0),
            Point2::new(100.0, 0.0),
            Point2::new(100.0, 100.0),
            Point2::new(0.0, 100.0),
        ];
        let cut = offset_polygon(&pts, 5.0);
        assert!((polygon_area(&cut) - 12_100.0).abs() < 1e-6);
    }

    #[test]
    fn point_at_parameter_walks_by_arc_length() {
        let line = vec![Point2::new(0.0, 0.0), Point2::new(100.0, 0.0)];
        let mid = point_at_parameter(&line, 0.5).unwrap();
        assert!((mid.x - 50.0).abs() < 1e-9);
        assert!(mid.y.abs() < 1e-9);
    }

    #[test]
    fn polyline_length_sums_segments() {
        let line = vec![
            Point2::new(0.0, 0.0),
            Point2::new(3.0, 4.0),
            Point2::new(3.0, 0.0),
        ];
        assert!((polyline_length(&line) - 9.0).abs() < 1e-9);
    }
}