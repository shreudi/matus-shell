// Wrapper around qt6-m3shapes adding string-name shape lookup.

import QtQuick
import M3Shapes as M3

M3.MaterialShape {
    property string shapeString

    readonly property var shapeMap: ({
            "Circle": M3.MaterialShape.Shape.Circle,
            "Square": M3.MaterialShape.Shape.Square,
            "Slanted": M3.MaterialShape.Shape.Slanted,
            "Arch": M3.MaterialShape.Shape.Arch,
            "Fan": M3.MaterialShape.Shape.Fan,
            "Arrow": M3.MaterialShape.Shape.Arrow,
            "SemiCircle": M3.MaterialShape.Shape.SemiCircle,
            "Oval": M3.MaterialShape.Shape.Oval,
            "Pill": M3.MaterialShape.Shape.Pill,
            "Triangle": M3.MaterialShape.Shape.Triangle,
            "Diamond": M3.MaterialShape.Shape.Diamond,
            "ClamShell": M3.MaterialShape.Shape.ClamShell,
            "Pentagon": M3.MaterialShape.Shape.Pentagon,
            "Gem": M3.MaterialShape.Shape.Gem,
            "Sunny": M3.MaterialShape.Shape.Sunny,
            "VerySunny": M3.MaterialShape.Shape.VerySunny,
            "Cookie4Sided": M3.MaterialShape.Shape.Cookie4Sided,
            "Cookie6Sided": M3.MaterialShape.Shape.Cookie6Sided,
            "Cookie7Sided": M3.MaterialShape.Shape.Cookie7Sided,
            "Cookie9Sided": M3.MaterialShape.Shape.Cookie9Sided,
            "Cookie12Sided": M3.MaterialShape.Shape.Cookie12Sided,
            "Ghostish": M3.MaterialShape.Shape.Ghostish,
            "Clover4Leaf": M3.MaterialShape.Shape.Clover4Leaf,
            "Clover8Leaf": M3.MaterialShape.Shape.Clover8Leaf,
            "Burst": M3.MaterialShape.Shape.Burst,
            "SoftBurst": M3.MaterialShape.Shape.SoftBurst,
            "Boom": M3.MaterialShape.Shape.Boom,
            "SoftBoom": M3.MaterialShape.Shape.SoftBoom,
            "Flower": M3.MaterialShape.Shape.Flower,
            "Puffy": M3.MaterialShape.Shape.Puffy,
            "PuffyDiamond": M3.MaterialShape.Shape.PuffyDiamond,
            "PixelCircle": M3.MaterialShape.Shape.PixelCircle,
            "PixelTriangle": M3.MaterialShape.Shape.PixelTriangle,
            "Bun": M3.MaterialShape.Shape.Bun,
            "Heart": M3.MaterialShape.Shape.Heart
        })

    function getShape(str) {
        return shapeMap[str] !== undefined ? shapeMap[str] : M3.MaterialShape.Shape.Circle
    }

    Component.onCompleted: {
        if (shapeString)
            shape = getShape(shapeString)
    }

    onShapeStringChanged: {
        if (!shapeString)
            return
        shape = getShape(shapeString)
    }
}
