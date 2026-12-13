# Small Writer — User Guide

Continue your story on a clean page.
Small Writer is a lightweight writing app for iPhone and Mac that puts your text and local storage first.

## 1.6 (build 8) — December 14, 2026

Preserves the iCloud sync preference and shows cloud-state icons. See `Docs/Release-1.6.md` for validation and upload status. If the preference was already off, enable it once manually.

## 1.5 (build 7) — December 13, 2026

Includes Mac caret preservation, chapter teardown guards and direct title binding. See `Docs/Release-1.5.md` for validation and archive results. Earlier unreleased notes describe the status at the time of each change.

## Guard Mac chapter-switch teardown (December 13, 2026 — unreleased)

The Plus 1.0.3 (4) report shows EXC_BAD_ACCESS during SwiftUI layout; it does not identify an app-level cause. The original crash has not been reproduced.

Mac editor teardown now invalidates its coordinator, detaches delegates/scroll observers/menu callbacks, and ignores queued focus, history, insertion, selection-restoration and count work after teardown. Internal composition tracking no longer emits UI observation changes. Caret-preserving text reconciliation remains in place.

`Tests/VerifyMacEditorLifetime.py` exercises each app's production coordinator through 100 lifetimes and checks no writes or stale selection callbacks after teardown. Both Mac Release builds pass. Long-session crash reproduction remains unverified. No archive or upload performed; existing distributed builds do not include these changes.

## Preserve Mac editing position (December 13, 2026 — unreleased)

Plain-text AppKit editors no longer reapply unchanged model text on status/autosave refreshes, preserving native edits awaiting model propagation. Actual external text updates preserve caret/selection and viewport; marked-text composition remains protected. Viewport notifications do not override the editing position while focused.

Off-screen regression checks exercise both apps with long text, 1,000 refreshes, pending native edits, selection/viewport preservation and shorter external text. The previous full-text replacement moved the selection to the end of a 126,892-character manuscript. Isolated Plus Mac UI checks confirmed mid-document edits and continued insertion at the same line after autosave in a 1,000-line manuscript. These checks do not establish the user's exact trigger; continued device testing is needed. Existing archives do not include this fix. No version change, archive or distribution performed.

## 1.4 (build 6) — December 8, 2026

See `Docs/Release-1.4.md` for changes and archive results. Earlier unreleased notes record the status at the time of each change.

## Pull to sync the work list (December 8, 2026 — unreleased)

On iPhone/iPad, pull down the work list to flush local changes and run the existing iCloud sync. Progress and results appear above the list. Concurrent syncs are not duplicated. If sync is off, its settings open without enabling it automatically. Existing editing/conflict protections remain in place. This matches Plus; Mac behavior is unchanged. Not archived or distributed.

## Titles and reading interactions (December 8, 2026 — unreleased)

- Tapping/clicking work and chapter titles preserves their current text.
- Opening a chapter does not automatically focus its editor. Tap/click the manuscript or submit a chapter title to edit.
- While not editing, pull more than 80 points beyond the top/bottom edge and release to open the previous/next chapter. Mac uses precise trackpad scrolling. First/last chapter boundaries are preserved. This is separate from work-list pull-to-sync.
- iPhone reading-position restoration no longer overrides active editing/selection; delayed position notifications are checked against the current selection.

## Next Update

This update adds in-place chapter title editing, Return to move into the manuscript, insertion after a chosen chapter, more ways to delete chapters, and undo and redo for the Mac manuscript editor.

## Works and Chapters

Tap + in the library to create a work. Tap the work title to enter a replacement. Leaving the field empty keeps the previous work title. You can edit a chapter title in place. Press Return in the chapter title field to start editing the manuscript.

Use Add Chapter to append a chapter and the chapter picker to switch chapters. On Mac, right-click a chapter in the sidebar or in Manage Chapters. On iPhone or iPad, touch and hold a chapter in Manage Chapters. Add Next Chapter inserts a blank chapter immediately after the chosen chapter and opens it. For example, the title after Prologue is Prologue2, and the title after Scene 9 is Scene 10.

Open Manage Chapters beside the picker, or use Reorder & Delete Chapters in the … menu. Use the arrows to reorder chapters. On iPhone or iPad, Edit also allows dragging. To delete a chapter, use the context menu or the trash button in Manage Chapters. On iPhone or iPad, you can also swipe its row left. Confirm to remove the chapter text and bookmarks. If you delete every chapter, use + to create another.

Swipe a work left in the library and tap Delete. Confirm to permanently delete its chapters, text, notes, and bookmarks. On Mac, right-click a work and choose Delete Work. Cancel leaves it unchanged. If deletion fails, the work remains in the library.

## Writing and Autosave

Write in horizontal plain text. Changes automatically save to this device about 0.4 seconds after typing stops. Check for “Saved · On This Device” at the bottom. You can also tap Save. Character counts include spaces and line breaks. Done above the iPhone keyboard dismisses it. In the Mac manuscript editor, press Command-Z to undo typing or pasting and Shift-Command-Z to redo it.

If saving fails, an alert lets you retry while keeping your text on screen. Force-quitting before saving completes may lose the latest changes.

## Text Size

The … menu offers Increase Text Size and Decrease Text Size, from 12 to 32 points. Reset Text Size returns to 16 points. Settings are remembered on this device. The previous default of 18 points is migrated to 16 once; customized sizes are retained.

## Plot, Ideas, and Notes

