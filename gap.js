// Shared by AiTerm.qml and AiTermSettings.qml, so the window and the settings
// slider start from the same gap.
//
// The popout gap DMS uses (DPopoutHost._popupGapValue): from the settings of
// the bar on this screen edge, else of the primary bar (popup gaps: auto =
// the bar spacing, at least 4; or the manual value). With a screen, only bars
// shown on that screen count; without one (the settings page), any bar on that
// edge does.
function barGap(settings, atBottom, screen) {
    const pos = atBottom ? settings.Position.Bottom : settings.Position.Top;
    const bar = settings.getBarKindConfigs().find(b => b.enabled && (b.visible ?? true) && b.position === pos
                                                    && (!screen || settings.barConfigCoversScreen(b, screen)))
                ?? settings.getPrimaryBarConfig();
    if (!bar)
        return 4;
    return Math.round((bar.popupGapsAuto ?? true) ? Math.max(4, bar.spacing ?? 4) : (bar.popupGapsManual ?? 4));
}
