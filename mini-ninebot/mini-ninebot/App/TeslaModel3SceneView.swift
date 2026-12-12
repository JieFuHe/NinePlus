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
            let count = weather == .storm ? 46 : 30
            for index in 0..<count {
                let seed = Double((index * 47) % 101) / 100
                let x = CGFloat((index * 71) % 100) / 100 * size.width
                let travel = (time * (weather == .storm ? 180 : 120) + seed * size.height * 1.7)
                    .truncatingRemainder(dividingBy: size.height + 80)
                let y = CGFloat(travel) - 42
                let length = weather == .storm ? 34.0 : 25.0
                var path = Path()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x - 15, y: y + length))
                context.stroke(
                    path,
                    with: .color(Color.white.opacity(weather == .storm ? 0.20 : 0.14)),
                    lineWidth: weather == .storm ? 1.15 : 0.85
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
    static func makeScene() -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.fogStartDistance = 8
        scene.fogEndDistance = 16
        scene.fogColor = UIColor.black

        let car = SCNNode()
        car.name = "teslaModel3"
        car.position = SCNVector3(0, 0.24, 0)
        car.eulerAngles.y = -0.30
        scene.rootNode.addChildNode(car)

        let bodyMaterial = material(color: UIColor(red: 0.72, green: 0.015, blue: 0.075, alpha: 1), roughness: 0.22, metalness: 0.72)
        let darkMaterial = material(color: UIColor(red: 0.012, green: 0.018, blue: 0.027, alpha: 1), roughness: 0.16, metalness: 0.72)
        let tireMaterial = material(color: UIColor(white: 0.015, alpha: 1), roughness: 0.82, metalness: 0.05)
        let rimMaterial = material(color: UIColor(white: 0.27, alpha: 1), roughness: 0.28, metalness: 0.92)
        let lightMaterial = material(color: UIColor(red: 0.74, green: 0.90, blue: 1, alpha: 1), roughness: 0.1, metalness: 0.15, emission: UIColor(red: 0.35, green: 0.82, blue: 1, alpha: 1))
        let tailMaterial = material(color: UIColor(red: 0.92, green: 0.02, blue: 0.03, alpha: 1), roughness: 0.18, metalness: 0.35, emission: UIColor(red: 0.62, green: 0.01, blue: 0.01, alpha: 1))

        let lowerBody = SCNBox(width: 3.65, height: 0.58, length: 1.55, chamferRadius: 0.22)
        lowerBody.firstMaterial = bodyMaterial
        let bodyNode = SCNNode(geometry: lowerBody)
        bodyNode.name = "body"
        bodyNode.position = SCNVector3(0, 0.60, 0)
        car.addChildNode(bodyNode)

        let hood = SCNBox(width: 1.15, height: 0.16, length: 1.48, chamferRadius: 0.08)
        hood.firstMaterial = bodyMaterial
        let hoodNode = SCNNode(geometry: hood)
        hoodNode.position = SCNVector3(1.18, 0.88, 0)
        hoodNode.eulerAngles.z = -0.06
        car.addChildNode(hoodNode)

        let cabinPath = UIBezierPath()
        cabinPath.move(to: CGPoint(x: -1.22, y: 0))
        cabinPath.addLine(to: CGPoint(x: -0.82, y: 0.50))
        cabinPath.addCurve(to: CGPoint(x: 0.42, y: 0.63), controlPoint1: CGPoint(x: -0.42, y: 0.74), controlPoint2: CGPoint(x: 0.08, y: 0.73))
        cabinPath.addCurve(to: CGPoint(x: 1.12, y: 0.18), controlPoint1: CGPoint(x: 0.82, y: 0.67), controlPoint2: CGPoint(x: 1.02, y: 0.42))
        cabinPath.addLine(to: CGPoint(x: 1.20, y: 0))
        cabinPath.close()
        let cabin = SCNShape(path: cabinPath, extrusionDepth: 1.12)
        cabin.chamferRadius = 0.035
        cabin.firstMaterial = bodyMaterial
        let cabinNode = SCNNode(geometry: cabin)
        cabinNode.position = SCNVector3(-0.02, 0.86, -0.56)
        car.addChildNode(cabinNode)

        let windowPath = UIBezierPath()
        windowPath.move(to: CGPoint(x: -0.92, y: 0.08))
        windowPath.addLine(to: CGPoint(x: -0.64, y: 0.40))
        windowPath.addCurve(to: CGPoint(x: 0.36, y: 0.49), controlPoint1: CGPoint(x: -0.32, y: 0.58), controlPoint2: CGPoint(x: 0.04, y: 0.57))
        windowPath.addLine(to: CGPoint(x: 0.94, y: 0.10))
        windowPath.close()
        let windows = SCNShape(path: windowPath, extrusionDepth: 1.135)
        windows.chamferRadius = 0.015
        windows.firstMaterial = darkMaterial
        let windowsNode = SCNNode(geometry: windows)
        windowsNode.position = SCNVector3(-0.02, 0.88, -0.568)
        car.addChildNode(windowsNode)

        addWheel(to: car, x: -1.16, z: -0.84, tireMaterial: tireMaterial, rimMaterial: rimMaterial)
        addWheel(to: car, x: 1.18, z: -0.84, tireMaterial: tireMaterial, rimMaterial: rimMaterial)
        addWheel(to: car, x: -1.16, z: 0.84, tireMaterial: tireMaterial, rimMaterial: rimMaterial)
        addWheel(to: car, x: 1.18, z: 0.84, tireMaterial: tireMaterial, rimMaterial: rimMaterial)

        addLight(to: car, x: 1.82, z: -0.45, material: lightMaterial, name: "headlight")
        addLight(to: car, x: 1.82, z: 0.45, material: lightMaterial, name: "headlight")
        addLight(to: car, x: -1.84, z: -0.45, material: tailMaterial, name: "taillight")
        addLight(to: car, x: -1.84, z: 0.45, material: tailMaterial, name: "taillight")

        let underGlow = SCNPlane(width: 3.2, height: 1.18)
        underGlow.firstMaterial = material(color: UIColor(red: 0.62, green: 0.01, blue: 0.04, alpha: 0.20), roughness: 1, metalness: 0, emission: UIColor(red: 0.58, green: 0.01, blue: 0.03, alpha: 0.24))
        let glowNode = SCNNode(geometry: underGlow)
        glowNode.name = "chargingGlow"
        glowNode.position = SCNVector3(0, 0.18, 0)
        glowNode.rotation = SCNVector4(1, 0, 0, -Float.pi / 2)
        glowNode.opacity = 0.24
        car.addChildNode(glowNode)

        let floor = SCNPlane(width: 9, height: 7)
        floor.firstMaterial = material(color: UIColor(white: 0.02, alpha: 0.90), roughness: 0.95, metalness: 0.02)
        let floorNode = SCNNode(geometry: floor)
        floorNode.position = SCNVector3(0, 0.16, 0)
        floorNode.rotation = SCNVector4(1, 0, 0, -Float.pi / 2)
        scene.rootNode.addChildNode(floorNode)

        let camera = SCNCamera()
        camera.fieldOfView = 31
        camera.wantsHDR = true
        camera.exposureOffset = -0.6
        let cameraNode = SCNNode()
        cameraNode.name = "camera"
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(4.35, 2.35, 6.25)
        let lookAt = SCNLookAtConstraint(target: car)
        lookAt.isGimbalLockEnabled = true
        cameraNode.constraints = [lookAt]
        scene.rootNode.addChildNode(cameraNode)

        let keyLight = SCNLight()
        keyLight.type = .area
        keyLight.color = UIColor(white: 0.94, alpha: 1)
        keyLight.intensity = 720
        keyLight.areaSize = CGSize(width: 5, height: 5)
        let keyLightNode = SCNNode()
        keyLightNode.light = keyLight
        keyLightNode.position = SCNVector3(2.2, 5.2, 4.0)
        let keyLightLookAt = SCNLookAtConstraint(target: car)
        keyLightLookAt.isGimbalLockEnabled = true
        keyLightNode.constraints = [keyLightLookAt]
        scene.rootNode.addChildNode(keyLightNode)

        let fillLight = SCNLight()
        fillLight.type = .omni
        fillLight.color = UIColor(red: 0.12, green: 0.30, blue: 0.60, alpha: 1)
        fillLight.intensity = 240
        let fillNode = SCNNode()
        fillNode.light = fillLight
        fillNode.position = SCNVector3(-3, 1.8, 2.8)
        scene.rootNode.addChildNode(fillNode)

        let rimLight = SCNLight()
        rimLight.type = .omni
        rimLight.color = UIColor(red: 0.75, green: 0.04, blue: 0.08, alpha: 1)
        rimLight.intensity = 330
        let rimNode = SCNNode()
        rimNode.light = rimLight
        rimNode.position = SCNVector3(-2.8, 2.0, -3.4)
        scene.rootNode.addChildNode(rimNode)

        return scene
    }

    private static func addWheel(to car: SCNNode, x: Float, z: Float, tireMaterial: SCNMaterial, rimMaterial: SCNMaterial) {
        let tire = SCNCylinder(radius: 0.39, height: 0.18)
        tire.firstMaterial = tireMaterial
        let tireNode = SCNNode(geometry: tire)
        tireNode.position = SCNVector3(x, 0.43, z)
        tireNode.eulerAngles.x = .pi / 2
        car.addChildNode(tireNode)

        let rim = SCNCylinder(radius: 0.22, height: 0.195)
        rim.firstMaterial = rimMaterial
        let rimNode = SCNNode(geometry: rim)
        rimNode.position = SCNVector3(x, 0.43, z > 0 ? z + 0.02 : z - 0.02)
        rimNode.eulerAngles.x = .pi / 2
        car.addChildNode(rimNode)
    }

    private static func addLight(to car: SCNNode, x: Float, z: Float, material: SCNMaterial, name: String) {
        let light = SCNBox(width: 0.16, height: 0.07, length: 0.26, chamferRadius: 0.025)
        light.firstMaterial = material
        let node = SCNNode(geometry: light)
        node.name = name
        node.position = SCNVector3(x, 0.79, z)
        car.addChildNode(node)
    }

    private static func material(color: UIColor, roughness: CGFloat, metalness: CGFloat, emission: UIColor? = nil) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.roughness.contents = roughness
        material.metalness.contents = metalness
        if let emission {
            material.emission.contents = emission
        }
        return material
    }
}
