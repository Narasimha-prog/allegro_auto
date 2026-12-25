# allegro_auto
allegro_auto/
├── runner/
│   ├── allegro.ilinit              # Interactive GUI startup bootstrap (copied/linked to pcbenv)
│   └── batch_runner.il             # Headless CLI entry point (allegro -nographic -s batch.scr)
├── config/
│   ├── design_rules.il             # Engineering rules (Class B 0.60mm ring, 0.127mm mask, line widths)
│   └── path_config.il              # Output directories & Allegro padpath / psmpath wiring
├── controller/
│   ├── pad_controller.il           # Interactive UI dialogs (recpad, thpair) & input parsing
│   ├── footprint_controller.il     # Interactive footprint builder commands (mksoic, mkchip, mkdip)
│   └── batch_controller.il         # CSV/file-driven batch execution handlers
├── service/
│   ├── padstack_service.il         # Core SMD & Through-Hole padstack creation + disk export
│   ├── footprint_service.il        # Core .dra / .psm pin array, silkscreen, assembly & courtyard builder
│   └── board_service.il            # Board-level placement, routing, planes, DRC & Gerber export
├── model/
│   ├── pad_spec.il                 # Data structures (defstruct) for SMD & PTH pad parameters
│   └── footprint_spec.il           # Data structures (defstruct) for package geometry & pinouts
├── repository/
│   └── csv_repository.il           # Reads component/pad specs from CSV files & writes build logs
├── util/
│   ├── unit_util.il                # Safe mm <-> design unit conversions (axlMKSConvert wrappers)
│   └── naming_util.il              # Standardized IPC/metric naming (c_1p4h0p8, s_1p4h0p8, SMD_150X60)
├── data/
│   ├── pad_catalog.csv             # Master list of standard SMD & PTH padstacks
│   └── parts_catalog.csv           # Master list of footprints to generate
└── output/
    ├── padstacks/                  # Compiled .pad library files
    ├── symbols/                    # Compiled .dra and .psm footprint files
    └── logs/                       # Generation audit logs & DRC reports
Entered Body (bodyW, bodyL) ──▶ ASSEMBLY_TOP
                                      │
Live Board PINS ──────────────────────┼──▶ SILKSCREEN_TOP (max + 0.254 mm)
                                                │
                                                ▼
                                         PLACE_BOUND_TOP (+ margin)
                                                │
                                                ▼
                                             REF DES
                                                │
                                                ▼
                                           PIN 1 INDEX