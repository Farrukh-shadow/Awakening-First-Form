# Hotfix v0.4.1

Fixed a GDScript parser error in `scripts/player.gd` inside `_unhandled_input()`.

The `return` following the `match key:` branches was indented as if it were another match pattern. It is now dedented to the surrounding key-event `if` block. Number-key skills (1, 2, 3) still work, and mouse attacks are still processed for non-skill input events.

No gameplay balance, assets, scenes, or save-data format were changed.
