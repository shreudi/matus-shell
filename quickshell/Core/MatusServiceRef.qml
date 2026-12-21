import QtQuick

// Declarative refcount hold for retain()/release() services.
QtObject {
    required property var service
    property var modules: null
    property bool active: true

    property bool _held: false
    property var _heldService: null

    function _releaseHeld() {
        if (!_held || !_heldService)
            return
        const target = _heldService
        _held = false
        _heldService = null
        modules ? target.release(modules) : target.release()
    }

    function sync(wanted) {
        if (wanted && _held && _heldService === service)
            return
        if (!wanted) {
            _releaseHeld()
            return
        }
        if (_heldService && _heldService !== service)
            _releaseHeld()
        if (!service)
            return
        _held = true
        _heldService = service
        modules ? service.retain(modules) : service.retain()
    }

    onServiceChanged: {
        if (_held && _heldService !== service)
            _releaseHeld()
        sync(active)
    }
    onActiveChanged: sync(active)
    Component.onCompleted: sync(active)
    Component.onDestruction: sync(false)
}
