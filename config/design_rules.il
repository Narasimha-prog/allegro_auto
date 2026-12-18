; ==============================================================================
; Engineering Rules & IPC Standards (All dimensions in mm)
; ==============================================================================
defvar( g_Rule_PTH_RingOversize    0.60   ) ; Class B: Pad = Drill + 0.60 mm
defvar( g_Rule_DrillTolerance      0.08   ) ; +/- 0.08 mm drill tolerance
defvar( g_Rule_SolderMaskOversize  0.127  ) ; 5 mil (0.127 mm) total oversize
defvar( g_Rule_PasteMaskOffset     0.00   ) ; 1:1 paste mask relative to copper
defvar( g_Rule_SilkLineWidth       0.1524   ) ; 0.15 mm silkscreen line width
defvar( g_Rule_AssyLineWidth       0.127  ) ; 0.10 mm assembly line width
defvar( g_Rule_CourtyardMargin     0.25   ) ; IPC-7351B Nominal (Level B) excess

; ==============================================================================
; Silkscreen Adjustment Rules (Append to config/design_rules.il)
; ==============================================================================
defvar( g_Rule_SilkPadClearance   0.15  ) ; 0.15 mm minimum ink-to-mask clearance
defvar( g_Rule_SilkMinLineLength   0.25  ) ; Discard tiny clipped silk fragments < 0.25 mm
defvar( g_Rule_SilkRefDesTextBlock "3"   ) ; Standard text block ID for RefDes
defvar( g_Rule_SilkNormalizeAngle  t     ) ; Snap 180->0 and 270->90 for readability

; ==============================================================================
; Silkscreen Text Block Dimensions (All dimensions in mm)
; ==============================================================================
defvar( g_Rule_SilkRefDesTextBlock "3"   ) ; Target Text Block ID
defvar( g_Rule_SilkTextHeight      0.90  ) ; 0.90 mm character height
defvar( g_Rule_SilkTextWidth       0.72  ) ; 0.72 mm character width
defvar( g_Rule_SilkTextPhotoWidth  0.15  ) ; 0.15 mm stroke / photoplot width

; --- 2. IPC-7351 Default Tolerances & Rules (in mm) ---
defvar( g_IPC_DefaultDensity        "B"           ) ; "A" (Most), "B" (Nominal), "C" (Least)
defvar( g_IPC_FabTolMm              0.10          ) ; PCB fabrication tolerance (F)
defvar( g_IPC_PlacementTolMm        0.10          ) ; Component placement accuracy (P)
defvar( g_IPC_SolderMaskExpTotalMm  0.127         ) ; 5 mil total expansion (2.5 mil / 0.0635 mm per side)

