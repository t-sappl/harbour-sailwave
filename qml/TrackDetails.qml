// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import "TrackText.js" as TrackText

// Second line of a track: "Artist · Genre · Time". Without the genre when the
// line is too long, so the time stays readable next to a long artist.
Label {
    id: details

    property string artist: ""
    property string genre: ""
    property string when: ""

    readonly property string fullText: TrackText.details(artist, genre, when)

    textFormat: Text.PlainText
    text: genre.length > 0 && width > 0 && fullMetrics.advanceWidth > width
          ? TrackText.details(artist, "", when) : fullText
    color: Theme.secondaryColor
    font.pixelSize: Theme.fontSizeExtraSmall
    truncationMode: TruncationMode.Fade

    TextMetrics {
        id: fullMetrics
        font: details.font
        text: details.fullText
    }
}
