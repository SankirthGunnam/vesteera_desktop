//! Curve sampling so drafted necklines and armholes become stitch-line rings.

use crate::geometry::Point2;

/// Sample a quadratic Bezier, including both endpoints.
pub fn quadratic(start: Point2, control: Point2, end: Point2, segments: usize) -> Vec<Point2> {
    let steps = segments.max(1);
    (0..=steps)
        .map(|i| {
            let t = i as f64 / steps as f64;
            let u = 1.0 - t;
            Point2::new(
                u * u * start.x + 2.0 * u * t * control.x + t * t * end.x,
                u * u * start.y + 2.0 * u * t * control.y + t * t * end.y,
            )
        })
        .collect()
}

/// Append `points`, skipping the first when the ring already holds it.
pub fn extend(ring: &mut Vec<Point2>, points: &[Point2]) {
    let skip = usize::from(!ring.is_empty());
    ring.extend(points.iter().copied().skip(skip));
}

/// Linear interpolation between two points.
pub fn lerp(start: Point2, end: Point2, t: f64) -> Point2 {
    start.add(end.sub(start).scale(t))
}

/// Quadratic curve that passes near `through` at the midpoint.
pub fn quadratic_through(start: Point2, through: Point2, end: Point2, segments: usize) -> Vec<Point2> {
    let mid = lerp(start, end, 0.5);
    let control = Point2::new(2.0 * through.x - mid.x, 2.0 * through.y - mid.y);
    quadratic(start, control, end, segments)
}

/// Closest point on an open polyline, with the arc length to that point.
pub fn closest_on_polyline(points: &[Point2], target: Point2) -> (f64, Point2) {
    if points.is_empty() {
        return (0.0, target);
    }
    if points.len() == 1 {
        return (0.0, points[0]);
    }

    let mut best_dist = f64::MAX;
    let mut best_len = 0.0;
    let mut best_point = points[0];
    let mut walked = 0.0;

    for window in points.windows(2) {
        let start = window[0];
        let end = window[1];
        let span = end.sub(start);
        let length = span.length();
        let t = if length <= f64::EPSILON {
            0.0
        } else {
            ((target.sub(start).dot(span)) / (length * length)).clamp(0.0, 1.0)
        };
        let point = start.add(span.scale(t));
        let dist = point.sub(target).length();
        if dist < best_dist {
            best_dist = dist;
            best_len = walked + length * t;
            best_point = point;
        }
        walked += length;
    }

    (best_len, best_point)
}

fn point_at_length(points: &[Point2], distance: f64) -> Point2 {
    if points.is_empty() {
        return Point2::new(0.0, 0.0);
    }
    let total = crate::geometry::polyline_length(points);
    if total <= f64::EPSILON {
        return points[0];
    }
    crate::geometry::point_at_parameter(points, (distance / total).clamp(0.0, 1.0))
        .unwrap_or(points[0])
}

fn slice_polyline(points: &[Point2], start_len: f64, end_len: f64) -> Vec<Point2> {
    if points.len() < 2 {
        return points.to_vec();
    }
    let mut out = vec![point_at_length(points, start_len)];
    let mut walked = 0.0;
    for window in points.windows(2) {
        walked += window[1].sub(window[0]).length();
        if walked > start_len + 1e-6 && walked < end_len - 1e-6 {
            out.push(window[1]);
        }
    }
    let end = point_at_length(points, end_len);
    if out
        .last()
        .is_none_or(|last| last.sub(end).length() > 1e-6)
    {
        out.push(end);
    }
    out
}

/// Cut a dart into an edge: two legs on the seam, apex toward the bust.
pub fn insert_dart(edge: &[Point2], mouth: Point2, apex: Point2, half_width: f64) -> Vec<Point2> {
    if edge.len() < 2 {
        return edge.to_vec();
    }
    let total = crate::geometry::polyline_length(edge);
    let (mouth_len, _) = closest_on_polyline(edge, mouth);
    let left = (mouth_len - half_width).max(0.0);
    let right = (mouth_len + half_width).min(total);

    let mut ring = slice_polyline(edge, 0.0, left);
    ring.push(apex);
    // The second dart leg does not share a point with the apex, so it must be
    // appended in full. `extend` would skip that leg as if the curves met.
    ring.extend(slice_polyline(edge, right, total));
    ring
}

/// Drop consecutive duplicates on a closed ring.
pub fn dedupe_closed(points: Vec<Point2>) -> Vec<Point2> {
    let mut out: Vec<Point2> = Vec::with_capacity(points.len());
    for point in points {
        if out
            .last()
            .is_some_and(|last| last.sub(point).length() < 1e-6)
        {
            continue;
        }
        out.push(point);
    }
    while out.len() > 1 {
        let first = out[0];
        let last = *out.last().unwrap();
        if first.sub(last).length() < 1e-6 {
            out.pop();
        } else {
            break;
        }
    }
    out
}
