; ==============================================================================
; Mini-Tool: Interactive SILKSCREEN_TOP Rectangle from 4 Clicks
; Command: silk_rect
; Clicks:  1) Left pad edge   2) Right pad edge
;          3) Assembly Top    4) Assembly Bottom
; Rules:   6 mil (0.1524 mm) width, 10 mil (0.254 mm) extra clearance
; ==============================================================================

axlCmdRegister("silk_rect" 'cmdDrawSilkRect ?cmdType 'interactive)

procedure( cmdDrawSilkRect()
    prog( (pLeft pRight pTop pBot x1 x2 y1 y2 gap lineW pts)

        gap   = 0.254   ; 10 mil clearance (mm)
        lineW = 0.1524  ; 6 mil line width (mm)

        ; 1. Click Left edge (outermost pad left)
        pLeft = axlEnterPoint(?prompts list("Click LEFT edge (outermost pad left):"))
        if( !pLeft then
            printf("[SILK_RECT] Cancelled at Left edge.\n")
            return(nil)
        )

        ; 2. Click Right edge (outermost pad right)
        pRight = axlEnterPoint(?prompts list("Click RIGHT edge (outermost pad right):"))
        if( !pRight then
            printf("[SILK_RECT] Cancelled at Right edge.\n")
            return(nil)
        )

        ; 3. Click Assembly Top edge
        pTop = axlEnterPoint(?prompts list("Click ASSEMBLY TOP edge:"))
        if( !pTop then
            printf("[SILK_RECT] Cancelled at Assembly Top.\n")
            return(nil)
        )

        ; 4. Click Assembly Bottom edge
        pBot = axlEnterPoint(?prompts list("Click ASSEMBLY BOTTOM edge:"))
        if( !pBot then
            printf("[SILK_RECT] Cancelled at Assembly Bottom.\n")
            return(nil)
        )

        ; Compute min/max safely (works even if clicked in reverse order)
        x1 = min(car(pLeft) car(pRight)) - gap
        x2 = max(car(pLeft) car(pRight)) + gap
        y1 = min(cadr(pTop) cadr(pBot))  - gap
        y2 = max(cadr(pTop) cadr(pBot))  + gap

        pts = list(
            list(x1 y1)
            list(x2 y1)
            list(x2 y2)
            list(x1 y2)
            list(x1 y1)
        )

        axlDBCreateLine(pts lineW "PACKAGE GEOMETRY/SILKSCREEN_TOP")

        printf("[SILK_RECT] Created SILKSCREEN_TOP rect: (%.2f, %.2f) to (%.2f, %.2f) | W=%.4f mm | Gap=%.3f mm\n"
            x1 y1 x2 y2 lineW gap)
        return(t)
    )
)