On iPhone, tap the current section name (such as Write ▾) at the top to switch between Write, Plot, Ideas, and Notes. Only the current name is shown to save space. A sufficiently wide iPhone Duo or iPad can also show the two reference panes described below. Notes automatically save with the work and are included when you duplicate it. Notes are excluded from the chapter character count. You can choose whether to include them in TXT exports.

## Keyboard Shortcuts

On iPhone, the three buttons above the keyboard initially insert 「, 」, and …. Tap to insert at the cursor. The arrows to the right of Done move the cursor or move to the edge of a selection. Finish text composition before using these controls. They work in both chapters and notes.

Touch and hold a character button, then choose Edit Shortcut to register 1–100 characters or a short phrase. Tapping inserts the full text, even when the button displays an abbreviated label. Shortcuts are shared across all works and notes on this device and survive restarting the app. Cancel leaves the shortcut and manuscript unchanged. Reset to Default restores only that button.

## Search All Works

Use the magnifying glass in the library or Search All Works in the … menu. Search covers work titles, chapter titles, text, plots, ideas, and notes. It matches literal text, ignores letter case, and does not use regular expressions.

Tap a result to open its work, chapter, or notes tab. Matches in chapter text and notes are selected. Results are limited to 200; refine the search when needed. Search and replace is not implemented yet.

## Resume Reading

The app remembers the last work and chapter, and stores the visible text or cursor position for each chapter on this device. Reopening resumes near that position. Rotation and line wrapping may slightly change its appearance.

## Bookmarks

Choose Bookmark This Position in the … menu, then use Bookmarks to return to it. Labels show a short excerpt. On iPhone, swipe a bookmark left or use Edit to delete it. On Mac, right-click and choose Delete Bookmark.

Bookmarks store only a chapter ID, character position, and short label. They do not duplicate the manuscript. Editing text before a bookmark can shift what it points to.

## Duplicate and Export

Duplicate Work in the … menu creates a separate copy, including chapters, notes, and bookmarks, while preserving the original.

Export TXT offers Manuscript Only, Notes Only, and Everything. Manuscript Only includes the work title, chapter titles, and chapter text. Notes Only includes the work title, plot, ideas, and notes. Everything includes both. Files use UTF-8. Bookmarks and reading positions are excluded. TXT is for reading and other apps; use a dedicated backup to restore the full structure.

## Back Up and Restore All Works

Open the drive icon in the library and choose Save Backup of All Works. It saves the latest titles, chapter order, text, plots, ideas, notes, and bookmarks for all works in one JSON file. Save it somewhere that survives app deletion, such as iCloud Drive or your Mac. Backups are manual; this does not enable automatic sync.

Choose Restore from Backup in the same menu and select that JSON file. Works are imported as new copies with “(Restored)” added to their titles. Existing works are never overwritten. Chapter and bookmark links are preserved. All restored works are committed together; a save failure leaves existing works unchanged without a partial import. Invalid and unsupported backups are rejected.

Backups are readable JSON files. Device-specific reading positions, text size, and custom input shortcuts are excluded. Data lost before a backup was saved cannot be recovered.

## Info

The circled i in the upper right opens this guide.

## Storage and Current Limitations

Manuscripts are stored locally in SQLite. Reading positions and preferences stay on this device. Deleting the app also deletes its local data. Save dedicated backups outside the app, and export TXT copies as needed.

Use Replace in Search to replace text in manuscripts and notes. There is no general edit history. See the iCloud sync instructions below.

## Languages and Development

The interface and guide support Japanese and English, following the device’s app language. Existing titles, manuscripts, notes, and custom shortcuts are preserved when the language changes.

Open Small Writer.xcodeproj and use the Small Writer scheme. The display name is Small Writer. The original app identifier, storage location, and preference keys remain unchanged to preserve existing data. Requires iOS 17 or macOS 14. No third-party libraries are required. Physical devices require Apple development signing.


Enable Replace in Search to replace body text in the current chapter, current work, or all works, optionally including notes. Work and chapter titles are excluded. Matching is literal and case-insensitive. Replace a single match or all matches after confirming work and match counts. Undo Last Replacement remains available until another edit, work creation, deletion, restore, or app exit. Failed batch saves leave replacement unapplied. Save a backup before large replacements.


On Mac, the manuscript stays on the left while the Notes Panel on the right switches between Plot, Ideas, and Notes. Both can be edited side by side. Drag the divider to resize the panel, or toggle it from the toolbar. The manuscript defaults to a black background with white text. Turn off Write on Black Background in the work menu to follow the system appearance. On an unfolded iPhone Duo or a sufficiently wide iPad, the manuscript stays on the left with two reference panes on the right. Each pane independently selects and edits Plot, Ideas, or Notes. Use the Notes Panel toolbar button to return to section switching. Narrow windows keep the section switching interface.


Enable iCloud Sync from the cloud button in the library or the work menu. It is off by default. Works, chapters, text, notes, and bookmarks sync between devices signed into the same iCloud account. Changes are checked about once per minute while the app is active, or through Sync Now. Offline edits remain saved locally with a durable pending queue. Concurrent edits and edit/delete conflicts preserve manuscripts in a new Conflict Copy; review the copies and combine the text as needed. Switching to a different iCloud account stops sync rather than automatically sending local manuscripts to that account. Reading positions, display settings, and input shortcuts remain per device. Turning off sync does not delete local or iCloud data. Apple signing, container setup, and production schema deployment are required. Sync is not a backup.
