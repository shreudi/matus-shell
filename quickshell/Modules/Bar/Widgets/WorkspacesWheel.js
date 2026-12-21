// Numeric value of a workspace name, NaN for named (non-numeric) workspaces.
// Workspace name is Hyprland's canonical identifier — ids are stale after
// renames and negative for named workspaces, so everything keys off names.
function wsNumber(wsName) {
  return parseInt(wsName, 10);
}

// Returns the next visible workspace to activate based on scroll direction,
// or null if no switch should occur. Visible = numbered workspace that is
// active or occupied; ordered by number, wraps around.
function nextVisibleWorkspace(allWorkspaces, delta) {
  const visible = [];
  for (let i = 0; i < allWorkspaces.length; ++i) {
    const ws = allWorkspaces[i];
    if (
      !isNaN(wsNumber(ws.name)) &&
      (ws.active || (ws.toplevels?.values?.length ?? 0) > 0)
    )
      visible.push(ws);
  }
  if (visible.length === 0) return null;

  visible.sort((a, b) => wsNumber(a.name) - wsNumber(b.name));

  const idx = visible.findIndex((ws) => ws.focused);
  if (idx === -1) return null;

  const nextIdx =
    delta > 0
      ? (idx - 1 + visible.length) % visible.length
      : (idx + 1) % visible.length;
  return visible[nextIdx];
}

// Returns the numbered workspace name adjacent to the focused one in scroll
// direction, or null if the focused workspace is not numbered. Unbounded
// upward — the widget wraps display positions via its pager offset.
function nextSequentialWorkspaceName(allWorkspaces, delta) {
  const focused = allWorkspaces.find((ws) => ws.focused);
  if (!focused) return null;

  const number = wsNumber(focused.name);
  if (isNaN(number)) return null;

  return String(Math.max(1, number + (delta < 0 ? 1 : -1)));
}
