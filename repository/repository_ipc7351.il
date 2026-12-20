; Returns: list(jt jh js courtyard rtMode rhMode rsMode swapZT_GH)
procedure( repoGetIpc7351Goals(pkgType density pitchMm sMin aMax leadTolT1)
    prog( (dIdx jt jh js cyc rt rh rs swapZT_GH)
        dIdx = cond(
            (upperCase(density) == "C" 0)
            (upperCase(density) == "B" 1)
            (upperCase(density) == "A" 2)
            (t                         1)
        )
        swapZT_GH = nil

        cond(
            ; Table 3-2: Gull-Wing (> 0.625 mm pitch)
            (pkgType == "GULLWING" && pitchMm > 0.625
                jt  = nth(dIdx list(0.15 0.35 0.55))
                jh  = nth(dIdx list(0.25 0.35 0.45))
                js  = nth(dIdx list(0.01 0.03 0.05))
                cyc = nth(dIdx list(0.10 0.25 0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "STEP05"
                if( sMin && aMax && sMin <= aMax && (!leadTolT1 || leadTolT1 <= 0.5) then
                    jh = nth(dIdx list(0.05 0.15 0.25))
                )
            )
            ; Table 3-3: Gull-Wing (<= 0.625 mm pitch)
            (pkgType == "GULLWING" && pitchMm <= 0.625
                jt  = nth(dIdx list(0.15  0.35  0.55))
                jh  = nth(dIdx list(0.25  0.35  0.45))
                js  = nth(dIdx list(-0.04 -0.02 0.01))
                cyc = nth(dIdx list(0.10  0.25  0.50))
                rt  = "EVEN2" rh = "DEC1" rs = "STEP05"
                if( sMin && aMax && sMin <= aMax && (!leadTolT1 || leadTolT1 <= 0.5) then
                    jh = nth(dIdx list(0.05 0.15 0.25))
                )
            )
            ; Table 3-4: J-Leads (JH -> Z, JT -> G)
            (pkgType == "JLEAD"
                jh  = nth(dIdx list( 0.15  0.35  0.55))
                jt  = nth(dIdx list(-0.30 -0.20 -0.10))
                js  = nth(dIdx list( 0.01  0.03  0.05))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "STEP05"
                swapZT_GH = t
            )
            ; Table 3-5: Chip >= 1608 (0603)
            (pkgType == "CHIP_GE_0603"
                jt  = nth(dIdx list( 0.15  0.35  0.55))
                jh  = nth(dIdx list(-0.05 -0.05 -0.05))
                js  = nth(dIdx list(-0.05  0.00  0.05))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "DEC1"
            )
            ; Table 3-6: Chip < 1608 (0603)
            (pkgType == "CHIP_LT_0603"
                jt  = nth(dIdx list( 0.00  0.10  0.20))
                jh  = nth(dIdx list(-0.05 -0.05 -0.05))
                js  = nth(dIdx list( 0.00  0.00  0.05))
                cyc = nth(dIdx list( 0.10  0.15  0.20))
                rt  = "STEP05" rh = "STEP05" rs = "STEP05"
            )
            ; Table 3-7: MELF
            (pkgType == "MELF"
                jt  = nth(dIdx list(0.20 0.40 0.60))
                jh  = nth(dIdx list(0.02 0.10 0.20))
                js  = nth(dIdx list(0.01 0.05 0.10))
                cyc = nth(dIdx list(0.10 0.25 0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "DEC1"
            )
            ; Table 3-8: Bottom-Only
            (pkgType == "BOTTOM_ONLY"
                jt  = nth(dIdx list(0.15 0.35 0.55))
                jh  = nth(dIdx list(0.25 0.35 0.45))
                js  = nth(dIdx list(0.01 0.03 0.08))
                cyc = nth(dIdx list(0.10 0.25 0.50))
                rt  = "EVEN2" rh = "DEC1" rs = "STEP05"
            )
            ; Table 3-9: LCC Castellated (JH -> Z, JT -> G)
            (pkgType == "LCC_CASTELLATED"
                jh  = nth(dIdx list( 0.45  0.55  0.65))
                jt  = nth(dIdx list( 0.05  0.15  0.25))
                js  = nth(dIdx list(-0.15 -0.05  0.05))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "STEP05"
                swapZT_GH = t
            )
            ; Table 3-10: Butt Joints
            (pkgType == "BUTT"
                jt  = nth(dIdx list(0.60 0.80 1.00))
                jh  = nth(dIdx list(0.60 0.80 1.00))
                js  = nth(dIdx list(0.10 0.20 0.30))
                cyc = nth(dIdx list(0.20 0.80 1.50))
                rt  = "EVEN2" rh = "DEC1" rs = "STEP05"
            )
            ; Table 3-11: Inward Flat Ribbon L (JH -> Z, JT -> G)
            (pkgType == "INWARD_L"
                jh  = nth(dIdx list( 0.20  0.50  0.80))
                jt  = nth(dIdx list( 0.07  0.15  0.25))
                js  = nth(dIdx list(-0.10 -0.05  0.01))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "EVEN2" rh = "EVEN2" rs = "DEC1"
                swapZT_GH = t
            )
            ; Table 3-12: Flat Lug Leads
            (pkgType == "FLAT_LUG"
                jt  = nth(dIdx list( 0.15 0.35 0.55))
                jh  = nth(dIdx list( 0.25 0.35 0.45))
                js  = nth(dIdx list(-0.04 0.01 0.05))
                cyc = nth(dIdx list( 0.10 0.25 0.50))
                rt  = "EVEN2" rh = "DEC1" rs = "STEP05"
            )
            ; Table 3-13: Flat, No Lead (QFN/DFN)
            (pkgType == "FLAT_NO_LEAD"
                jt  = nth(dIdx list( 0.20  0.30  0.40))
                jh  = nth(dIdx list( 0.00  0.00  0.00))
                js  = nth(dIdx list(-0.04 -0.04 -0.04))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "STEP05" rh = "STEP05" rs = "STEP05"
            )
            ; Table 3-14: Small Outline (SO), No-Lead (SON)
            (pkgType == "SO_NO_LEAD"
                jt  = nth(dIdx list( 0.20  0.30  0.40))
                jh  = nth(dIdx list( 0.00  0.00  0.00))
                js  = nth(dIdx list(-0.04 -0.04 -0.04))
                cyc = nth(dIdx list( 0.10  0.25  0.50))
                rt  = "STEP05" rh = "STEP05" rs = "STEP05"
            )
            (t
                printf("[REPO ERROR] Unknown IPC-7351 pkgType: %s\n" pkgType)
                return(nil)
            )
        )

        return(list(jt jh js cyc rt rh rs swapZT_GH))
    )
)