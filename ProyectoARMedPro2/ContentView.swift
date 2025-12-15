//
//  ContentView.swift
//  ProyectoARMedPro2
//
//  TODO EN ESTE ARCHIVO
//

import SwiftUI
import RealityKit
import ARKit

struct ContentView: View {

    // Pon aquí EXACTO el nombre de tus .usdz (sin .usdz, respetando mayúsculas)
    private let modelos = [
        "Scalpel",
        "Human_Brain",
        "Human_Brain-2",
        "Realistic_Human_Heart",
        "Realistic_Human_Lungs"
    ]

    @State private var selectedIndex: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {

            ARViewContainer(selectedModelName: modelos[selectedIndex])
                .ignoresSafeArea()

            VStack(spacing: 10) {

                // Selector de modelo
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(modelos.indices, id: \.self) { i in
                            Button {
                                selectedIndex = i
                            } label: {
                                Text(modelos[i])
                                    .font(.footnote)
                                    .lineLimit(1)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(.ultraThinMaterial)
                                    .overlay(
                                        Capsule().stroke(
                                            i == selectedIndex ? Color.white.opacity(0.95) : Color.white.opacity(0.25),
                                            lineWidth: i == selectedIndex ? 2 : 1
                                        )
                                    )
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }

                Text("Tap: colocar | Drag: mover | Pinch: escala | Rotate: gira")
                    .font(.footnote)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.horizontal, 14)
            }
            .padding(.bottom, 10)
        }
    }
}

// ============================================================
// =================== AR + RealityKit =========================
// ============================================================

struct ARViewContainer: UIViewRepresentable {

    let selectedModelName: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        // Config AR
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        config.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        arView.session.run(config, options: [.resetTracking, .removeExistingAnchors])

        // Coaching
        let coaching = ARCoachingOverlayView()
        coaching.session = arView.session
        coaching.goal = .anyPlane
        coaching.activatesAutomatically = true
        coaching.translatesAutoresizingMaskIntoConstraints = false
        arView.addSubview(coaching)
        NSLayoutConstraint.activate([
            coaching.topAnchor.constraint(equalTo: arView.topAnchor),
            coaching.bottomAnchor.constraint(equalTo: arView.bottomAnchor),
            coaching.leadingAnchor.constraint(equalTo: arView.leadingAnchor),
            coaching.trailingAnchor.constraint(equalTo: arView.trailingAnchor)
        ])

        // Tap para colocar (y acumular)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.onTap(_:)))
        arView.addGestureRecognizer(tap)

        arView.environment.sceneUnderstanding.options.insert(.occlusion)

        context.coordinator.arView = arView
        context.coordinator.getSelectedModelName = { self.selectedModelName }

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.getSelectedModelName = { self.selectedModelName }
    }

    final class Coordinator: NSObject {
        weak var arView: ARView?

        // SwiftUI -> Coordinator (modelo actual)
        var getSelectedModelName: (() -> String) = { "Scalpel" }

        // ✅ Ahora guardamos TODOS los colocados
        private var placedEntities: [ModelEntity] = []

        @objc func onTap(_ sender: UITapGestureRecognizer) {
            guard let arView else { return }

            let location = sender.location(in: arView)
            let results = arView.raycast(from: location, allowing: .estimatedPlane, alignment: .any)
            guard let hit = results.first else { return }

            let anchor = AnchorEntity(world: hit.worldTransform.translation)

            let modelName = getSelectedModelName()

            do {
                let entity = try ModelEntity.loadModel(named: modelName)

                // Ajuste inicial
                entity.position = [0, 0, 0]
                entity.scale = [0.5, 0.5, 0.5]

                entity.generateCollisionShapes(recursive: true)

                // Gestos: cada objeto se puede mover/rotar/escalar
                arView.installGestures([.translation, .rotation, .scale], for: entity)

                anchor.addChild(entity)
                arView.scene.addAnchor(anchor)

                // ✅ Guardar referencia para “tenerlos todos”
                placedEntities.append(entity)

            } catch {
                print("Error cargando \(modelName).usdz:", error)
            }
        }
    }
}

// Helper
private extension simd_float4x4 {
    var translation: SIMD3<Float> { [columns.3.x, columns.3.y, columns.3.z] }
}
