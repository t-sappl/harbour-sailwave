// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0

// Entry of the main settings page that opens a sub-page (as in Sailcast):
// icon, title and a one-line summary of the current values below it, with a
// subtle arrow (PageArrow) as on the other rows that open a page.
BackgroundItem {
    id: root

    property alias title: titleLabel.text
    // Theme icon name ("icon-m-sync"), empty: none
    property string icon: ""
    // The summary as parts in the order of importance: always one line, parts
    // are left out from the end until it fits at any text size
    property var summaryParts: []
    property string shownSummary: ""
    property url target

    width: parent ? parent.width : Screen.width
    height: Math.max(Theme.itemSizeMedium, textColumn.height + 2 * Theme.paddingMedium)
    onClicked: if (target.toString() !== "") pageStack.push(target)

    function fitSummary() {
        var parts = summaryParts.filter(function(p) { return p !== "" })
        var text = parts.join(" · ")
        var room = textColumn.width
        if (room > 0) {
            for (var n = parts.length; n >= 1; --n) {
                text = parts.slice(0, n).join(" · ")
                measure.text = text
                if (measure.implicitWidth <= room) {
                    break
                }
            }
        }
        shownSummary = text
    }
    onSummaryPartsChanged: fitSummary()
    Component.onCompleted: fitSummary()

    // Measures a candidate line (never shown)
    Label {
        id: measure
        visible: false
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        font.pixelSize: Theme.fontSizeExtraSmall
    }

    Image {
        id: iconImage
        visible: root.icon !== ""
        anchors {
            left: parent.left
            leftMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        width: Theme.iconSizeMedium
        height: width
        sourceSize.width: width
        sourceSize.height: height
        source: visible ? "image://theme/" + root.icon + "?"
                          + (root.highlighted ? Theme.highlightColor : Theme.secondaryColor)
                        : ""
    }

    Column {
        id: textColumn
        anchors {
            left: iconImage.visible ? iconImage.right : parent.left
            leftMargin: iconImage.visible ? Theme.paddingLarge : Theme.horizontalPageMargin
            right: parent.right
            // Room for the arrow
            rightMargin: Theme.horizontalPageMargin + Theme.paddingLarge * 2
            verticalCenter: parent.verticalCenter
        }
        onWidthChanged: root.fitSummary()
        Label {
            id: titleLabel
            width: parent.width
            wrapMode: Text.Wrap
            color: root.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            id: summaryLabel
            width: parent.width
            textFormat: Text.PlainText
            text: root.shownSummary
            visible: text !== ""
            // Only a single part that is too long by itself wraps
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeExtraSmall
            color: root.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
        }
    }

    PageArrow {}
}
