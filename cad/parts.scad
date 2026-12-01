// ===========================================================================
//  Apache 4800 cyberdeck v3.1 - part modules
//  Built to print fast: small parts that stick to the case floor with VHB tape.
//  Each module builds one part at its own origin, in print orientation unless
//  noted. The small *.scad files next to this one call these to export STLs.
// ===========================================================================
include <params.scad>

// ---------------------------------------------------------------- helpers --
function bw(b) = b[2] - b[0];
function bd(b) = b[3] - b[1];

module rrect(s, r = 0) {
    rr = min(r, s[0] / 2 - 0.01, s[1] / 2 - 0.01);
    if (rr <= 0) square(s);
    else translate([rr, rr]) offset(r = rr) square([s[0] - 2 * rr, s[1] - 2 * rr]);
}

// Extrude a 2D shape with a small step at the bottom edge (stops elephant foot)
module cext(h, c = chamfer) {
    linear_extrude(c) offset(delta = -c) children();
    translate([0, 0, c]) linear_extrude(h - c) children();
}

// ---------------------------------------------------------- corner guide --
// One L-shaped corner guide. The device's corner sits at the origin, the device
// covers x > 0, y > 0. Walls hug the device; the pad behind them takes VHB tape.
// The same part fits all four corners: just turn it.
module corner_guide() {
    f = guide_fit; t = guide_t; L = guide_leg; p = guide_pad;
    o = -(f + t);
    cext(guide_base) polygon([[o - p, o - p], [L, o - p], [L, o], [o, o], [o, L], [o - p, L]]);
    // walls with a sloped top (no sharp corner to catch cables)
    for (s = [0, 1]) {
        linear_extrude(guide_base + guide_h)
            translate([o, o]) square(s == 0 ? [L - o, t] : [t, L - o]);
    }
}
// print position: corner guide moved so its pad corner sits at the origin
module corner_guide_print() { d = guide_fit + guide_t + guide_pad; translate([d, d, 0]) corner_guide(); }
corner_guide_size = guide_leg + guide_fit + guide_t + guide_pad;

// Placed corner guides around a device of size s with its front-left corner at p
module guides_around(p, s) {
    for (ix = [0, 1]) for (iy = [0, 1])
        translate([p[0] + ix * s[0], p[1] + iy * s[1], 0])
            mirror([ix, 0, 0]) mirror([0, iy, 0]) corner_guide();
}

// ---------------------------------------------------------- U-bracket --
// Cradle for one end of a long device (PC brick, power strip). Two per device.
// Open top and open ends; pads outside the walls take VHB tape.
// Built with the inside running along X, centred on y = 0.
module u_bracket(inner_w, h) {
    t = bracket_t; L = bracket_len; p = bracket_pad; w = inner_w;
    difference() {
        union() {
            translate([0, -w / 2 - t - p, 0]) cext(bracket_base) square([L, w + 2 * (t + p)]);
            for (s = [-1, 1]) translate([0, s > 0 ? w / 2 : -w / 2 - t, 0]) cube([L, t, bracket_base + h]);
        }
        // finger slot in each wall so the device lifts out easily
        for (s = [-1, 1]) translate([L / 2 - 5, s > 0 ? w / 2 - 1 : -w / 2 - t - 1, bracket_base + h - 8])
            cube([10, t + 2, 9]);
    }
}
brick_inner = brick[1] + 1;
strip_inner = strip_w + 1;

