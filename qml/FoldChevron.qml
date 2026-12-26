// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0

// The handle of a collapsible header, as in Sailcast (FoldHeader): a plain
// "›" in the highlight colour that turns from right (collapsed) to down
// (expanded). Not the theme icon icon-m-right: it has a grey disc.
Label {
    id: chevron

    property bool collapsed: false
    property color tint: Theme.highlightColor

    width: Theme.iconSizeExtraSmall
    horizontalAlignment: Text.AlignHCenter
    text: "›"
    color: tint
    rotation: collapsed ? 0 : 90
    Behavior on rotation { NumberAnimation { duration: 150 } }
}
