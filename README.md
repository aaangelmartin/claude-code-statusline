# Claude Code — two-column status line

A clean, width-aware status line for [Claude Code](https://claude.com/claude-code).
Two columns pinned to each side, with the gap computed from the real terminal
width so **nothing ever overflows or gets clipped** — at any window size.

```
~  Opus 4.8 (1M context) high             ctx 16%  5h 39% 0h15m  7d 4% 4d10h
└─ workspace · branch · model · effort ─┘  └────── ctx · 5h · 7d quotas ──────┘
```

- **Left column** (flush left): workspace · git branch · model · effort.
- **Right column** (flush right): context usage · 5-hour quota · 7-day quota,
  each with the time left until it resets.
- **Adaptive**: the layout is recomputed from `$COLUMNS` on every refresh, so it
  fills wide windows and stays tidy on narrow ones.
- **Graceful degradation**: when space is tight (e.g. a long branch on an 80-col
  window) the left column shrinks in priority order — drop `effort`, truncate the
  branch with `…`, drop the model — while the folder and the right column stay.

## Install

Requires [`jq`](https://jqlang.github.io/jq/) (macOS: `brew install jq`).
`git` is optional and only used to show the branch.

```sh
git clone https://github.com/aaangelmartin/claude-code-statusline.git
cd claude-code-statusline
sh install.sh
```

Then **restart Claude Code**.

The installer copies `statusline-command.sh` to `~/.claude/` and adds this to your
`~/.claude/settings.json` (merging with whatever is already there):

```json
{
  "statusLine": {
    "type": "command",
    "command": "sh ~/.claude/statusline-command.sh"
  }
}
```

### Manual install

Copy `statusline-command.sh` to `~/.claude/`, make it executable, and add the
`statusLine` block above to `~/.claude/settings.json`.

## Customizing

- **Margin** — the `CHROME` constant near the top sets how many columns are kept
  free on the right. `CHROME=4` gives a ~2-column margin on both sides. Raise it
  if you ever see a trailing `…`; lower it for a tighter right edge.
- **Segments** — each piece (branch, model, effort, quotas) is built in its own
  small block, so removing or reordering one is a one-line change.

## Notes

- Terminal width comes from `$COLUMNS`, which Claude Code exports to the status
  line command (v2.1.153+).
- The status line refreshes after each assistant message, after `/compact`, and
  on permission/vim-mode changes. It does **not** refresh on terminal resize; add
  `"refreshInterval": 2` to the `statusLine` block if you want it to re-run every
  N seconds while idle.

## License

MIT — see [LICENSE](LICENSE).
