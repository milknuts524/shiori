# Small Writer — User Guide

Continue your story on a clean page.
Small Writer is a lightweight writing app for iPhone and Mac that puts your text and local storage first.

## Works and Chapters

Tap + in the library to create a work. Tap a work or chapter title to enter a replacement. Leaving the field empty keeps the previous title. Use Add Chapter to create chapters and the chapter picker to switch between them. Chapters have one level.

Open Manage Chapters beside the picker, or Reorder & Delete Chapters in the … menu. Use the arrows to reorder chapters. On iPhone, Edit also allows dragging. Deletion requires confirmation and permanently removes the chapter’s text and bookmarks. If you delete every chapter, use + to create another.

## Writing and Autosave

Write in horizontal plain text. Changes automatically save to this device about 0.4 seconds after typing stops. Check for “Saved · On This Device” at the bottom. You can also tap Save. Character counts include spaces and line breaks. Done above the iPhone keyboard dismisses it.

If saving fails, an alert lets you retry while keeping your text on screen. Force-quitting before saving completes may lose the latest changes.

## Text Size

The … menu offers Increase Text Size and Decrease Text Size, from 12 to 32 points. Reset Text Size returns to 16 points. Settings are remembered on this device. The previous default of 18 points is migrated to 16 once; customized sizes are retained.

## Plot, Ideas, and Notes

Write, Plot, Ideas, and Notes are separate tabs at the top. Notes automatically save with the work and are included when you duplicate it. Notes are excluded from the chapter character count and TXT exports.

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

Export TXT creates a UTF-8 text file containing the work title, chapter titles, and chapter text in order. Choose a destination in the system save dialog. Notes, bookmarks, and reading positions are excluded.

## Info

The circled i in the upper right opens this guide.

## Storage and Current Limitations

Manuscripts are stored locally in SQLite. Reading positions and preferences stay on this device. Deleting the app also deletes its local data. Export important manuscripts as TXT backups.

iCloud/CloudKit sync and cross-work replacement are not implemented yet. There is no edit history. The app is in development for a free release.

## Languages and Development

The interface and guide support Japanese and English, following the device’s app language. Existing titles, manuscripts, notes, and custom shortcuts are preserved when the language changes.

Open Small Writer.xcodeproj and use the Small Writer scheme. The display name is Small Writer. The original app identifier, storage location, and preference keys remain unchanged to preserve existing data. Requires iOS 17 or macOS 14. No third-party libraries are required. Physical devices require Apple development signing.
