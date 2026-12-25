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

/// Proper interior intersection of segments `a1→a2` and `b1→b2`.
fn segment_intersection(a1: Point2, a2: Point2, b1: Point2, b2: Point2) -> Option<Point2> {
    let r = a2.sub(a1);
    let s = b2.sub(b1);
    let denom = r.x * s.y - r.y * s.x;
    if denom.abs() < 1e-12 {
        return None;
    }
    let q_p = b1.sub(a1);
    let t = (q_p.x * s.y - q_p.y * s.x) / denom;
    let u = (q_p.x * r.y - q_p.y * r.x) / denom;
    const EPS: f64 = 1e-8;
    if t > EPS && t < 1.0 - EPS && u > EPS && u < 1.0 - EPS {
        Some(a1.add(r.scale(t)))
    } else {
        None
    }
}

fn edges_are_adjacent(i: usize, j: usize, n: usize) -> bool {
    i == j || (i + 1) % n == j || (j + 1) % n == i
}

/// First proper crossing of two non-adjacent edges on a closed ring.
///
/// Local dart bow-ties are preferred over distant crossings so trimming a
/// narrow dart cannot splice a long chord across the panel.
fn first_self_intersection(ring: &[Point2]) -> Option<(usize, usize, Point2)> {
    let n = ring.len();
    if n < 4 {
        return None;
    }
    let mut best: Option<(usize, usize, usize, Point2)> = None;
    for i in 0..n {
        let a1 = ring[i];
        let a2 = ring[(i + 1) % n];
        for j in (i + 1)..n {
            if edges_are_adjacent(i, j, n) {
                continue;
            }
            let b1 = ring[j];
            let b2 = ring[(j + 1) % n];
            if let Some(point) = segment_intersection(a1, a2, b1, b2) {
                let span = (j - i).min(n - (j - i));
                match best {
                    Some((best_span, _, _, _)) if span >= best_span => {}
                    _ => best = Some((span, i, j, point)),
                }
            }
        }
    }
    best.map(|(_, i, j, point)| (i, j, point))
}

/// True when a closed ring crosses itself.
pub fn ring_self_intersects(points: &[Point2]) -> bool {
    first_self_intersection(&dedupe(points)).is_some()
}

fn ring_from_slice(points: &[Point2]) -> Vec<Point2> {
    dedupe(points)
}

/// After two edges cross, keep the larger of the two loops they form.
fn keep_larger_loop(ring: &[Point2], i: usize, j: usize, point: Point2) -> Vec<Point2> {
    let n = ring.len();
    let mut outer = Vec::new();
    for k in 0..=i {
        outer.push(ring[k]);
    }
    outer.push(point);
    let mut k = (j + 1) % n;
    while k != 0 {
        outer.push(ring[k]);
        k = (k + 1) % n;
    }

    let mut inner = vec![point];
    for index in (i + 1)..=j {
        inner.push(ring[index]);
    }

    let outer = ring_from_slice(&outer);
    let inner = ring_from_slice(&inner);
    if polygon_area(&inner) > polygon_area(&outer) && inner.len() >= 3 {
        inner
    } else if outer.len() >= 3 {
        outer
    } else {
        ring.to_vec()
    }
}

/// Remove bow-tie crossings left by an outward offset, keeping the outer cut line.
///
/// A dart narrower than twice the seam allowance makes the two offset legs meet
/// and then cross. Trimming at that crossing leaves one cut line instead of an X.
pub fn remove_self_intersections(points: &[Point2]) -> Vec<Point2> {
    let mut ring = dedupe(points);
    let limit = ring.len().saturating_mul(ring.len()).max(8);
    for _ in 0..limit {
        let Some((i, j, point)) = first_self_intersection(&ring) else {
            break;
        };
        let next = keep_larger_loop(&ring, i, j, point);
        if next.len() < 3 || next == ring {
            break;
        }
        ring = next;
    }
    ring
}

/// Parameter `t` in 0..=1 of the closest point on a closed ring.
pub fn parameter_on_ring(points: &[Point2], target: Point2) -> f64 {
    let ring = dedupe(points);
    if ring.len() < 2 {
        return 0.0;
    }
    let mut closed = ring;
    closed.push(closed[0]);
    let total = polyline_length(&closed);
    if total <= f64::EPSILON {
        return 0.0;
    }

    let mut best_dist = f64::MAX;
    let mut best_len = 0.0;
    let mut walked = 0.0;
    for window in closed.windows(2) {
        let start = window[0];
        let end = window[1];
        let segment = end.sub(start);
        let length = segment.length();
        if length > f64::EPSILON {
            let t = target.sub(start).dot(segment) / (length * length);
            let t = t.clamp(0.0, 1.0);
            let projected = start.add(segment.scale(t));
            let dist = projected.sub(target).length();
            if dist < best_dist {
                best_dist = dist;
                best_len = walked + t * length;
            }
        }
        walked += length;
    }
    (best_len / total).clamp(0.0, 1.0)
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
/// Crossings left by a dart narrower than twice the allowance are trimmed so the
/// cut line stays a simple ring.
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
        let mitre_len = mitre.length();
        // Dart apexes are too sharp for a mitre: the join runs away into a spike.
        // A bevel keeps the cut line a workable distance from the stitch line.
        if mitre_len > distance * 2.4 {
            out.push(cur.add(normal_in.scale(distance)));
            out.push(cur.add(normal_out.scale(distance)));
            continue;
        }
        let cap = distance * MITRE_LIMIT;
        if mitre_len > cap && mitre_len > f64::EPSILON {
            mitre = mitre.scale(cap / mitre_len);
        }

        out.push(cur.add(mitre));
    }

    remove_self_intersections(&ensure_ccw(dedupe(&out)))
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
    fn sharp_dart_apex_uses_a_bevel_instead_of_a_spike() {
        let dart = vec![
            Point2::new(0.0, 0.0),
            Point2::new(80.0, 0.0),
            Point2::new(40.0, 8.0),
            Point2::new(80.0, 16.0),
            Point2::new(0.0, 16.0),
        ];
        let cut = offset_polygon(&dart, 10.0);
        let max_x = cut.iter().map(|p| p.x).fold(f64::MIN, f64::max);
        assert!(max_x < 100.0, "dart offset spiked to {max_x}");
        assert!(cut.len() >= 3);
        assert!(!ring_self_intersects(&cut), "dart offset still crosses itself");
    }

    #[test]
    fn dart_allowance_joins_instead_of_crossing() {
        // A 15 mm dart mouth with a 10 mm allowance: the offset legs meet
        // before the apex and must not continue into an X.
        let dart = vec![
            Point2::new(0.0, 0.0),
            Point2::new(100.0, 0.0),
            Point2::new(100.0, 42.5),
            Point2::new(60.0, 50.0),
            Point2::new(100.0, 57.5),
            Point2::new(100.0, 100.0),
            Point2::new(0.0, 100.0),
        ];
        let cut = offset_polygon(&dart, 10.0);
        assert!(
            !ring_self_intersects(&cut),
            "seam allowance crossed at the dart: {:?}",
            cut
        );
        assert!(polygon_area(&cut) > polygon_area(&dart));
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