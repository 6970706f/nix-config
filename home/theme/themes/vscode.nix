# VS Code side of the themes: the settings the vscode adapter writes for each mode.
# Dark is Pitch Black as it ships (already pure black); light is the built-in Light Modern
# with its interface greys replaced by the light palette. Syntax colors stay the theme's.
{ lib, palettes }:

let
  paint = color: keys: lib.genAttrs keys (_: color);

  lightModern =
    let
      p = palettes.light;
    in
    paint p.background [
      "editor.background"
      "editorGutter.background"
      "editorStickyScroll.background"
      "editorGroupHeader.tabsBackground"
      "editorGroupHeader.noTabsBackground"
      "editorWidget.background"
      "editorHoverWidget.background"
      "editorSuggestWidget.background"
      "breadcrumb.background"
      "tab.activeBackground"
      "tab.inactiveBackground"
      "tab.unfocusedActiveBackground"
      "tab.unfocusedInactiveBackground"
      "sideBar.background"
      "sideBarSectionHeader.background"
      "sideBarStickyScroll.background"
      "activityBar.background"
      "titleBar.activeBackground"
      "titleBar.inactiveBackground"
      "statusBar.background"
      "statusBar.noFolderBackground"
      "panel.background"
      "panelStickyScroll.background"
      "terminal.background"
      "input.background"
      "dropdown.background"
      "quickInput.background"
      "menu.background"
      "notifications.background"
      "notificationCenterHeader.background"
      "peekViewEditor.background"
      "peekViewResult.background"
      "peekViewTitle.background"
      "debugToolBar.background"
      "welcomePage.background"
    ]
    // paint p.text [
      "foreground"
      "icon.foreground"
      "editor.foreground"
      "editorLineNumber.activeForeground"
      "tab.activeForeground"
      "sideBar.foreground"
      "sideBarTitle.foreground"
      "sideBarSectionHeader.foreground"
      "activityBar.foreground"
      "titleBar.activeForeground"
      "statusBar.foreground"
      "panelTitle.activeForeground"
      "terminal.foreground"
      "input.foreground"
      "dropdown.foreground"
      "quickInput.foreground"
      "menu.foreground"
      "editorWidget.foreground"
      "list.activeSelectionForeground"
      "list.inactiveSelectionForeground"
      "list.hoverForeground"
    ]
    // paint p.secondaryText [
      "descriptionForeground"
      "tab.inactiveForeground"
      "tab.unfocusedActiveForeground"
      "activityBar.inactiveForeground"
      "titleBar.inactiveForeground"
      "panelTitle.inactiveForeground"
      "breadcrumb.foreground"
      "input.placeholderForeground"
      "button.hoverBackground"
    ]
    // paint p.mutedText [
      "disabledForeground"
      "editorLineNumber.foreground"
      "tab.unfocusedInactiveForeground"
    ]
    // paint p.border [
      "widget.border"
      "sideBar.border"
      "sideBarSectionHeader.border"
      "activityBar.border"
      "titleBar.border"
      "statusBar.border"
      "panel.border"
      "panelSection.border"
      "tab.border"
      "editorGroup.border"
      "editorGroupHeader.tabsBorder"
      "editorWidget.border"
      "input.border"
      "dropdown.border"
      "checkbox.border"
      "menu.border"
      "notifications.border"
      "tree.indentGuidesStroke"
      "editorIndentGuide.background1"
    ]
    // paint p.hover [
      "list.hoverBackground"
      "toolbar.hoverBackground"
      "tab.hoverBackground"
      "editor.lineHighlightBackground"
    ]
    // paint p.selected [
      "list.activeSelectionBackground"
      "list.inactiveSelectionBackground"
      "quickInputList.focusBackground"
      "menu.selectionBackground"
      "editor.selectionBackground"
    ]
    // paint p.accent [
      "focusBorder"
      "button.background"
      "badge.background"
      "activityBarBadge.background"
      "progressBar.background"
      "tab.activeBorderTop"
      "panelTitle.activeBorder"
      "activityBar.activeBorder"
      "editorCursor.foreground"
      "textLink.foreground"
      "textLink.activeForeground"
      "list.highlightForeground"
    ]
    // paint p.accentText [
      "button.foreground"
      "badge.foreground"
      "activityBarBadge.foreground"
    ]
    // paint p.error [ "errorForeground" ];

  # the same in both modes: the overrides only apply while Light Modern is active
  colorCustomizations = {
    "[Light Modern]" = lightModern;
  };
in
{
  dark = {
    "workbench.colorTheme" = "Pitch Black";
    "workbench.colorCustomizations" = colorCustomizations;
  };
  light = {
    "workbench.colorTheme" = "Light Modern";
    "workbench.colorCustomizations" = colorCustomizations;
  };
}
