# Small Writer — User Guide

Continue your story on a clean page.
Small Writer is a lightweight writing app for iPhone and Mac that puts your text and local storage first.

## Works and Chapters

Tap + in the library to create a work. Tap a work or chapter title to enter a replacement. Leaving the field empty keeps the previous title. Use Add Chapter to create chapters and the chapter picker to switch between them. Chapters have one level.

Open Manage Chapters beside the picker, or Reorder & Delete Chapters in the … menu. Use the arrows to reorder chapters. On iPhone, Edit also allows dragging. Deletion requires confirmation and permanently removes the chapter’s text and bookmarks. If you delete every chapter, use + to create another.

Swipe a work left in the library and tap Delete. Confirm to permanently delete its chapters, text, notes, and bookmarks. On Mac, right-click a work and choose Delete Work. Cancel leaves it unchanged. If deletion fails, the work remains in the library.

## Writing and Autosave

Write in horizontal plain text. Changes automatically save to this device about 0.4 seconds after typing stops. Check for “Saved · On This Device” at the bottom. You can also tap Save. Character counts include spaces and line breaks. Done above the iPhone keyboard dismisses it.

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

iCloud/CloudKit sync has an initial implementation. Live two-device validation and production setup are still required before release. There is no general edit history. The app is in development for a free release.

## Languages and Development

The interface and guide support Japanese and English, following the device’s app language. Existing titles, manuscripts, notes, and custom shortcuts are preserved when the language changes.

Open Small Writer.xcodeproj and use the Small Writer scheme. The display name is Small Writer. The original app identifier, storage location, and preference keys remain unchanged to preserve existing data. Requires iOS 17 or macOS 14. No third-party libraries are required. Physical devices require Apple development signing.


Enable Replace in Search to replace body text in the current chapter, current work, or all works, optionally including notes. Work and chapter titles are excluded. Matching is literal and case-insensitive. Replace a single match or all matches after confirming work and match counts. Undo Last Replacement remains available until another edit, work creation, deletion, restore, or app exit. Failed batch saves leave replacement unapplied. Save a backup before large replacements.


On Mac, the manuscript stays on the left while the Notes Panel on the right switches between Plot, Ideas, and Notes. Both can be edited side by side. Drag the divider to resize the panel, or toggle it from the toolbar. The manuscript defaults to a black background with white text. Turn off Write on Black Background in the work menu to follow the system appearance. On an unfolded iPhone Duo or a sufficiently wide iPad, the manuscript stays on the left with two reference panes on the right. Each pane independently selects and edits Plot, Ideas, or Notes. Use the Notes Panel toolbar button to return to section switching. Narrow windows keep the section switching interface.


Enable iCloud Sync from the cloud button in the library or the work menu. It is off by default. Works, chapters, text, notes, and bookmarks sync between devices signed into the same iCloud account. Changes are checked about once per minute while the app is active, or through Sync Now. Offline edits remain saved locally with a durable pending queue. Concurrent edits and edit/delete conflicts preserve manuscripts in a new Conflict Copy; review the copies and combine the text as needed. Switching to a different iCloud account stops sync rather than automatically sending local manuscripts to that account. Reading positions, display settings, and input shortcuts remain per device. Turning off sync does not delete local or iCloud data. Apple signing, container setup, and production schema deployment are required. Sync is not a backup.
