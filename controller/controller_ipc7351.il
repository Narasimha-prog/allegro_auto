; ==============================================================================
; Controller Layer: Interactive IPC-7351 Padstack Command (Multiple Choice UI)
; Derives Inner Space (Smin, Smax) automatically from L and T foot dimensions
; File: controller_ipc7351.il
; ==============================================================================

axlCmdRegister("ipcpad" 'ctrlIpc7351Interactive ?cmdType 'interactive)

procedure( ctrlMapPkgChoice(choiceStr)
    cond(
        (choiceStr == "1"  "GULLWING")
        (choiceStr == "2"  "JLEAD")
        (choiceStr == "3"  "CHIP_GE_0603")
        (choiceStr == "4"  "CHIP_LT_0603")
        (choiceStr == "5"  "MELF")
        (choiceStr == "6"  "BOTTOM_ONLY")
        (choiceStr == "7"  "LCC_CASTELLATED")
        (choiceStr == "8"  "BUTT")
        (choiceStr == "9"  "INWARD_L")
        (choiceStr == "10" "FLAT_LUG")
        (choiceStr == "11" "FLAT_NO_LEAD")
        (choiceStr == "12" "SO_NO_LEAD")
        (t nil)
    )
)

procedure( ctrlMapDensityChoice(choiceStr)
    cond(
        (choiceStr == "1" "A")
        (choiceStr == "2" "B")
        (choiceStr == "3" "C")
        (t nil)
    )
)

procedure( ctrlIpc7351Interactive()
    let( (pkgOptions pkgIdx pkgType
          densityOptions densityIdx densityStr
          actionOptions actionIdx createPad
          nameStr pitchStr lMinStr lMaxStr tMinStr tMaxStr wMinStr wMaxStr
          lMin lMax tMin tMax sMin sMax wMin wMax)

        ; 1. Package Type popup menu (returns 0-based index or nil on Cancel)
        pkgOptions = list(
            "1 - GULLWING (Flat Ribbon L / Gull-Wing)"
            "2 - JLEAD (J-Leads: PLCC, SOJ)"
            "3 - CHIP_GE_0603 (Chip R/C >= 1608 / 0603)"
            "4 - CHIP_LT_0603 (Chip R/C < 1608 / 0603)"
            "5 - MELF (Cylindrical End Cap)"
            "6 - BOTTOM_ONLY (Bottom-Only Terminations)"
            "7 - LCC_CASTELLATED (Castellated Chip Carrier)"
            "8 - BUTT (Butt Joints)"
            "9 - INWARD_L (Inward L / Tantalum Cap)"
            "10 - FLAT_LUG (Flat Lug Leads)"
            "11 - FLAT_NO_LEAD (QFN / DFN)"
            "12 - SO_NO_LEAD (SON)"
        )
        pkgIdx = axlUIMultipleChoice("Select IPC-7351 Package Type (Tables 3-2 to 3-14):" pkgOptions)

        if( !pkgIdx then
            printf("[CTRL] Cancelled.\n")
            return(nil)
        )

        pkgType = ctrlMapPkgChoice(sprintf(nil "%d" pkgIdx + 1))


        ; 2. Density Level popup menu (returns 0-based index or nil on Cancel)
        densityOptions = list(
            "1 - A (Maximum / Most)"
            "2 - B (Median  / Nominal)"
            "3 - C (Minimum / Least)"
        )

        densityIdx = axlUIMultipleChoice("Select Density Level:" densityOptions)
        if( !densityIdx then
            printf("[CTRL] Cancelled.\n")
            return(nil)
        )
        densityStr = ctrlMapDensityChoice(sprintf(nil "%d" densityIdx + 1))

        ; 3. Dimension prompts: L, T (foot), W, Pitch
        nameStr  = axlUIPrompt("Padstack Name (e.g. QFP_050_B):" "QFP_050_B")
        pitchStr = axlUIPrompt("Lead Pitch (mm, 0 for chip):" "0.50")
        lMinStr  = axlUIPrompt("Overall Length Lmin (mm):" "11.80")
        lMaxStr  = axlUIPrompt("Overall Length Lmax (mm):" "12.20")
        tMinStr  = axlUIPrompt("Foot / Terminal Length Tmin (mm):" "0.80")
        tMaxStr  = axlUIPrompt("Foot / Terminal Length Tmax (mm):" "1.00")
        wMinStr  = axlUIPrompt("Lead Width Wmin (mm):" "0.17")
        wMaxStr  = axlUIPrompt("Lead Width Wmax (mm):" "0.27")

        if( !(nameStr && pitchStr && lMinStr && lMaxStr &&
              tMinStr && tMaxStr && wMinStr && wMaxStr)
        then
            printf("[CTRL] IPC-7351 pad creation cancelled.\n")
            return(nil)
        )

        ; 4. Action popup menu (Create & Save vs Calc Only)
        actionOptions = list(
            "1 - Create & Save Padstack (.pad)"
            "2 - Calculate Only (Print Dimensions)"
        )
        actionIdx = axlUIMultipleChoice("Select Action:" actionOptions)
        if( !actionIdx then
            printf("[CTRL] Cancelled.\n")
            return(nil)
        )
        createPad = (actionIdx == 0)

        lMin = atof(lMinStr)
        lMax = atof(lMaxStr)
        tMin = atof(tMinStr)
        tMax = atof(tMaxStr)
        wMin = atof(wMinStr)
        wMax = atof(wMaxStr)

        ; Derive Inner Space S from L and T foot
        sMin = lMin - (2.0 * tMax)
        sMax = lMax - (2.0 * tMin)

        if( sMin <= 0.0 || sMax <= 0.0 then
            printf("[CTRL ERROR] Invalid dimensions: calculated Smin=%.2f, Smax=%.2f mm.\n" sMin sMax)
            return(nil)
        )

        printf("[CTRL] %s | Density %s | Derived Inner Space: Smin=%.2f mm, Smax=%.2f mm | Create=%L\n"
               pkgType densityStr sMin sMax createPad)

        svcCalcAndBuildIpc7351Pad(
            nameStr
            pkgType
            atof(pitchStr)
            lMin lMax
            sMin sMax
            wMin wMax
            createPad
            densityStr
        )
    )
)