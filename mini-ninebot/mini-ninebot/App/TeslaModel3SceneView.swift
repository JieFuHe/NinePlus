import SceneKit
import SwiftUI
import UIKit

enum TeslaWeather: String, CaseIterable, Identifiable {
    case clear
    case rain
    case snow
    case storm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clear: return "晴天"
        case .rain: return "小雨"
        case .snow: return "下雪"
        case .storm: return "暴雨"
        }
    }

    var systemImage: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .rain: return "cloud.rain.fill"
        case .snow: return "snowflake"
        case .storm: return "cloud.bolt.rain.fill"
        }
    }

    var tint: Color {
        switch self {
        case .clear: return Color(red: 0.96, green: 0.72, blue: 0.22)
        case .rain: return Color(red: 0.30, green: 0.68, blue: 1.0)
        case .snow: return Color.white.opacity(0.92)
        case .storm: return Color(red: 0.68, green: 0.53, blue: 1.0)
        }
    }
}

struct TeslaModel3SceneView: UIViewRepresentable {
    var isDriving: Bool
    var isCharging: Bool
    var weather: TeslaWeather

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isUserInteractionEnabled = false
        view.scene = TeslaModel3SceneFactory.makeScene()

        context.coordinator.sceneView = view
        context.coordinator.apply(
            to: view,
            isDriving: isDriving,
            isCharging: isCharging,
            reduceMotion: accessibilityReduceMotion
        )
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.apply(
            to: view,
            isDriving: isDriving,
            isCharging: isCharging,
            reduceMotion: accessibilityReduceMotion
        )
    }

    final class Coordinator: NSObject {
        weak var sceneView: SCNView?
        private var lastAnimationKey = ""

        func apply(to view: SCNView, isDriving: Bool, isCharging: Bool, reduceMotion: Bool) {
            guard let scene = view.scene,
                  let car = scene.rootNode.childNode(withName: "teslaModel3", recursively: true) else {
                return
            }

            let animationKey = "\(isDriving)-\(isCharging)-\(reduceMotion)"
            guard animationKey != lastAnimationKey else { return }
            lastAnimationKey = animationKey

            car.removeAction(forKey: "turntable")
            car.removeAction(forKey: "hover")
            car.removeAction(forKey: "chargeGlow")

            if !reduceMotion {
                let turntable = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: isDriving ? 12 : 20)
                car.runAction(.repeatForever(turntable), forKey: "turntable")

                let hover = SCNAction.sequence([
                    .moveBy(x: 0, y: isDriving ? 0.035 : 0.018, z: 0, duration: isDriving ? 0.55 : 1.4),
                    .moveBy(x: 0, y: isDriving ? -0.035 : -0.018, z: 0, duration: isDriving ? 0.55 : 1.4)
                ])
                car.runAction(.repeatForever(hover), forKey: "hover")
            }

            if isCharging && !reduceMotion,
               let glow = car.childNode(withName: "chargingGlow", recursively: true) {
                let pulse = SCNAction.sequence([
                    .fadeOpacity(to: 0.9, duration: 0.7),
                    .fadeOpacity(to: 0.25, duration: 0.7)
                ])
                glow.runAction(.repeatForever(pulse), forKey: "chargeGlow")
            }
        }
    }
}

