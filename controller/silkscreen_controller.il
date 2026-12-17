; ==============================================================================
; Controller Layer: Interactive Silkscreen Adjustment Commands
; Equivalent to Spring @RestController — zero geometry logic inside controller
; ==============================================================================

axlCmdRegister("silkclean" 'ctrlSilkCleanInteractive ?cmdType 'interactive)

axlCmdRegister("silkMove" 'ctrlSilkNudgeInteractive ?cmdType 'interactive)

axlCmdRegister("silkclip"  'ctrlSilkClipInteractive  ?cmdType 'general)

axlCmdRegister("chtext" 'ctrlChangeTextBlockInteractive ?cmdType 'interactive)

procedure( ctrlSilkCleanInteractive()
    let( (sideStr snapStr centerFlag)
        sideStr = axlUIPrompt("Target Side (TOP / BOTTOM / BOTH):" "BOTH")
        snapStr = axlUIPrompt("Center RefDes onto Component Origin? (Y / N):" "N")

        if( sideStr && snapStr then
            centerFlag = (upperCase(snapStr) == "Y")
            svcCleanRefDesText(upperCase(sideStr) centerFlag)
        )
    )
)

procedure( ctrlSilkNudgeInteractive()

    let( (refStr dxStr dyStr)
        refStr = axlUIPrompt("Reference Designator (e.g. R12, U3):" "R1")
        dxStr  = axlUIPrompt("Offset X (mm):" "0.00")
        dyStr  = axlUIPrompt("Offset Y (mm):" "1.50")

        if( refStr && dxStr && dyStr then
            svcNudgeRefDesByName(upperCase(refStr) atof(dxStr) atof(dyStr))
        )
    )
)

procedure( ctrlSilkClipInteractive()

    svcGenerateClippedSilkscreen()
)




; ==============================================================================
; Controller Layer: Interactive Text Resize Command
; Equivalent to Spring @RestController — UI prompts only, delegates to service
; ==============================================================================


procedure( ctrlChangeTextBlockInteractive()
    let( (layerStr blockStr)
        layerStr = axlUIPrompt("Target Layer (e.g. REF DES/SILKSCREEN_TOP or ALL):" "REF DES/SILKSCREEN_TOP")
        blockStr = axlUIPrompt("New Text Block ID (e.g. 1, 2, 3, 7):" g_Rule_SilkRefDesTextBlock)

        if( layerStr && blockStr then
            svcChangeExistingTextBlock(layerStr blockStr)
        )
    )
)