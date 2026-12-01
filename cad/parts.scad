// ===========================================================================
//  Apache 4800 cyberdeck v3 - part modules
//  Each module builds one part at its own origin, in print orientation unless
//  noted. The small *.scad files next to this one call these to export STLs.
// ===========================================================================
include <params.scad>

// ---------------------------------------------------------------- helpers --
function bw(b) = b[2] - b[0];
function bd(b) = b[3] - b[1];

// 2D rounded rectangle with its corner at the origin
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

// Velcro strap path running along Y at x: two slots through a floor plus a
// shallow groove underneath so the strap lies flat against the tile.
module strap_y(x, y0, y1, floor_t) {
    for (y = [y0, y1])
        translate([x - strap_w / 2, y - strap_slot_t / 2, -1]) cube([strap_w, strap_slot_t, floor_t + 2]);
    hull() {
        translate([x - strap_w / 2 - strap_groove, y0 - strap_slot_t / 2, -1])
            cube([strap_w + 2 * strap_groove, y1 - y0 + strap_slot_t, 1]);
        translate([x - strap_w / 2, y0 - strap_slot_t / 2, strap_groove - 0.01])
            cube([strap_w, y1 - y0 + strap_slot_t, 0.01]);
    }
}
// Same, running along X at y (swap X and Y)
module strap_x(y, x0, x1, floor_t) {
    multmatrix([[0, 1, 0, 0], [1, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]) strap_y(y, x0, x1, floor_t);
}

// L-shaped corner guides around a w x d pocket whose corner is at (x, y)
module corner_guides(x, y, w, d, h, t = 3, L = 12) {
    for (ix = [0, 1]) for (iy = [0, 1]) {
        gx = ix == 0 ? x - t : x + w;
        gy = iy == 0 ? y - t : y + d;
        translate([ix == 0 ? gx : gx + t - L, gy, 0]) cube([L, t, h]);
        translate([gx, iy == 0 ? gy : gy + t - L, 0]) cube([t, L, h]);
    }
}

// ------------------------------------------------------------ floor tiles --
function tile_rect(c, r) = let(g = tile_gap / 2)
    [c * tile_sz[0] + (c > 0 ? g : 0),
     r * tile_sz[1] + (r > 0 ? g : 0),
     (c + 1) * tile_sz[0] - (c < tile_cols - 1 ? g : 0),
     (r + 1) * tile_sz[1] - (r < tile_rows - 1 ? g : 0)];

// [x, y, angle, owner col, owner row, socket col, socket row] of every tile joint.
// Angle 0 = joint on a vertical seam (tab points +X), 90 = horizontal seam (tab points +Y).
joints = concat(
    [for (k = [1 : tile_cols - 1]) for (r = [0 : tile_rows - 1]) for (f = [0.25, 0.75])
        [k * tile_sz[0], (r + f) * tile_sz[1], 0, k - 1, r, k, r]],
    [for (r = [1 : tile_rows - 1]) for (c = [0 : tile_cols - 1]) for (f = [0.25, 0.75])
        [(c + f) * tile_sz[0], r * tile_sz[1], 90, c, r - 1, c, r]]);

// Dovetail tab, starting 1 mm inside the owner tile and reaching into the neighbour
module tab2d(d = 0) {
    offset(delta = d) polygon([[-1, -tab_neck / 2], [0, -tab_neck / 2], [tab_len, -tab_head / 2],
                               [tab_len, tab_head / 2], [0, tab_neck / 2], [-1, tab_neck / 2]]);
}

// No vent holes under parts that need a solid floor (glue/straps). The fan
// keeps its vents: it pulls air up through them.
vent_keepouts = [switch_box, pi_box, bins_box, strip_box, brick_box, plinth_box, org_box];

function box_hit(p, b, m) = let(h = vent_sz / 2)
    p[0] + h > b[0] - m && p[0] - h < b[2] + m && p[1] + h > b[1] - m && p[1] - h < b[3] + m;

function vent_ok(p) = let(
        c = floor(p[0] / tile_sz[0]), r = floor(p[1] / tile_sz[1]),
        lx = p[0] - c * tile_sz[0], ly = p[1] - r * tile_sz[1], h = vent_sz / 2)
    lx - h >= vent_margin && lx + h <= tile_sz[0] - vent_margin &&
    ly - h >= vent_margin && ly + h <= tile_sz[1] - vent_margin &&
    len([for (b = vent_keepouts) if (box_hit(p, b, 3)) 1]) == 0 &&
    len([for (k = joints) if (abs(p[0] - k[0]) < tab_head / 2 + tab_len + h + 4 &&
                              abs(p[1] - k[1]) < tab_head / 2 + tab_len + h + 4) 1]) == 0;

vents = [for (i = [0 : floor(tray[0] / vent_pitch)]) for (j = [0 : floor(tray[1] / vent_pitch)])
            let(p = [vent_pitch / 2 + i * vent_pitch, vent_pitch / 2 + j * vent_pitch]) if (vent_ok(p)) p];

// Tile in tray coordinates (used by the assembly). Includes its dovetail tabs and,
// on the front-left tile, the switch holder.
module floor_tile_placed(c, r) {
    t = tile_rect(c, r);
    has_switch = switch_box[0] >= t[0] && switch_box[2] <= t[2] && switch_box[1] >= t[1] && switch_box[3] <= t[3];
    difference() {
        union() {
            cext(tile_t) difference() {
                union() {
                    intersection() {
                        rrect(tray, tray_r);
                        translate([t[0], t[1]]) square([t[2] - t[0], t[3] - t[1]]);
                    }
                    for (k = joints) if (k[3] == c && k[4] == r) translate([k[0], k[1]]) rotate(k[2]) tab2d();
                }
                for (k = joints) if (k[5] == c && k[6] == r) translate([k[0], k[1]]) rotate(k[2]) tab2d(tab_clear);
                for (p = vents) translate([p[0] - vent_sz / 2, p[1] - vent_sz / 2]) rrect([vent_sz, vent_sz], 2);
            }
            if (has_switch) translate([switch_box[0], switch_box[1], 0]) switch_holder_body(tile_t);
        }
        if (has_switch) translate([switch_box[0], switch_box[1], 0]) switch_strap_cuts(tile_t);
    }
}
// Tile moved to the origin for printing
module floor_tile(c, r) {
    t = tile_rect(c, r);
    translate([-t[0], -t[1], 0]) floor_tile_placed(c, r);
}

// ---------------------------------------------------------- PC plinth --
// Honeycomb deck lifts the PC so its bottom intake breathes; corner guides keep
// it in place. The front stays open, so the front ports face you.
module honeycomb2d(size) {
    p = hex_cell + hex_wall;
    dy = p * sqrt(3) / 2;
    for (j = [-1 : ceil(size[1] / dy) + 1]) for (i = [-1 : ceil(size[0] / p) + 1])
        translate([i * p + (j % 2) * p / 2, j * dy]) rotate(30) circle(d = hex_cell / cos(30), $fn = 6);
}

module k12_plinth() {
    W = bw(plinth_box); D = bd(plinth_box); m = plinth_margin;
    tun_w = 10; tun_h = 10;                     // air tunnels: flat sides + 60 deg pointed roof
    strap_ys = [m + k12[1] * 0.25, m + k12[1] * 0.75];
    air_ys = [for (y = [m + 4 : 15 : D - m - 4])
                 if (min([for (s = strap_ys) abs(y - s)]) > strap_w / 2 + tun_w / 2 + 2) y];
    t = plinth_post_t; L = plinth_post_leg; c = k12_clear;
    difference() {
        union() {
            cext(plinth_h) difference() {
                rrect([W, D], 4);
                intersection() {
                    translate([plinth_rim, plinth_rim]) square([W - 2 * plinth_rim, D - 2 * plinth_rim]);
                    translate([0.37, 0.23]) honeycomb2d([W, D]);
                }
            }
            // L-shaped corner guides. Front ones taller (they sit beside the front ports,
            // not over them); rear ones low so the rear ports and exhaust stay clear.
            for (ix = [0, 1]) for (iy = [0, 1]) {
                h = iy == 0 ? plinth_post_front_h : plinth_post_rear_h;
                x = ix == 0 ? m - c - t : m + k12[0] + c;
                y = iy == 0 ? m - c - t : m + k12[1] + c;
                translate([0, 0, plinth_h - 0.5]) {
                    translate([ix == 0 ? x : x + t - L, y, 0]) cube([L, t, h + 0.5]);
                    translate([x, iy == 0 ? y : y + t - L, 0]) cube([t, L, h + 0.5]);
                }
            }
        }
        // side windows: tunnels along X so air reaches the bottom intake
        for (y = air_ys) translate([-1, y, 0]) rotate([90, 0, 90]) linear_extrude(W + 2)
            polygon([[-tun_w / 2, -1], [tun_w / 2, -1], [tun_w / 2, tun_h - tun_w / 2 * tan(60)], [0, tun_h],
                     [-tun_w / 2, tun_h - tun_w / 2 * tan(60)]]);
        // two strap tunnels along X (strap goes under the plinth and over the PC)
        for (y = strap_ys) translate([-1, y - strap_w / 2, -1]) cube([W + 2, strap_w, 4]);
    }
}

// ---------------------------------------------------------- Pi cradle --
// Pi 5 in its CanaKit case, USB/Ethernet end toward the front. Only corner guides,
// so the power/HDMI side and the case's vents stay open.
module pi_cradle() {
    W = bw(pi_box); D = bd(pi_box);
    pk = [pi_case[0] + pi_fit, pi_case[1] + pi_fit];
    px = (W - pk[0]) / 2; py = (D - pk[1]) / 2;
    difference() {
        union() {
            cext(pi_floor) rrect([W, D], 3);
            translate([0, 0, pi_floor - 0.01]) corner_guides(px, py, pk[0], pk[1], pi_guide_h);
        }
        // two strap positions across the Pi - use whichever misses its fan
        for (y = [D * 0.3, D * 0.7]) strap_x(y, px - 3 - strap_slot_t / 2 - 1.2, px + pk[0] + 3 + strap_slot_t / 2 + 1.2, pi_floor);
    }
}

// ---------------------------------------------------------- switch holder --
// Netgear GS105. Printed as part of floor tile c0_r0 (the tile is its floor).
// Its ports and power jack are on one end: that end faces the front and is open.
module switch_holder_body(fl = switch_floor) {
    W = bw(switch_box); D = bd(switch_box);
    pk = [switch_sz[0] + switch_fit, switch_sz[1] + switch_fit];
    ox = (W - pk[0]) / 2; oy = (D - pk[1]) / 2;
    H = fl + switch_wall_h;
    difference() {
        cext(H) rrect([W, D], 2);
        translate([ox, oy, fl]) cube([pk[0], pk[1], H]);
        translate([ox, -1, fl]) cube([pk[0], oy + 2, H]);              // front: open for the ports
        translate([-1, D * 0.3, fl + 4]) cube([W + 2, D * 0.4, H]);    // side windows: its vents
    }
}
module switch_strap_cuts(fl = switch_floor) {
    W = bw(switch_box); D = bd(switch_box);
    ox = (W - switch_sz[0] - switch_fit) / 2;
    for (y = [D * 0.22, D * 0.78]) strap_x(y, ox + 2.5, W - ox - 2.5, fl);
}
module switch_holder() { difference() { switch_holder_body(); switch_strap_cuts(); } }

// ---------------------------------------------------------- cooling fan stand --
// 80 mm USB fan lying flat, blowing UP out of the open case. It stands on four
// posts so it pulls air from the sides (the PC's side vents) and from the tile vents.
// The fan drops into corner cups; two of the cups take a fan screw if you want.
module fan_stand() {
    W = bw(fan_box); D = bd(fan_box);
    o = [(W - fan_sz) / 2, (D - fan_sz) / 2];
    post = 10; cup_h = 8; t = 2.4; f = 0.6;      // f = fit gap around the fan
    hp = (fan_sz - fan_hole_pitch) / 2;          // screw hole inset from the fan's edge
    difference() {
        union() {
            // open frame floor: a ring, so air comes up through the tile vents
            cext(fan_plate_t) difference() {
                rrect([W, D], 4);
                translate([W / 2, D / 2]) circle(d = fan_sz - 6);
            }
            for (ix = [0, 1]) for (iy = [0, 1]) {
                cx = o[0] + (ix == 0 ? hp : fan_sz - hp);
                cy = o[1] + (iy == 0 ? hp : fan_sz - hp);
                // post under each fan screw hole
                translate([cx - post / 2, cy - post / 2, 0]) cube([post, post, fan_plate_t + fan_lift]);
                // L-shaped cup around the fan's corner: a pad under it + two short walls
                L = 16;
                x0 = ix == 0 ? o[0] - f - t : o[0] + fan_sz + f + t - L;
                y0 = iy == 0 ? o[1] - f - t : o[1] + fan_sz + f + t - L;
                translate([0, 0, fan_plate_t + fan_lift - 2]) {
                    translate([ix == 0 ? o[0] - f - t : o[0] + fan_sz - L + f + t, y0, 0]) cube([L, L, 2]);
                    translate([ix == 0 ? o[0] - f - t : o[0] + fan_sz + f, y0, 0]) cube([t, L, cup_h + 2]);
                    translate([x0, iy == 0 ? o[1] - f - t : o[1] + fan_sz + f, 0]) cube([L, t, cup_h + 2]);
                }
            }
        }
        // screw pilot holes (optional fan screws go down into the posts)
        for (ix = [0, 1]) for (iy = [0, 1])
            translate([o[0] + (ix == 0 ? hp : fan_sz - hp), o[1] + (iy == 0 ? hp : fan_sz - hp), fan_plate_t + 4])
                cylinder(d = 3.4, h = fan_lift + 1);
    }
}

// ---------------------------------------------------------- storage bins --
// Two open bins side by side for cables, adapters, an SSD. Finger notch at the front.
bin_w = (bw(bins_box) - 2) / 2;          // 2 mm gap between the bins
module storage_bin() {
    D = bd(bins_box);
    difference() {
        cext(bin_h) rrect([bin_w, D], 6);
        translate([bin_wall, bin_wall, bin_floor]) linear_extrude(bin_h) rrect([bin_w - 2 * bin_wall, D - 2 * bin_wall], 4.5);
        // finger notch in the front wall
        translate([bin_w / 2, -1, bin_h]) rotate([-90, 0, 0]) cylinder(d = 34, h = bin_wall + 2);
    }
}

// ---------------------------------------------------------- power bay --
// Power strip bay: two halves that butt together (the bay is longer than the bed).
// Low walls + two Velcro straps hold whatever strip you choose. Notches in the
// outer ends let the cords out.
strip_half = bw(strip_box) / 2;
module strip_bay_half() {
    D = bd(strip_box); t = power_wall_t; f = power_floor;
    difference() {
        union() {
            cext(f) square([strip_half, D]);
            for (y = [0, D - t]) translate([0, y, f - 0.01]) cube([strip_half, t, strip_wall_h]);
            translate([0, 0, f - 0.01]) cube([t, D, strip_wall_h]);       // outer end wall
        }
        translate([-1, D / 2 - 10, f + 4]) cube([t + 2, 20, strip_wall_h]);   // cord notch in the end wall
        strap_y(strip_half * 0.5, t + 2.5, D - t - 2.5, f);
    }
}

// PC brick cradle: U-channel open at both ends (air + cables), ribs underneath
// for an air gap, two straps.
module brick_cradle() {
    W = bw(brick_box); D = bd(brick_box); t = power_wall_t; f = power_floor;
    bi = D - 2 * t;
    difference() {
        union() {
            cext(f) square([W, D]);
            for (y = [0, D - t]) translate([0, y, f - 0.01]) cube([W, t, brick_wall_h]);
            for (i = [1 : 4]) translate([0, t + i * bi / 5 - 1, f - 0.01]) cube([W, 2, brick_rib_h]);
        }
        for (x = [W * 0.25, W * 0.75]) strap_y(x, t + 2.5, D - t - 2.5, f);
    }
}

// ---------------------------------------------------------- cable organizer --
// Stands on the floor against the inside of the LEFT wall, near the back. Its top
// stays below the lid's seal, so the case still closes watertight with it in.
// While the case is open, cables click into the slots and go over the rim.
// Back face leans with the wall; stick it to the wall with VHB tape.
// Built standing (X = away from the wall, Y = along the wall, Z = up).
org_h = base_depth - seal_clear - tile_t;
org_len = bd(org_box);
function sum_first(v, n) = n <= 0 ? 0 : v[n - 1] + sum_first(v, n - 1);
org_tooth = (org_len - sum_first(org_slots, len(org_slots))) / (len(org_slots) + 1);
function slot_y(i) = org_tooth * (i + 1) + sum_first(org_slots, i);
module cable_organizer_standing() {
    lean = org_h * wall_taper;
    assert(org_tooth >= 2, "cable organizer: slots don't fit along org_box");
    difference() {
        // body: back face follows the wall's lean
        rotate([90, 0, 0]) translate([0, 0, -org_len]) linear_extrude(org_len)
            polygon([[0, 0], [org_t, 0], [org_t, org_h], [-lean, org_h], [-lean, org_h - 2]]);
        // hollow it out from below (lighter, prints faster): leave 3 mm walls and a solid top
        translate([org_wall, org_wall, -1]) cube([org_t - 2 * org_wall - 0, org_len - 2 * org_wall, org_h - org_slot_d - 6]);
        // cable slots across the top, running from the inside face to the wall face
        for (i = [0 : len(org_slots) - 1]) {
            w = org_slots[i]; y = slot_y(i);
            translate([-lean - 1, y, org_h - org_slot_d + w / 2]) cube([org_t + lean + 2, w, org_slot_d]);
            translate([-lean - 1, y + w / 2, org_h - org_slot_d + w / 2]) rotate([0, 90, 0]) cylinder(d = w, h = org_t + lean + 2);
        }
    }
    // snap bumps at each slot's mouth
    for (i = [0 : len(org_slots) - 1]) {
        w = org_slots[i]; y = slot_y(i);
        for (s = [0, 1]) translate([-lean * 0.9, s == 0 ? y : y + w - org_nub, org_h - 4])
            cube([org_t + lean * 0.9, org_nub, 2]);
    }
}
// Print it lying on its side (one long face down): no supports, strong slot teeth.
module cable_organizer() { translate([0, 0, org_len]) rotate([-90, 0, 0]) cable_organizer_standing(); }

// ---------------------------------------------------------- fit check --
// Thin corner gauge with the tray's outline. Put it in each corner of the empty
// case: if its outer edge sits against both walls with no gap, the floor tiles fit.
// If not, measure and change tray / tray_r in params.scad before printing the tiles.
module corner_gauge() {
    a = 70; band = 10; t = 1.6;
    difference() {
        cext(t) intersection() { rrect(tray, tray_r); square([a, a]); }
        translate([band, band, -1]) cube([a, a, t + 2]);
    }
    translate([band + 4, band + 4, t - 0.01]) linear_extrude(0.6)
        text(str("R", tray_r), size = 5, font = "Liberation Sans:style=Bold");
}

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
    // along the bottom edge (X)
    translate([o, o, 0]) cube([lx - o, t, H]);
    translate([o, o, zl]) cube([lx - o, t + g + clip_lip, clip_lip_t]);
    hull() {
        translate([o - b, o - 0.01, 0]) cube([lx - o + b, 0.01, H]);
        translate([o - b, o - b, 0]) cube([lx - o + b, 0.01, max(H - b, 2)]);
    }
    // along the side edge (Y)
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

// =================================================== combined print plates ==
// Both storage bins on one bed
module bins_plate() {
    storage_bin();
    translate([0, bd(bins_box) + 6, 0]) storage_bin();
}

// Both power-strip bay halves on one bed (second one turned around)
module strip_bay_plate() {
    strip_bay_half();
    translate([strip_half, 2 * bd(strip_box) + 6, 0]) rotate(180) strip_bay_half();
}

// All four lid clips on one bed (each clip's corner placed at a grid cell)
module lid_clips_plate() {
    o = clip_buttress + foam_t + clip_wall_t;
    p = o + clip_leg + 5;                      // cell pitch = clip size + 5 mm
    translate([o, clip_leg, 0])               lid_clip("BL");
    translate([o + p, o, 0])                  lid_clip("TL");
    translate([clip_leg, p + clip_port_leg, 0]) lid_clip("BR");
    translate([clip_leg + p, p + o, 0])         lid_clip("TR");
}