struct TeslaWeatherOverlay: View {
    let weather: TeslaWeather

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    var body: some View {
        ZStack {
            if weather == .storm {
                LinearGradient(
                    colors: [Color.indigo.opacity(0.12), .clear, Color.black.opacity(0.22)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            if weather == .rain || weather == .storm || weather == .snow {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        drawWeather(
                            in: &context,
                            size: size,
                            date: timeline.date,
                            animated: !accessibilityReduceMotion
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func drawWeather(in context: inout GraphicsContext, size: CGSize, date: Date, animated: Bool) {
        let time = animated ? date.timeIntervalSinceReferenceDate : 0

        switch weather {
        case .clear:
            break
        case .rain, .storm:
            let count = weather == .storm ? 72 : 48
            for index in 0..<count {
                let seed = Double((index * 47) % 101) / 100
                let x = CGFloat((index * 71) % 100) / 100 * size.width
                let travel = (time * (weather == .storm ? 220 : 150) + seed * size.height * 1.7)
                    .truncatingRemainder(dividingBy: size.height + 80)
                let y = CGFloat(travel) - 42
                let length = weather == .storm ? 42.0 : 31.0
                var path = Path()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x - 15, y: y + length))
                context.stroke(
                    path,
                    with: .color(Color.white.opacity(weather == .storm ? 0.24 : 0.16)),
                    lineWidth: weather == .storm ? 1.25 : 0.9
                )
            }
        case .snow:
            for index in 0..<28 {
                let seed = Double((index * 37) % 101) / 100
                let x = CGFloat((index * 61) % 100) / 100 * size.width
                let travel = (time * (22 + seed * 20) + seed * size.height * 1.5)
                    .truncatingRemainder(dividingBy: size.height + 30)
                let y = CGFloat(travel) - 16
                let sizeValue = CGFloat(2 + (index % 3))
                let rect = CGRect(x: x, y: y, width: sizeValue, height: sizeValue)
                context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.65)))
            }
        }
    }
}

private enum TeslaModel3SceneFactory {
    private struct Section {
        let x: Float
        let width: Float
        let top: Float
    }

    static func makeScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.fogStartDistance = 8
        scene.fogEndDistance = 16
        scene.fogColor = UIColor(red: 0.015, green: 0.02, blue: 0.045, alpha: 1)
        scene.lightingEnvironment.contents = UIColor(red: 0.055, green: 0.075, blue: 0.14, alpha: 1)
        scene.lightingEnvironment.intensity = 0.42

        let car = SCNNode()
        car.name = "teslaModel3"
        car.position = SCNVector3(0, 0.23, 0)
        car.scale = SCNVector3(1.08, 1.08, 1.08)
        car.eulerAngles.y = -0.16
        scene.rootNode.addChildNode(car)

        let bodyMaterial = material(
            color: UIColor(red: 0.84, green: 0.025, blue: 0.075, alpha: 1),
            roughness: 0.17,
            metalness: 0.68
        )
        let bodyHighlightMaterial = material(
            color: UIColor(red: 0.98, green: 0.055, blue: 0.10, alpha: 1),
            roughness: 0.14,
            metalness: 0.62
        )
        let glassMaterial = material(
            color: UIColor(red: 0.006, green: 0.014, blue: 0.028, alpha: 1),
            roughness: 0.08,
            metalness: 0.82
        )
        let tireMaterial = material(color: UIColor(white: 0.008, alpha: 1), roughness: 0.86, metalness: 0.02)
        let rimMaterial = material(color: UIColor(red: 0.28, green: 0.31, blue: 0.36, alpha: 1), roughness: 0.22, metalness: 0.94)
        let rimDarkMaterial = material(color: UIColor(red: 0.035, green: 0.045, blue: 0.06, alpha: 1), roughness: 0.32, metalness: 0.88)
        let headlightMaterial = material(
            color: UIColor(red: 0.72, green: 0.92, blue: 1, alpha: 1),
            roughness: 0.08,
            metalness: 0.12,
            emission: UIColor(red: 0.33, green: 0.80, blue: 1, alpha: 1)
        )
        let tailMaterial = material(
            color: UIColor(red: 0.95, green: 0.018, blue: 0.025, alpha: 1),
            roughness: 0.12,
            metalness: 0.25,
            emission: UIColor(red: 0.72, green: 0.006, blue: 0.012, alpha: 1)
        )

        let hullSections = [
            Section(x: -1.96, width: 0.56, top: 0.72),
            Section(x: -1.78, width: 0.88, top: 0.80),
            Section(x: -1.18, width: 0.98, top: 0.82),
            Section(x: -0.20, width: 1.00, top: 0.81),
            Section(x: 0.76, width: 0.98, top: 0.82),
            Section(x: 1.48, width: 0.87, top: 0.80),
            Section(x: 1.88, width: 0.58, top: 0.73)
        ]
        let hull = makeMeshNode(
            rings: hullSections.map { hullRing(for: $0) },
            material: bodyMaterial,
            name: "bodyShell"
        )
        car.addChildNode(hull)

        let cabinSections = [
            Section(x: -1.27, width: 0.66, top: 0.94),
            Section(x: -1.00, width: 0.80, top: 1.30),
            Section(x: -0.42, width: 0.84, top: 1.53),
            Section(x: 0.34, width: 0.83, top: 1.55),
            Section(x: 0.88, width: 0.76, top: 1.36),
            Section(x: 1.20, width: 0.60, top: 0.98)
        ]
        let cabin = makeMeshNode(
            rings: cabinSections.map { cabinRing(for: $0) },
            material: bodyMaterial,
            name: "cabinShell"
        )
        car.addChildNode(cabin)

        addGlassSide(to: car, z: 0.855, material: glassMaterial)
        addGlassSide(to: car, z: -0.89, material: glassMaterial)

        let roofGlass = SCNBox(width: 1.62, height: 0.035, length: 1.27, chamferRadius: 0.24)
        roofGlass.firstMaterial = glassMaterial
        let roofGlassNode = SCNNode(geometry: roofGlass)
        roofGlassNode.name = "panoramicGlassRoof"
        roofGlassNode.position = SCNVector3(-0.08, 1.545, 0)
        car.addChildNode(roofGlassNode)

        addPillar(to: car, x: -0.95, y: 1.19, angle: -0.28, material: bodyHighlightMaterial)
        addPillar(to: car, x: -0.13, y: 1.34, angle: 0.02, material: bodyHighlightMaterial)
        addPillar(to: car, x: 0.78, y: 1.20, angle: 0.46, material: bodyHighlightMaterial)

        let lowerSkirt = SCNBox(width: 2.75, height: 0.11, length: 1.72, chamferRadius: 0.05)
        lowerSkirt.firstMaterial = rimDarkMaterial
        let skirtNode = SCNNode(geometry: lowerSkirt)
        skirtNode.position = SCNVector3(-0.02, 0.43, 0)
        car.addChildNode(skirtNode)

        let frontBumper = SCNBox(width: 0.28, height: 0.18, length: 1.34, chamferRadius: 0.08)
        frontBumper.firstMaterial = bodyHighlightMaterial
        let bumperNode = SCNNode(geometry: frontBumper)
        bumperNode.position = SCNVector3(1.79, 0.51, 0)
        car.addChildNode(bumperNode)

        addWheel(to: car, x: -1.18, z: -0.88, tireMaterial: tireMaterial, rimMaterial: rimMaterial, rimDarkMaterial: rimDarkMaterial)
        addWheel(to: car, x: 1.20, z: -0.88, tireMaterial: tireMaterial, rimMaterial: rimMaterial, rimDarkMaterial: rimDarkMaterial)
        addWheel(to: car, x: -1.18, z: 0.88, tireMaterial: tireMaterial, rimMaterial: rimMaterial, rimDarkMaterial: rimDarkMaterial)
        addWheel(to: car, x: 1.20, z: 0.88, tireMaterial: tireMaterial, rimMaterial: rimMaterial, rimDarkMaterial: rimDarkMaterial)

        addLight(to: car, x: 1.83, z: -0.44, material: headlightMaterial, name: "headlight")
        addLight(to: car, x: 1.83, z: 0.44, material: headlightMaterial, name: "headlight")
        addLight(to: car, x: -1.84, z: -0.45, material: tailMaterial, name: "taillight")
        addLight(to: car, x: -1.84, z: 0.45, material: tailMaterial, name: "taillight")

        let underGlow = SCNPlane(width: 3.65, height: 1.65)
        underGlow.firstMaterial = material(
            color: UIColor(red: 0.54, green: 0.008, blue: 0.035, alpha: 0.22),
            roughness: 0.95,
            metalness: 0,
            emission: UIColor(red: 0.48, green: 0.006, blue: 0.026, alpha: 0.25)
        )
        let glowNode = SCNNode(geometry: underGlow)
        glowNode.name = "chargingGlow"
        glowNode.position = SCNVector3(0, 0.22, 0)
        glowNode.rotation = SCNVector4(1, 0, 0, -Float.pi / 2)
        glowNode.opacity = 0.18
        car.addChildNode(glowNode)

        let floorMaterial = material(color: UIColor(red: 0.012, green: 0.018, blue: 0.038, alpha: 1), roughness: 0.20, metalness: 0.28)
        let floor = SCNPlane(width: 10, height: 8)
        floor.firstMaterial = floorMaterial
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, 0.20, 0)
        floorNode.rotation = SCNVector4(1, 0, 0, -Float.pi / 2)
        scene.rootNode.addChildNode(floorNode)

        addWetReflection(to: scene, color: UIColor(red: 0.52, green: 0.015, blue: 0.045, alpha: 0.26), width: 4.1, height: 1.55, position: SCNVector3(-0.10, 0.208, 0))
        addWetReflection(to: scene, color: UIColor(red: 0.04, green: 0.16, blue: 0.42, alpha: 0.18), width: 3.1, height: 1.05, position: SCNVector3(1.05, 0.211, 0.42))

        let camera = SCNCamera()
        camera.fieldOfView = 25
        camera.wantsHDR = true
        camera.exposureOffset = -0.35
        let cameraNode = SCNNode()
        cameraNode.name = "camera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(4.75, 2.18, 5.85)
        let lookAt = SCNLookAtConstraint(target: car)
        lookAt.isGimbalLockEnabled = true
        cameraNode.constraints = [lookAt]
        scene.rootNode.addChildNode(cameraNode)

        let keyLight = SCNLight()
        keyLight.type = .area
        keyLight.color = UIColor(white: 1, alpha: 1)
        keyLight.intensity = 940
        let keyLightNode = SCNNode()
        keyLightNode.light = keyLight
        keyLightNode.position = SCNVector3(2.8, 4.8, 4.5)
        let keyLightLookAt = SCNLookAtConstraint(target: car)
        keyLightLookAt.isGimbalLockEnabled = true
        keyLightNode.constraints = [keyLightLookAt]
        scene.rootNode.addChildNode(keyLightNode)

        let fillLight = SCNLight()
        fillLight.type = .omni
        fillLight.color = UIColor(red: 0.10, green: 0.25, blue: 0.72, alpha: 1)
        fillLight.intensity = 300
        let fillNode = SCNNode()
        fillNode.light = fillLight
        fillNode.position = SCNVector3(-3.5, 1.6, 3.0)
        scene.rootNode.addChildNode(fillNode)

        let rimLight = SCNLight()
        rimLight.type = .omni
        rimLight.color = UIColor(red: 0.90, green: 0.025, blue: 0.055, alpha: 1)
        rimLight.intensity = 420
        let rimNode = SCNNode()
        rimNode.light = rimLight
        rimNode.position = SCNVector3(-3.5, 2.2, -3.7)
        scene.rootNode.addChildNode(rimNode)

        return scene
    }

