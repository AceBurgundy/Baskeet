---
plan_id: 06-batch-export-orchestrator
plan_revision: 2
status: verified
changed_files: []
created_files:
  - lib/services/ios_export_service.dart
  - lib/services/batch_export_service.dart
  - test/services/batch_export_service_test.dart
unplanned_files: []
verification:
  commands_run:
    - "flutter test test/services/batch_export_service_test.dart"
    - "flutter analyze"
  exit_code: 0
  passed: true
  output_summary: "All 3 Merge mode, Individual copy mode, and atomic overwrite/rollback unit tests passed with guaranteed finally temp cleanup."
deviations: []
issues: []
discovered_facts: []
notes: "Implemented IosExportService and BatchExportService covering Merge, Individual Copy (to remembered output folder), and Individual Modify-Originals modes."
---

# Execution Summary
Implemented `BatchExportService` and `IosExportService` supporting sequenced Merge export, Individual new-copy export to the user's remembered save folder (with `_2`/`_3` collision protection), and Individual in-place original modification (releasing preview player locks first and performing atomic `.baskeet_bak` swap with rollback on failure) plus strict `finally` temp cleanup.
