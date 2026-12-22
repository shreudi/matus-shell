pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Services
import qs.Components.Animations
import qs.Components.Buttons
import qs.Components.Inputs
import qs.Components.Overlays

Item {
    id: root

    property var bar: null
    property var targetScreen: null
    property bool isOpen: false

    function open() {
        if (!overlay.active)
            overlay.active = true
        overlay.item.open()
    }

    visible: false

    LazyLoader {
        id: overlay

        active: false

        MatusCenteredModal {
            id: modal

            bar: root.bar
            targetScreen: root.targetScreen
            windowNamespace: "matushell:cc:popup"
            modalWidth: Math.round(380 * Theming.paddingMultiplier)
            modalHeight: modalContent.implicitHeight + Theming.spacingXl * 2
            onCloseRequested: modal.close()
            onCloseFinished: overlay.active = false

            // Mirror open state for entrance anims
            Connections {
                function onIsOpenChanged() {
                    root.isOpen = modal.isOpen
                    countStepper.value = MatusWorldClockService.cities.length
                }

                target: modal
            }

            // Modal body: city slot dropdowns and count stepper
            ColumnLayout {
                id: modalContent

                // Picker dropdown options from the timezone catalog
                readonly property var catalogEntries: MatusWorldClockService.catalog.map(c => ({
                            "label": c.name + " (" + c.region + ")",
                            "value": c.timeZone
                        }))

                anchors.fill: parent
                anchors.margins: Theming.spacingXl
                spacing: Theming.spacingMd

                MatusServiceRef {
                    service: MatusWorldClockService
                }

                Repeater {
                    model: MatusWorldClockService.cities

                    delegate: MatusSearchDropdown {
                        id: citySlot

                        required property int index
                        required property var modelData

                        Layout.fillWidth: true
                        customWidth: modal.modalWidth - Theming.spacingXl * 2
                        entries: modalContent.catalogEntries
                        selectedValue: citySlot.modelData.timeZone
                        promptText: "Choose city"

                        onEntrySelected: entry => {
                            const source = MatusWorldClockService.catalog.find(c => c.timeZone === entry.value)
                            if (source)
                                MatusWorldClockService.assignCity(citySlot.index, source)
                        }

                        transform: Translate {
                            id: slotSlide
                        }

                        RevealAnim {
                            target: citySlot
                            trigger: root.isOpen
                            slide: slotSlide
                            offset: -Math.round(20 * Theming.paddingMultiplier)
                            delayBase: 60 + citySlot.index * 45
                        }
                    }
                }

                RowLayout {
                    id: bottomRow

                    transform: Translate {
                        id: bottomSlide
                    }

                    RevealAnim {
                        target: bottomRow
                        trigger: root.isOpen
                        slide: bottomSlide
                        offset: -Math.round(20 * Theming.paddingMultiplier)
                        delayBase: 60 + MatusWorldClockService.cities.length * 45
                    }

                    MatusStepper {
                        id: countStepper

                        Layout.fillWidth: true
                        from: MatusWorldClockService.minCities
                        to: MatusWorldClockService.maxCities
                        onValueModified: newValue => MatusWorldClockService.setCount(newValue)
                    }
                }
            }
        }
    }
}
