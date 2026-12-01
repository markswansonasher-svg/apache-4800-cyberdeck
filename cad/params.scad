// ===========================================================================
//  Apache 4800 cyberdeck v3 - shared parameters (all mm)
//  Every part file includes this through parts.scad.
//  Sizes come from the makers' published specs where they exist.
//  [MEASURE] = no published size; measure the real thing, change it here and
//  run build.cmd again to re-export every STL.
//
//  v3 (2026-12): no holes in the case (stays watertight). Cables leave over the
//  open rim through the organizer on the left wall. USB hub removed, Netgear
//  GS105 switch, 80 mm cooling fan, storage bins, power strip left open.
// ===========================================================================

// ---- printer limits --------------------------------------------------------
bed_max    = 175;      // max footprint X and Y
height_max = 150;

// ---- case: Harbor Freight Apache 4800 ---------------------------------------
case_in      = [454, 327];  // interior at the rim (listed)
tray         = [444, 312];  // [MEASURE] floor at the very bottom (the walls taper)
tray_r       = 20;          // [MEASURE] inside corner radius
base_depth   = 115;         // [MEASURE] floor to rim
lid_depth    = 44;          // [MEASURE]
seal_clear   = 10;          // keep this far below the rim: the lid's seal lip comes down here
height_limit = 100;         // nothing in the base taller than this above the floor (lid + monitor)

// ---- floor tiles (3 x 2) -----------------------------------------------------
tile_cols = 3;
tile_rows = 2;
tile_t    = 4;
tile_gap  = 0.4;                       // total gap between neighbouring tiles
tile_sz   = [tray[0] / tile_cols, tray[1] / tile_rows];   // 148 x 156
vent_sz     = 15;
vent_pitch  = 25;
vent_margin = 8;                       // keep vents this far from tile edges
chamfer     = 0.5;                     // bottom-edge chamfer (elephant foot)

// ---- tile joints (dovetail tabs printed on the tiles - no loose keys) -------
tab_neck  = 10;      // width where the tab leaves its tile
tab_head  = 16;      // width at the tip (wider = locks)
tab_len   = 10;      // how far it reaches into the next tile
tab_clear = 0.2;     // gap around the tab in the socket (per side); raise if too tight

// ---- Velcro straps ------------------------------------------------------------
strap_w      = 22;   // slot length (20 mm strap + room)
strap_slot_t = 3.5;  // slot width
strap_groove = 1.6;  // groove depth under a floor for the strap (leaves >= 2.4 mm of floor)

// ---- layout (top view; origin = front-left of tray, X right, Y to hinge) ----
// Front row: every device's ports face the front (you), with a cable channel
// in front of them so plugs fit. Middle: storage bins + cable room behind the
// PC. Back row along the hinge: power strip and the PC's power brick.
// [x0, y0, x1, y1]
front_gap   = 40;                      // plug room in front of the front row
switch_box  = [4,   front_gap, 104, front_gap + 106];
pi_box      = [112, front_gap, 184, front_gap + 104];
fan_box     = [192, front_gap + 8, 284, front_gap + 100];
bins_box    = [26,  front_gap + 112, 284, 222];
power_y     = 232;                     // back row starts here
strip_box   = [26,  power_y, 282, 308];   // left end kept free for the cable organizer
brick_box   = [288, power_y, 432, 308];   // brick may stick out of the open channel ends
org_box     = [0,   224, 22, 292];        // cable organizer: straight part of the left wall (clear of the corner)
wall_taper  = (case_in[0] - tray[0]) / 2 / base_depth;   // the walls lean out this much per mm of height

// ---- the PC: Minisforum UM870 Slim (names still say k12 so nothing else breaks) ----
k12      = [130, 126.5, 50.4];    // listed: 130 x 126.5 x 50.4
k12_pos  = [298, front_gap + 8];  // front-left corner on the tray (front ports face you)
plinth_margin = 8;
plinth_h      = 15;
plinth_rim    = 8;                // solid border: corner guides sit fully on it
hex_cell      = 10;               // across flats
hex_wall      = 2;
plinth_post_front_h = 20;         // above the honeycomb
plinth_post_rear_h  = 10;         // keep the rear exhaust clear
plinth_post_leg     = 15;
plinth_post_t       = 3;
k12_clear           = 1;
plinth_box = [k12_pos[0] - plinth_margin, k12_pos[1] - plinth_margin,
              k12_pos[0] + k12[0] + plinth_margin, k12_pos[1] + k12[1] + plinth_margin];
rear_air = [plinth_box[0], plinth_box[3], plinth_box[2], power_y - 2];   // cable room + exhaust, open from above

// ---- Raspberry Pi 5 in CanaKit case ------------------------------------------------
pi_case   = [65, 95, 30];         // [MEASURE] X = width, Y = length (USB/LAN end faces front). No published size.
pi_fit    = 1;
pi_floor  = 4;
pi_guide_h  = 12;

// ---- network switch: Netgear GS105 (v5) --------------------------------------------
switch_sz   = [94, 100, 27];      // listed: 94 x 100 x 27 (X = width, Y = depth; ports + power at one end)
switch_fit  = 1;
switch_floor  = 4;
switch_wall_h = 14;

// ---- cooling fan: 80 mm USB fan ------------------------------------------------------
fan_sz      = 80;                 // standard 80 x 80 x 25 frame
fan_t       = 25;
fan_hole_pitch = 71.5;            // standard 80 mm fan screw spacing
fan_hole_d  = 4.4;
fan_lift    = 22;                 // air gap under the fan (it pulls air from the sides)
fan_plate_t = 4;

// ---- storage bins (two, side by side) -------------------------------------------------
bin_h       = 55;
bin_wall    = 2;
bin_floor   = 2;

// ---- power bay --------------------------------------------------------------------------
brick  = [150, 65, 35];           // [MEASURE] PC brick, 120 W 19 V. Minisforum doesn't publish its size
power_floor  = 4;
power_wall_t = 3;
strip_wall_h = 18;                // low walls: any strip up to ~250 x 70 x 50 fits, held by Velcro straps
brick_wall_h = 25;
brick_rib_h  = 4;                 // air gap under the brick

// ---- cable organizer (left wall, inside, below the seal) -------------------------------
org_slots    = [9, 9, 7, 7, 7, 7]; // slot widths: 2 power cords, 4 thinner cables (Ethernet, USB...)
org_wall     = 2.6;               // teeth between the slots
org_nub      = 0.8;               // snap bumps at each slot's mouth (cables click in)
org_slot_d   = 16;                // slot depth
org_t        = 22;                // thickness away from the wall (X)

// ---- lid monitor clips (ViewSonic VA1655) ------------------------------------------------
monitor     = [359, 227];        // listed (359.3 x 227)
mon_thick   = 20;                // measured edge thicknesses (the datasheet lists 17 overall)
mon_thin    = 10;
thick_edge  = "bottom";          // "bottom" = hinge side when the lid is open
foam_t      = 1.5;               // foam on every face touching the monitor
clip_wall_t = 3;
clip_lip    = 3;                 // overlap onto the bezel only
clip_lip_t  = 2.5;
clip_buttress = 12;              // VHB foot width outside the wall
clip_leg    = 45;                // leg length along the monitor edge, from the corner
clip_port_leg = 20;              // shorter leg along the RIGHT edge (port zone)

// ---- print settings reference (set these in the slicer) ---------------------------------
// 0.4 nozzle, 0.2 layers, 4 walls, 25-30% gyroid
// holes already include +0.3 mm
$fn = 48;
