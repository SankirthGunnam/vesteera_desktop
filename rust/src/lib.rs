//! Vesteera pattern-drafting core.
//!
//! Geometry kernel for the desktop pattern studio: seam-allowance offsetting,
//! panel construction, and 1:1 SVG/DXF/laser G-code export. It mirrors the
//! `api/pattern_gen` behaviour of the Vesteera server so desktop and mobile
//! exports stay interchangeable.

pub mod api;
pub mod drafting;
pub mod dxf;
pub mod gcode;
pub mod geometry;
pub mod layout;
pub mod panel;
pub mod svg;
pub mod table;

mod frb_generated;