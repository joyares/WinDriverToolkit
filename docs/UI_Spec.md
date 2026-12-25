# UI Specification

**Status: implemented from the handoff in `design/`; start with `design/DESIGN_HANDOFF.md`. Where this file and `design/` differ, `design/` decides visual matters; this list records where the build differs.**

## Built

Sidebar with 12 screens (collapsible, default in Settings), Light, Dark, System and high-contrast colours, design colour tokens, Comfortable and Compact table density, themed scroll bars, risk badges with icon and text, sortable virtualised tables, search with a risk and status filter, empty states with Clear Filters, details inspector, plan preview with per-item acknowledgement, progress with cancel between packages, result dialog, health actions per selected finding, recent reports kept between runs, elevation pill and restart, information bar, status bar, keyboard shortcuts.

## Not built or simplified

- No optional system restore point, and no setting for a default report folder.
- Empty states are a line of text and a button, without the icon circle or skeleton loading cards.
- Search is not debounced; there are no per-column filters.
- Message boxes, the folder picker and some check boxes and radio buttons use the Windows look.
- Health details open in a dialog, not in the right-hand inspector.
- Toast notifications are replaced by the information bar, which has one style for all severities.
- Screen-reader behaviour, 125-200% scaling and high contrast have not been checked by hand.
