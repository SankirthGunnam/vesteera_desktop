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
