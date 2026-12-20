; ==============================================================================
; Controller Layer: 2-Step IPC-7351 & Footprint Builder Wizard
; Uses static .form file in ui/ipc_footprint_wizard.form
; Command: fp_wizard
; File: controller_wizard.il
; ==============================================================================

axlCmdRegister("fp_wizard" 'ctrlOpenWizard ?cmdType 'interactive)

; --- Helper: Switch Tabs Safely ---
procedure( ctrlWizSetTab(form tabIdx)
    let( (tabList tabName)
        tabList = list("1. Pad / Mode" "2. Footprint & Assembly")
        if( tabIdx >= 0 && tabIdx < length(tabList) then
            tabName = nth(tabIdx tabList)
            if( isCallable('axlFormSetActiveTab) then
                axlFormSetActiveTab(form "tabs" tabName)
            else
                axlFormSetField(form "tabs" tabIdx)
            )
            form->curTabIdx = tabIdx
        )
    )
)

; --- Wizard Callback ---
procedure( ctrlWizardCallback(form)
    prog( (isIpc isQuad padName pkgType denStr
           pitchX pitchY rowCtrX rowCtrY origX origY
           lMin lMax tMin tMax sMin sMax wMin wMax
           manPadW manPadL res bodyW bodyL refDes
           leftPins rightPins topPins botPins
           pkgHeightMax padWOut padLOut)

        case( form->curField
            ; Keep curTabIdx synced if the user clicks a tab header directly
            ("tabs"
                if( axlFormGetField(form "tabs") == "1. Pad / Mode" then
                    form->curTabIdx = 0
                else
                    form->curTabIdx = 1
                )
                return(t)
            )

            ("btn_close"
                axlFormClose(form)
                return(t)
            )

            (("btn_pad" "btn_fp")
                ; If user clicked "Continue -> Footprint" while on Tab 1, switch to Tab 2 first
                if( form->curField == "btn_fp" && form->curTabIdx == 0 then
                    ctrlWizSetTab(form 1)
                    axlFormSetField(form "status_txt" "Step 2: Enter footprint & click Continue again")
                    return(t)
                )

                isIpc     = axlFormGetField(form "mode_ipc")
                isQuad    = axlFormGetField(form "side_4")
                padName   = axlFormGetField(form "pad_name")
                pkgType   = axlFormGetField(form "pkg_type")
                denStr    = axlFormGetField(form "density")
                pitchX    = atof(axlFormGetField(form "pitch_x"))
                pitchY    = atof(axlFormGetField(form "pitch_y"))
                origX     = atof(axlFormGetField(form "orig_x"))
                origY     = atof(axlFormGetField(form "orig_y"))
                bodyW     = atof(axlFormGetField(form "body_w"))
                bodyL     = atof(axlFormGetField(form "body_l"))
                refDes    = axlFormGetField(form "refdes")
                leftPins  = parseString(axlFormGetField(form "left_pins") " ,")
                rightPins = parseString(axlFormGetField(form "right_pins") " ,")

                ; Fallback: if pitch_y is blank or 0, mirror pitch_x
                if( pitchY <= 0.0 then
                    pitchY = pitchX
                )

                if( isQuad then
                    botPins = parseString(axlFormGetField(form "bot_pins") " ,")
                    topPins = parseString(axlFormGetField(form "top_pins") " ,")
                    rowCtrY = atof(axlFormGetField(form "row_ctr_y"))
                else
                    botPins = nil
                    topPins = nil
                    rowCtrY = nil
                )

                ; --- Step 1: Pad Creation (IPC-7351 Auto or Manual Land Pattern) ---
                if( isIpc then
                    lMin = atof(axlFormGetField(form "l_min"))
                    lMax = atof(axlFormGetField(form "l_max"))
                    tMin = atof(axlFormGetField(form "t_min"))
                    tMax = atof(axlFormGetField(form "t_max"))
                    wMin = atof(axlFormGetField(form "w_min"))
                    wMax = atof(axlFormGetField(form "w_max"))
                    sMin = lMin - (2.0 * tMax)
                    sMax = lMax - (2.0 * tMin)

                    if( sMin <= 0.0 || sMax <= 0.0 then
                        axlFormSetField(form "status_txt" "ERROR: Invalid L/T (S <= 0)")
                        printf("[WIZARD ERROR] Invalid L/T: Smin=%.2f, Smax=%.2f mm.\n" sMin sMax)
                        return(nil)
                    )

                    printf("[WIZARD] IPC-7351 Build | Density=%s | F=%.2f P=%.2f SM=%.3f mm\n"
                        denStr g_IPC_FabTolMm g_IPC_PlacementTolMm g_IPC_SolderMaskExpTotalMm)

                    res = svcCalcAndBuildIpc7351Pad(
                        padName pkgType pitchX lMin lMax sMin sMax wMin wMax t denStr
                    )
                    rowCtrX = if( res nth(5 res) atof(axlFormGetField(form "row_ctr_x")) )
                else
                    manPadW = atof(axlFormGetField(form "man_pad_w"))
                    manPadL = atof(axlFormGetField(form "man_pad_l"))
                    rowCtrX = atof(axlFormGetField(form "row_ctr_x"))
                    printf("[WIZARD] Manual Pad Mode | W=%.2f L=%.2f mm | SM=%.3f mm\n"
                        manPadW manPadL g_Rule_SolderMaskOversize)
                )

                ; --- Stop here if user clicked "Build Pad (Stop)" ---
                if( form->curField == "btn_pad" then
                    axlFormSetField(form "status_txt" sprintf(nil "Built pad: %s.pad (stopped)" padName))
                    return(t)
                )

                ; --- Step 2: Build Footprint & Assembly ---
                if( rowCtrX > 0.0 then
                    printf("[WIZARD] Building Footprint | Origin=(%.2f, %.2f) | Pitch=(%.2f, %.2f)\n"
                        origX origY pitchX pitchY)
                    printf("[WIZARD] Rules | AssyW=%.3f SilkW=%.4f Ctyd=%.2f TextBlk=%s\n"
                        g_Rule_AssyLineWidth g_Rule_SilkLineWidth
                        g_Rule_CourtyardMargin g_Rule_SilkRefDesTextBlock)

                    pkgHeightMax = atof(axlFormGetField(form "pkg_height_max"))

                    if( isIpc && res then
                        padWOut = nth(0 res)
                        padLOut = nth(1 res)
                    else
                        padWOut = manPadW
                        padLOut = manPadL
                    )

                    svcBuildFootprint(
                        padName leftPins rightPins rowCtrX pitchX
                        bodyW bodyL refDes topPins botPins rowCtrY
                        origX origY pitchY padWOut padLOut pkgHeightMax
                    )
                    axlFormSetField(form "status_txt" sprintf(nil "Built footprint: %s" padName))
                else
                    axlFormSetField(form "status_txt" "ERROR: Row Span X must be > 0")
                )
            )
        )
        return(t)
    )
)

; --- Launcher ---
procedure( ctrlOpenWizard()
    prog( (formPath form)
        formPath = "C:/DATA/CADENSE/allegro_auto/ui/ipc_footprint_wizard.form"

        if( !isFile(formPath) then
            printf("[WIZARD ERROR] Form file not found: %s\n" formPath)
            return(nil)
        )

        form = axlFormCreate((gensym) formPath '(e outer) 'ctrlWizardCallback t)
        if( !form then
            printf("[WIZARD ERROR] axlFormCreate failed for: %s\n" formPath)
            return(nil)
        )
        form->curTabIdx = 0

        axlFormBuildPopup(form "pkg_pop" list(
            "GULLWING" "JLEAD" "CHIP_GE_0603" "CHIP_LT_0603"
            "MELF" "BOTTOM_ONLY" "LCC_CASTELLATED" "BUTT"
            "INWARD_L" "FLAT_LUG" "FLAT_NO_LEAD" "SO_NO_LEAD"
        ))
        axlFormBuildPopup(form "den_pop" list("A" "B" "C"))

        ; --- Tab 1 Defaults (Pad / Mode) ---
        axlFormSetField(form "mode_ipc"       t)
        axlFormSetField(form "pad_name"       "QFP_050_B")
        axlFormSetField(form "pkg_type"       "GULLWING")
        axlFormSetField(form "density"        g_IPC_DefaultDensity)
        axlFormSetField(form "l_min"          "11.80")
        axlFormSetField(form "l_max"          "12.20")
        axlFormSetField(form "t_min"          "0.80")
        axlFormSetField(form "t_max"          "1.00")
        axlFormSetField(form "w_min"          "0.17")
        axlFormSetField(form "w_max"          "0.27")
        axlFormSetField(form "man_pad_w"      "0.30")
        axlFormSetField(form "man_pad_l"      "1.20")

        ; --- Tab 2 Defaults (Footprint & Assembly) ---
        axlFormSetField(form "side_2"         t)
        axlFormSetField(form "pitch_x"        "0.50")
        axlFormSetField(form "pitch_y"        "0.50")
        axlFormSetField(form "row_ctr_x"      "5.40")
        axlFormSetField(form "row_ctr_y"      "")
        axlFormSetField(form "orig_x"         "0.00")
        axlFormSetField(form "orig_y"         "0.00")
        axlFormSetField(form "body_w"         "10.00")
        axlFormSetField(form "body_l"         "10.00")
        axlFormSetField(form "refdes"         "U*")
        axlFormSetField(form "left_pins"      "nil 3 nil")
        axlFormSetField(form "right_pins"     "1 nil 2")
        axlFormSetField(form "bot_pins"       "")
        axlFormSetField(form "top_pins"       "")
        axlFormSetField(form "pkg_height_max" "1.20")
        axlFormSetField(form "status_txt"     "Idle")

        axlFormDisplay(form)
        return(t)
    )
)