// ---------------------------------------------------------- cooling fan stand --
// 80 mm USB fan lying flat, blowing UP out of the open case. It stands on four
// posts, so it pulls air from the sides (the PC's side vents). The fan drops
// into corner cups; optional fan screws go down into the posts.
module fan_stand() {
    W = bw(fan_box); D = bd(fan_box);
    o = [(W - fan_sz) / 2, (D - fan_sz) / 2];
    post = 9; cup_h = 6; t = 2; f = 0.6; L = 14;
    hp = (fan_sz - fan_hole_pitch) / 2;
    difference() {
        union() {
            // open frame: a thin ring joining the four posts
            cext(fan_plate_t) difference() {
                rrect([W, D], 4);
                translate([W / 2, D / 2]) circle(d = fan_sz - 8);
            }
            for (ix = [0, 1]) for (iy = [0, 1]) {
                cx = o[0] + (ix == 0 ? hp : fan_sz - hp);
                cy = o[1] + (iy == 0 ? hp : fan_sz - hp);
                translate([cx - post / 2, cy - post / 2, 0]) cube([post, post, fan_plate_t + fan_lift]);
                x0 = ix == 0 ? o[0] - f - t : o[0] + fan_sz + f + t - L;
                y0 = iy == 0 ? o[1] - f - t : o[1] + fan_sz + f + t - L;
                translate([0, 0, fan_plate_t + fan_lift - 2]) {
                    translate([x0, y0, 0]) cube([L, L, 2]);
                    translate([ix == 0 ? o[0] - f - t : o[0] + fan_sz + f, y0, 0]) cube([t, L, cup_h + 2]);
                    translate([x0, iy == 0 ? o[1] - f - t : o[1] + fan_sz + f, 0]) cube([L, t, cup_h + 2]);
                }
            }
        }
        for (ix = [0, 1]) for (iy = [0, 1])
            translate([o[0] + (ix == 0 ? hp : fan_sz - hp), o[1] + (iy == 0 ? hp : fan_sz - hp), fan_plate_t + 4])
                cylinder(d = 3.4, h = fan_lift + 1);
    }
}

// ---------------------------------------------------------- storage bins --
bin_w = (bw(bins_box) - 2) / 2;          // 2 mm gap between the bins
module storage_bin() {
    D = bd(bins_box);
    difference() {
        cext(bin_h) rrect([bin_w, D], 6);
        translate([bin_wall, bin_wall, bin_floor]) linear_extrude(bin_h) rrect([bin_w - 2 * bin_wall, D - 2 * bin_wall], 6 - bin_wall);
        translate([bin_w / 2, -1, bin_h]) rotate([-90, 0, 0]) cylinder(d = 34, h = bin_wall + 2);   // finger notch, front
    }
}

// ---------------------------------------------------------- cable organizer --
// Stands on the floor against the inside of the LEFT wall, near the back. Its top
// stays below the lid's seal, so the case still closes watertight with it in.
// While the case is open, cables click into the slots and go over the rim.
// Back face leans with the wall; stick it to the wall with VHB tape.
// Built standing (X = away from the wall, Y = along the wall, Z = up).
org_h = base_depth - seal_clear;
org_len = bd(org_box);
function sum_first(v, n) = n <= 0 ? 0 : v[n - 1] + sum_first(v, n - 1);
org_tooth = (org_len - sum_first(org_slots, len(org_slots))) / (len(org_slots) + 1);
function slot_y(i) = org_tooth * (i + 1) + sum_first(org_slots, i);

module cable_organizer_standing() {
    lean = org_h * wall_taper;
    assert(org_tooth >= 2, "cable organizer: slots don't fit along org_box");
    difference() {
        rotate([90, 0, 0]) translate([0, 0, -org_len]) linear_extrude(org_len)
            polygon([[0, 0], [org_t, 0], [org_t, org_h], [-lean, org_h], [-lean, org_h - 2]]);
        // hollow from below: thin walls, solid top where the slots are
        translate([org_wall, org_wall, -1]) cube([org_t - 2 * org_wall, org_len - 2 * org_wall, org_h - org_slot_d - 5]);
        for (i = [0 : len(org_slots) - 1]) {
            w = org_slots[i]; y = slot_y(i);
            translate([-lean - 1, y, org_h - org_slot_d + w / 2]) cube([org_t + lean + 2, w, org_slot_d]);
            translate([-lean - 1, y + w / 2, org_h - org_slot_d + w / 2]) rotate([0, 90, 0]) cylinder(d = w, h = org_t + lean + 2);
        }
    }
    for (i = [0 : len(org_slots) - 1]) {
        w = org_slots[i]; y = slot_y(i);
        for (s = [0, 1]) translate([-lean * 0.9, s == 0 ? y : y + w - org_nub, org_h - 4])
            cube([org_t + lean * 0.9, org_nub, 2]);
    }
}
// Print it lying on its side (one long face down): no supports, strong slot teeth.
module cable_organizer() { translate([0, 0, org_len]) rotate([-90, 0, 0]) cable_organizer_standing(); }

