import Quickshell.Io

// Shared JsonObject base for styleable background widget config nodes
JsonObject {
    property string style: "material"

    property JsonObject border: JsonObject {
        property bool enabled: false
        property int width: 2
        property real opacity: 0.3
        property string color: "primary"
    }

    property JsonObject liquidGlass: JsonObject {
        property string preset: "liquid"
        property bool rimEnabled: true
        property string rimStyle: "specular"
        property int rimWidth: 1
        property real rimStrength: 1.0
        property string rimColor: "white"
    }
}
