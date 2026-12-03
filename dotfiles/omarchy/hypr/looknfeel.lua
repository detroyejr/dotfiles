hl.config({
  general = {
    -- No gaps between windows or borders.
    gaps_in = 5,
    gaps_out = 5,
    border_size = 0,
    allow_tearing = false,

    -- Change to niri-like side-scrolling layout.
    layout = "scrolling",
  },
})

-- The animations master switch must read on: owed plays its theme loops and
-- Omarchy stages its login and switch intros only while animations:enabled
-- is true, and the omarchy shell keys its reduce-motion mode off it too.
-- Disable Hyprland's animation leaves instead, so nothing but the owe
-- background moves.
hl.config({
  animations = {
    enabled = true,
  },
})

hl.animation({ leaf = "global", enabled = false })
