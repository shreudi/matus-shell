pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Core
import qs.Components.Animations
import qs.Modules.Hub

// StackView managing overview and subpages for a single chapter
StackView {
    id: root

    // Chapter slug corresponding to HubRegistry (e.g. "style", "widgets", "bar").
    property string chapterSlug: ""

    readonly property HubState hubState: QsWindow.window?.hubState ?? null
    property string _currentSubSlug: ""
    property int _navDirection: 1

    function openSubPage(slug: string, immediate: bool): void {
        if (root.chapterSlug !== "" && root.hubState && root.hubState.currentChapterSlug !== root.chapterSlug)
            return
        const page = HubRegistry.componentForRoute(slug)
        if (!page) {
            MatusLogger.warn("Hub", "HubStackPage: invalid sub-page route '" + slug + "'")
            root.hubState?.closeSubPage()
            return
        }

        const nextOrder = HubRegistry.subPageIndex(root.chapterSlug, slug)
        const prevOrder = HubRegistry.subPageIndex(root.chapterSlug, root._currentSubSlug)
        root._navDirection = nextOrder >= prevOrder ? 1 : -1
        root._currentSubSlug = slug

        const stackDepth = root.hubState?.subPageStack?.length ?? 1
        const ch = HubRegistry.chapterBySlug(root.chapterSlug)
        const hasOverview = ch?.hasOverview !== false

        if ((hasOverview ? root.depth > 1 : root.depth >= 1) && stackDepth <= 1) {
            // Sibling subpage switch: replace the current subpage directly without flashing home
            replace(page, immediate ? StackView.Immediate : StackView.ReplaceTransition)
        } else {
            // New subpage push from Overview or deeper nested drilldown
            push(page, immediate ? StackView.Immediate : StackView.PushTransition)
        }
    }

    function popToHome(immediate: bool): void {
        if (root.depth > 1) {
            root._currentSubSlug = ""
            root.pop(null, immediate ? StackView.Immediate : StackView.PopTransition)
        }
    }

    function replayFromState(): void {
        if (root.depth > 0 || !root.hubState)
            return
        if (root.chapterSlug !== "" && root.hubState.currentChapterSlug !== root.chapterSlug)
            return
        const ch = HubRegistry.chapterBySlug(root.chapterSlug)
        const hasOverview = ch?.hasOverview !== false
        const stackItems = []
        if (hasOverview) {
            const overviewComp = HubRegistry.componentForRoute(root.chapterSlug)
            if (!overviewComp)
                return
            stackItems.push(overviewComp)
        }
        const stackSlugs = root.hubState.subPageStack ?? []
        for (let i = 0; i < stackSlugs.length; i++) {
            const slug = stackSlugs[i]
            const comp = HubRegistry.componentForRoute(slug)
            if (comp) {
                stackItems.push(comp)
                root._currentSubSlug = slug
            }
        }
        if (stackItems.length === 0) {
            const fallbackSlug = ch?.defaultSubpage || (ch?.subpages?.[0]?.slug ?? root.chapterSlug)
            const fallbackComp = HubRegistry.componentForRoute(fallbackSlug)
            if (!fallbackComp)
                return
            stackItems.push(fallbackComp)
            root._currentSubSlug = fallbackSlug
        }

        if (stackItems.length === 1) {
            push(stackItems[0], StackView.Immediate)
        } else {
            push(stackItems, StackView.Immediate)
        }
    }

    clip: busy

    // Forward/backward navigation: horizontal slide + fade on the Emphasized
    // spline with Material 3 shared-axis offset
    pushEnter: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 0
                to: 1
                type: MatusAnim.Emphasized
            }

            MatusAnim {
                property: "x"
                from: Math.round(32 * Theming.paddingMultiplier)
                to: 0
                type: MatusAnim.Emphasized
            }
        }
    }

    pushExit: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 1
                to: 0
                type: MatusAnim.FastEffects
            }

            MatusAnim {
                property: "x"
                from: 0
                to: -Math.round(24 * Theming.paddingMultiplier)
                type: MatusAnim.FastSpatial
            }
        }
    }

    popEnter: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 0
                to: 1
                type: MatusAnim.Emphasized
            }

            MatusAnim {
                property: "x"
                from: -Math.round(24 * Theming.paddingMultiplier)
                to: 0
                type: MatusAnim.Emphasized
            }
        }
    }

    popExit: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 1
                to: 0
                type: MatusAnim.FastEffects
            }

            MatusAnim {
                property: "x"
                from: 0
                to: Math.round(32 * Theming.paddingMultiplier)
                type: MatusAnim.FastSpatial
            }
        }
    }

    replaceEnter: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 0
                to: 1
                type: MatusAnim.Emphasized
            }

            MatusAnim {
                property: "y"
                from: root._navDirection >= 0 ? Math.round(24 * Theming.paddingMultiplier) : -Math.round(24 * Theming.paddingMultiplier)
                to: 0
                type: MatusAnim.Emphasized
            }
        }
    }

    replaceExit: Transition {
        ParallelAnimation {
            MatusAnim {
                property: "opacity"
                from: 1
                to: 0
                type: MatusAnim.FastEffects
            }

            MatusAnim {
                property: "y"
                from: 0
                to: root._navDirection >= 0 ? -Math.round(18 * Theming.paddingMultiplier) : Math.round(18 * Theming.paddingMultiplier)
                type: MatusAnim.FastSpatial
            }
        }
    }

    Component.onCompleted: root.replayFromState()

    // Window scope can resolve after completion — replay once it does.
    onHubStateChanged: root.replayFromState()

    Connections {
        function onSubPageOpened(slug: string) {
            root.openSubPage(slug, false)
        }

        function onSubPageClosed() {
            if (root.depth > 1) {
                root.pop()
                const stack = root.hubState?.subPageStack
                root._currentSubSlug = (stack && stack.length > 1) ? stack[stack.length - 2] : ""
            } else {
                root._currentSubSlug = ""
            }
        }

        function onSubPagesReset() {
            root.popToHome(false)
        }

        // Ignore navigation while a top-level page swap is in flight
        enabled: !root.hubState?.pageTransitioning && (root.chapterSlug === "" || !root.hubState || root.hubState.currentChapterSlug === root.chapterSlug)
        target: root.hubState
    }
}
