// ===========================================================================
//  Apache 4800 cyberdeck v3.1 - shared parameters (all mm)
//  Every part file includes this through parts.scad.
//  Sizes come from the makers' published specs where they exist.
//  [MEASURE] = no published size; measure the real thing, change it here and
//  run build.cmd again to re-export every STL.
//
//  v3   (2026-12): no holes in the case (stays watertight). Cables leave over
//       the open rim through the organizer on the left wall.
//  v3.1 (2026-12): print as little as possible. No floor tiles or full trays:
//       small corner guides and U-brackets stick straight to the case floor
//       with VHB tape, around the devices.
// ===========================================================================

// ---- printer limits --------------------------------------------------------
bed_max    = 175;      // max footprint X and Y
height_max = 150;

// ---- case: Harbor Freight Apache 4800 ---------------------------------------
case_in      = [454, 327];  // interior at the rim (listed)
tray         = [444, 312];  // floor at the very bottom (the walls taper)
tray_r       = 20;          // inside corner radius
base_depth   = 115;         // floor to rim
lid_depth    = 44;
seal_clear   = 10;          // keep this far below the rim: the lid's seal lip comes down here
wall_taper   = (case_in[0] - tray[0]) / 2 / base_depth;   // walls lean out this much per mm of height

// ---- devices (published sizes) ----------------------------------------------
k12       = [130, 126.5, 50.4];   // Minisforum UM870 Slim (names still say k12 so nothing else breaks)
switch_sz = [94, 100, 27];        // Netgear GS105 v5 (ports + power on one end)
pi_case   = [65, 95, 30];         // [MEASURE] Pi 5 in CanaKit case (no published size); USB/LAN end first
brick     = [150, 65, 35];        // [MEASURE] PC power brick, 120 W 19 V (no published size)
strip_w   = 70;                   // widest power strip the brackets take (any length)
fan_sz    = 80;                   // 80 x 80 x 25 USB fan
fan_t     = 25;
fan_hole_pitch = 71.5;            // standard 80 mm fan screw spacing
monitor   = [359, 227];           // ViewSonic VA1655 (359.3 x 227)
mon_thick = 20;                   // measured edge thicknesses (datasheet: 17 overall)
mon_thin  = 10;
thick_edge = "bottom";            // "bottom" = hinge side when the lid is open

// ---- layout (top view; origin = front-left of the floor, X right, Y to hinge) --
// Front row, ports facing you, with a plug channel in front. Middle: storage
// bins + cable room behind the PC. Back row: power strip and PC brick.
front_gap = 40;
switch_at = [7,   front_gap];                 // device front-left corners, on the floor
pi_at     = [116, front_gap];
fan_box   = [192, front_gap + 8, 284, front_gap + 100];
k12_pos   = [298, front_gap];
bins_box  = [26,  front_gap + 110, 284, 222];
brick_at  = [282, 238];
strip_at  = [40,  238];                       // where the render puts a typical strip
strip_demo = [200, 64, 40];
org_box   = [0,   224, 22, 292];              // cable organizer, left wall (clear of the corner)

// ---- corner guides (PC, switch, Pi: 4 each) ------------------------------------
guide_h     = 12;     // wall height
guide_leg   = 16;     // leg length along each device edge
guide_t     = 2.4;    // wall thickness
guide_pad   = 9;      // tape pad sticking out behind the walls
guide_base  = 1.6;    // pad thickness
guide_fit   = 0.5;    // gap between device and guide

// ---- U-brackets (PC brick: 2, power strip: 2) ----------------------------------
bracket_len  = 24;    // along the device
bracket_t    = 2.4;
bracket_base = 1.6;
bracket_pad  = 9;     // tape pads outside the walls
brick_bracket_h = 20;
strip_bracket_h = 20;

// ---- cooling fan stand ----------------------------------------------------------
fan_lift    = 22;     // air gap under the fan (it pulls air from the sides)
fan_plate_t = 2.4;

// ---- storage bins (two, side by side) --------------------------------------------
bin_h     = 45;
bin_wall  = 1.6;
bin_floor = 1.2;

// ---- cable organizer (left wall, inside, below the seal) -------------------------
org_slots  = [9, 9, 7, 7, 7, 7];  // slot widths: 2 power cords, 4 thinner cables
org_wall   = 2;
org_nub    = 0.8;                 // snap bumps at each slot's mouth (cables click in)
org_slot_d = 16;
org_t      = 20;                  // thickness away from the wall

// ---- lid monitor clips -------------------------------------------------------------
foam_t      = 1.5;               // foam on every face touching the monitor
clip_wall_t = 3;
clip_lip    = 3;                 // overlap onto the bezel only
clip_lip_t  = 2.5;
clip_buttress = 10;              // VHB foot width outside the wall
clip_leg    = 32;                // leg length along the monitor edge, from the corner
clip_port_leg = 20;              // shorter leg along the RIGHT edge (port zone)

// ---- print settings reference (set these in the slicer) ---------------------------
// 0.4 nozzle, 0.2 layers, 3 walls, 15% infill (gyroid or lines), no supports
chamfer = 0.4;                   // bottom-edge chamfer (elephant foot)
$fn = 40;