// ---------------------------------------------------------- lid monitor clips --
// Built for the monitor's BOTTOM-LEFT corner at the origin (monitor at x>0, y>0),
// standing on the lid. lid_clip() mirrors it for the other corners and flips it
// upside-down for printing (lip on the bed, 45 deg buttress = no supports).
function clip_h(thick) = foam_t + (thick ? mon_thick : mon_thin) + foam_t + clip_lip_t;

module clip_body(thick, side_leg) {
    zl = clip_h(thick) - clip_lip_t;
    H = clip_h(thick);
    g = foam_t; t = clip_wall_t; b = clip_buttress;
    o = -(g + t);
    lx = clip_leg; ly = side_leg;
    translate([o, o, 0]) cube([lx - o, t, H]);
    translate([o, o, zl]) cube([lx - o, t + g + clip_lip, clip_lip_t]);
    hull() {
        translate([o - b, o - 0.01, 0]) cube([lx - o + b, 0.01, H]);
        translate([o - b, o - b, 0]) cube([lx - o + b, 0.01, max(H - b, 2)]);
    }
    translate([o, o, 0]) cube([t, ly - o, H]);
    translate([o, o, zl]) cube([t + g + clip_lip, ly - o, clip_lip_t]);
    hull() {
        translate([o - 0.01, o - b, 0]) cube([0.01, ly - o + b, H]);
        translate([o - b, o - b, 0]) cube([0.01, ly - o + b, max(H - b, 2)]);
    }
}

// corner: "BL", "BR", "TL", "TR" as you look at the open lid (B = hinge side)
module lid_clip_placed(corner) {
    bottom = corner[0] == "B";
    right = corner[1] == "R";
    thick = (thick_edge == "bottom") == bottom;
    side_leg = right ? clip_port_leg : clip_leg;
    mirror([right ? 1 : 0, 0, 0]) mirror([0, bottom ? 0 : 1, 0]) clip_body(thick, side_leg);
}
module lid_clip(corner) {
    bottom = corner[0] == "B";
    thick = (thick_edge == "bottom") == bottom;
    translate([0, 0, clip_h(thick)]) rotate([180, 0, 0]) lid_clip_placed(corner);
}

// =================================================== print plates ==
// 12 corner guides: 4 for the PC, 4 for the switch, 4 for the Pi
module guides_plate() {
    p = corner_guide_size + 4;
    for (i = [0 : 11]) translate([(i % 4) * p, floor(i / 4) * p, 0]) corner_guide_print();
}

// 4 U-brackets: 2 for the PC brick, 2 for the power strip
module brackets_plate() {
    ys = strip_inner / 2 + bracket_t + bracket_pad;      // all four in one row, centred on the widest
    for (i = [0 : 3]) translate([i * (bracket_len + 6), ys, 0])
        if (i < 2) u_bracket(brick_inner, brick_bracket_h); else u_bracket(strip_inner, strip_bracket_h);
}

module bins_plate() {
    storage_bin();
    translate([0, bd(bins_box) + 6, 0]) storage_bin();
}

module lid_clips_plate() {
    o = clip_buttress + foam_t + clip_wall_t;
    p = o + clip_leg + 5;
    translate([o, clip_leg, 0])               lid_clip("BL");
    translate([o + p, o, 0])                  lid_clip("TL");
    translate([clip_leg, p + clip_port_leg, 0]) lid_clip("BR");
    translate([clip_leg + p, p + o, 0])         lid_clip("TR");
}
