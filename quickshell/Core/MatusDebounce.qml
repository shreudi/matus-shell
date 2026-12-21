import QtQuick

Timer {
    id: root

    function schedule() {
        restart()
    }

    interval: 300
    repeat: false
}
