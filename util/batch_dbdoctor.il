; ==============================================================================
; Batch Database Migration: Migrate every .dra in-place (17.2 -> 26.1) via dbdoctor
; and recompile its .psm symbol
; Command: batch_dbdoctor
; File: batch_dbdoctor.il
; ==============================================================================

axlCmdRegister("batch_dbdoctor" 'svcBatchDbDoctorCmd ?cmdType 'interactive)

; --- Helper: Migrate one .dra in place using full path to dbdoctor.exe ---
procedure( svcMigrateDraInPlace(draPath)
    let( (dbdocExe winPath logPath cmd rc port line)
        dbdocExe = "C:\\Cadence\\SPB_26.1\\tools\\bin\\dbdoctor.exe"
        winPath  = buildString(parseString(draPath "/") "\\")
        logPath  = strcat(winPath ".dbdoc.log")

        ; Delete old log so only fresh output is ever shown
        if( isFile(logPath) then deleteFile(logPath) )

        ; -outfile overwrites the file in place without creating .orig backups
        cmd = sprintf(nil "%s -drc -shapes -outfile \"%s\" \"%s\" > \"%s\" 2>&1"
                      dbdocExe winPath winPath logPath)

        printf("\n[MIGRATE CMD] %s\n" cmd)
        rc = system(cmd)
        printf("[MIGRATE EXIT] %d\n" rc)

        ; Print the first 15 lines of the fresh log straight to Command window
        if( isFile(logPath) then
            port = infile(logPath)
            if( port then
                printf("--- LOG: %s ---\n" logPath)
                for( i 1 15
                    line = gets(line port)
                    if( line then printf("  %s" line) )
                )
                close(port)
                printf("--- END LOG ---\n")
            )
        else
            printf("[MIGRATE WARN] Log file was not created: %s\n" logPath)
        )

        if( rc == 0 then
            printf("[MIGRATE] Saved (same name): %s\n" draPath)
            t
        else
            printf("[MIGRATE WARN] dbdoctor exit code %d. Check log: %s\n" rc logPath)
            nil
        )
    )
)

; --- Main Batch Migration Loop ---
procedure( svcBatchDbDoctor(folderPath @optional (recompilePsm t))
    prog( (files draPath total docOk psmOk failCount oldDir)
        if( !isDir(folderPath) then
            printf("[MIGRATE ERROR] Folder not found: %s\n" folderPath)
            return(nil)
        )

        files     = getDirFiles(folderPath)
        total     = 0
        docOk     = 0
        psmOk     = 0
        failCount = 0

        ; Switch into target folder so axlCompileSymbol gets a filename with no spaces
        oldDir = getWorkingDir()
        changeWorkingDir(folderPath)

        foreach( f files
            if( rexMatchp("\\.[Dd][Rr][Aa]$" f) then
                total   = total + 1
                draPath = strcat(folderPath "/" f)

                if( svcMigrateDraInPlace(draPath) then
                    docOk = docOk + 1
                    if( recompilePsm then
                        if( axlCompileSymbol(?symbol f ?silent nil) then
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

        if( oldDir then changeWorkingDir(oldDir) )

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
        defaultDir = "E:/Sanjeeva reddy/PROJECTS/JAL_MAHAKAAL_MCU/LIB/JALMAHAKAAL_FOOTPRINT_LIBRARY"
        targetDir  = axlDMDirectoryBrowse(defaultDir nil ?title "Select .dra Folder to Migrate")

        if( targetDir && targetDir != "" then
            svcBatchDbDoctor(targetDir t)
        else
            printf("[MIGRATE] Cancelled.\n")
        )
    )
)
