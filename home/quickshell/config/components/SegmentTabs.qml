import QtQuick

// The tabs of a page: a Segmented that fills the width.
Segmented {
    property alias tabs: tabBar.options

    id: tabBar
    width: parent ? parent.width : 0
    stretched: true
}
