---
id: batch-workspace-ui
title: Batch Workspace UI and Top Action Bar
type: concept
status: proposed
revision: 2
depends_on: []
touches: []
---

# Concept: Batch Workspace UI & Top Action Bar

## Scope
Defines the main application window/screen for **Baskeet - Batch Video Trimming and Labelling**:
1. **Startup Multi-Video Picker**: Automatically triggered via `addPostFrameCallback` on first launch; accepts video files only. If dismissed, renders an empty-state call-to-action ("Pick Videos").
2. **Top Header Bar**:
   - **Save** button (primary CTA) placed directly beside the **"Merge Videos"** checkbox/toggle.
   - **Save Folder Indicator & "Change Folder" Button**: Displays the currently remembered destination folder (persisted across app launches) and lets the user switch to a new folder at any time; if none is set yet, clicking Save prompts the folder picker once and remembers it for future runs.
   - Directly below (enabled ONLY when `Merge Videos` is unchecked): **"Create new copies"** checkbox (checked = save new trimmed+labeled files into the remembered save folder; unchecked = modify original files in place with confirmation).
3. **Virtualized Row List (`ListView.builder`)**:
   - **Top Row**: Large auto-playing video preview + Start/End range slider with left/right selected timestamps + live playhead timestamp slider.
   - **Bottom Row**: Main Job Category input (top box), Step input (smaller box), and Sequence Index numeric input (**enabled ONLY when `Merge Videos` is checked**).
4. **Export Progress Overlay**: Modal progress bar showing current clip (`k/N`), phase, and Cancel button.
