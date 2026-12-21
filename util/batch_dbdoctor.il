; ==============================================================================
; Batch Database Migration: Migrate every .dra in-place (same name) via dbdoctor
; and recompile its .psm symbol
; Command: batch_dbdoctor
; File: batch_dbdoctor.il
; ==============================================================================

axlCmdRegister("batch_dbdoctor" 'svcBatchDbDoctorCmd ?cmdType 'interactive)

; --- Helper: Migrate one .dra in place using dbdoctor ---
procedure( svcMigrateDraInPlace(draPath)
    let( (cmd rc)
        ; Passing only the input path updates & saves the .dra with the same name
        cmd = sprintf(nil "dbdoctor -drc -shapes -padstack \"%s\"" draPath)
        printf("[MIGRATE] dbdoctor -> %s\n" draPath)
        rc = system(cmd)
        if( rc == 0 then
            printf("[MIGRATE] Saved (same name): %s\n" draPath)
            t
        else
            printf("[MIGRATE WARN] dbdoctor exit code %d for: %s\n" rc draPath)
            nil
        )
    )
)

; --- Main Batch Migration Loop ---
procedure( svcBatchDbDoctor(folderPath @optional (recompilePsm t))
    let( (files draPath total docOk psmOk failCount)
        if( !isDir(folderPath) then
            printf("[MIGRATE ERROR] Folder not found: %s\n" folderPath)
            return(nil)
        )

        files     = getDirFiles(folderPath)
        total     = 0
        docOk     = 0
        psmOk     = 0
        failCount = 0

        foreach( f files
            if( rexMatchp("\\.[Dd][Rr][Aa]$" f) then
                total   = total + 1
                draPath = strcat(folderPath "/" f)

                if( svcMigrateDraInPlace(draPath) then
                    docOk = docOk + 1
                    ; Optionally recompile .psm from the migrated .dra
                    if( recompilePsm then
                        if( axlCompileSymbol(?symbol draPath ?silent t) then
                            psmOk = psmOk + 1
                            printf("[MIGRATE] Recompiled PSM for: %s\n" f)
                        else
                            printf("[MIGRATE WARN] PSM compile failed for: %s\n" f)
                        )
                    )
                else
                    failCount = failCount + 1
                )
            )
        )

        printf("\n[MIGRATE SUMMARY] Folder: %s\n" folderPath)
        printf("  Total .dra found  : %d\n" total)
        printf("  Migrated OK       : %d\n" docOk)
        if( recompilePsm then
            printf("  PSM recompiled    : %d\n" psmOk)
        )
        printf("  Failed/Warnings   : %d\n\n" failCount)

        return(failCount == 0)
    )
)

; --- Interactive Command Wrapper with Folder Browse Dialog ---
procedure( svcBatchDbDoctorCmd()
    let( (defaultDir targetDir)
        defaultDir = "C:/DATA/CADENSE/allegro_auto/output/footprints"
        targetDir = axlDMDirectoryBrowse(defaultDir nil ?title "Select .dra Folder to Migrate")

        if( targetDir && targetDir != "" then
            svcBatchDbDoctor(targetDir t)
        else
            printf("[MIGRATE] Cancelled.\n")
        )
    )
)