    private static func hullRing(for section: Section) -> [SCNVector3] {
        let x = section.x
        let w = section.width
        return [
            SCNVector3(x, 0.36, -w * 0.62),
            SCNVector3(x, 0.36, w * 0.62),
            SCNVector3(x, 0.48, w),
            SCNVector3(x, 0.67, w * 1.04),
            SCNVector3(x, section.top, w * 0.78),
            SCNVector3(x, section.top, -w * 0.78),
            SCNVector3(x, 0.67, -w * 1.04),
            SCNVector3(x, 0.48, -w)
        ]
    }

    private static func cabinRing(for section: Section) -> [SCNVector3] {
        let x = section.x
        let w = section.width
        let base: Float = 0.76
        let shoulder = section.top - 0.12
        return [
            SCNVector3(x, base, -w * 0.66),
            SCNVector3(x, base, w * 0.66),
            SCNVector3(x, base + 0.18, w),
            SCNVector3(x, shoulder, w * 0.86),
            SCNVector3(x, section.top, w * 0.42),
            SCNVector3(x, section.top, -w * 0.42),
            SCNVector3(x, shoulder, -w * 0.86),
            SCNVector3(x, base + 0.18, -w)
        ]
    }

    private static func makeMeshNode(rings: [[SCNVector3]], material: SCNMaterial, name: String) -> SCNNode {
        guard let vertexCount = rings.first?.count, rings.count > 1 else {
            return SCNNode()
        }

        let vertices = rings.flatMap { $0 }
        var indices: [Int32] = []
        for ring in 0..<(rings.count - 1) {
            let start = ring * vertexCount
            let next = (ring + 1) * vertexCount
            for point in 0..<vertexCount {
                let nextPoint = (point + 1) % vertexCount
                indices.append(contentsOf: [
                    Int32(start + point), Int32(next + point), Int32(start + nextPoint),
                    Int32(start + nextPoint), Int32(next + point), Int32(next + nextPoint)
                ])
            }
        }

        let first = 0
        for point in 1..<(vertexCount - 1) {
            indices.append(contentsOf: [Int32(first), Int32(point + 1), Int32(point)])
        }

        let last = (rings.count - 1) * vertexCount
        for point in 1..<(vertexCount - 1) {
            indices.append(contentsOf: [Int32(last), Int32(last + point), Int32(last + point + 1)])
        }

        let source = SCNGeometrySource(vertices: vertices)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [source], elements: [element])
        geometry.firstMaterial = material
        let node = SCNNode(geometry: geometry)
        node.name = name
        return node
    }

    private static func addGlassSide(to car: SCNNode, z: Float, material: SCNMaterial) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: -1.16, y: 0.86))
        path.addLine(to: CGPoint(x: -0.94, y: 1.25))
        path.addCurve(to: CGPoint(x: -0.36, y: 1.47), controlPoint1: CGPoint(x: -0.74, y: 1.40), controlPoint2: CGPoint(x: -0.55, y: 1.48))
        path.addCurve(to: CGPoint(x: 0.54, y: 1.43), controlPoint1: CGPoint(x: 0.02, y: 1.49), controlPoint2: CGPoint(x: 0.32, y: 1.47))
        path.addLine(to: CGPoint(x: 1.08, y: 1.04))
        path.addLine(to: CGPoint(x: 1.10, y: 0.86))
        path.close()

        let glass = SCNShape(path: path, extrusionDepth: 0.034)
        glass.chamferRadius = 0.025
        glass.firstMaterial = material
        let node = SCNNode(geometry: glass)
        node.name = z > 0 ? "driverSideGlass" : "passengerSideGlass"
        node.position = SCNVector3(0, 0, z)
        car.addChildNode(node)
    }

    private static func addPillar(to car: SCNNode, x: Float, y: Float, angle: Float, material: SCNMaterial) {
        let pillar = SCNBox(width: 0.045, height: 0.44, length: 0.038, chamferRadius: 0.018)
        pillar.firstMaterial = material
        for z: Float in [-0.91, 0.87] {
            let node = SCNNode(geometry: pillar)
            node.position = SCNVector3(x, y, z)
            node.eulerAngles.z = angle
            car.addChildNode(node)
        }
    }

    private static func addWheel(to car: SCNNode, x: Float, z: Float, tireMaterial: SCNMaterial, rimMaterial: SCNMaterial, rimDarkMaterial: SCNMaterial) {
        let tire = SCNTorus(ringRadius: 0.275, pipeRadius: 0.105)
        tire.firstMaterial = tireMaterial
        let tireNode = SCNNode(geometry: tire)
        tireNode.position = SCNVector3(x, 0.47, z)
        tireNode.eulerAngles.x = Float.pi / 2
        car.addChildNode(tireNode)

        let rim = SCNCylinder(radius: 0.225, height: 0.065)
        rim.firstMaterial = rimDarkMaterial
        let rimNode = SCNNode(geometry: rim)
        let faceZ = z > 0 ? z + 0.095 : z - 0.095
        rimNode.position = SCNVector3(x, 0.47, faceZ)
        rimNode.eulerAngles.x = Float.pi / 2
        car.addChildNode(rimNode)

        let hub = SCNCylinder(radius: 0.07, height: 0.078)
        hub.firstMaterial = rimMaterial
        let hubNode = SCNNode(geometry: hub)
        hubNode.position = SCNVector3(x, 0.47, faceZ + (z > 0 ? 0.035 : -0.035))
        hubNode.eulerAngles.x = Float.pi / 2
        car.addChildNode(hubNode)

        for spokeIndex in 0..<5 {
            let spoke = SCNBox(width: 0.036, height: 0.27, length: 0.028, chamferRadius: 0.012)
            spoke.firstMaterial = rimMaterial
            let spokeNode = SCNNode(geometry: spoke)
            spokeNode.position = SCNVector3(x, 0.47, faceZ + (z > 0 ? 0.034 : -0.034))
            spokeNode.eulerAngles.z = Float(spokeIndex) * (2 * Float.pi / 5) + 0.18
            car.addChildNode(spokeNode)
        }
    }

    private static func addLight(to car: SCNNode, x: Float, z: Float, material: SCNMaterial, name: String) {
        let light = SCNBox(width: 0.18, height: 0.055, length: 0.34, chamferRadius: 0.028)
        light.firstMaterial = material
        let node = SCNNode(geometry: light)
        node.name = name
        node.position = SCNVector3(x, 0.73, z)
        car.addChildNode(node)
    }

    private static func addWetReflection(to scene: SCNScene, color: UIColor, width: CGFloat, height: CGFloat, position: SCNVector3) {
        let reflection = SCNPlane(width: width, height: height)
        reflection.firstMaterial = material(color: color, roughness: 0.22, metalness: 0.08, emission: color.withAlphaComponent(0.08))
        let node = SCNNode(geometry: reflection)
        node.position = position
        node.rotation = SCNVector4(1, 0, 0, -Float.pi / 2)
        scene.rootNode.addChildNode(node)
    }

    private static func material(color: UIColor, roughness: CGFloat, metalness: CGFloat, emission: UIColor? = nil) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        material.isDoubleSided = true
        if let emission {
            material.emission.contents = emission
        }
        return material
    }
}
