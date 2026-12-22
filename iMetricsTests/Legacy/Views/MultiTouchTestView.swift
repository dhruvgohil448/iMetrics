import SwiftUI

struct TouchPoint: Identifiable {
    var id: AnyHashable
    var location: CGPoint
    var color: Color
    var scale: CGFloat = 1.0
    var opacity: Double = 1.0
}

// MARK: - Main View
struct MultiTouchTestView: View {
    @StateObject private var viewModel = MultiTouchViewModel()
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Use a representable view to capture multi-touch gestures
                MultiTouchRepresentable(
                    touchPoints: $viewModel.touchPoints,
                    viewSize: geometry.size
                )
                .ignoresSafeArea()
                
                // Placeholder circles for guidance
                let placeholderPositions = [
                    CGPoint(x: geometry.size.width / 2, y: geometry.size.height * 0.25),
                    CGPoint(x: geometry.size.width * 0.25, y: geometry.size.height * 0.6),
                    CGPoint(x: geometry.size.width * 0.75, y: geometry.size.height * 0.6)
                ]
                
                ForEach(0..<3) { i in
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 3, dash: [10]))
                        .foregroundColor(.gray.opacity(0.5))
                        .frame(width: 80, height: 80)
                        .position(placeholderPositions[i])
                }
                
                // Draw circles for each touch point
                ForEach(viewModel.touchPoints) { point in
                    Circle()
                        .fill(point.color)
                        .frame(width: 80, height: 80)
                        .position(point.location)
                        .scaleEffect(point.scale)
                        .opacity(point.opacity)
                        .animation(.spring(), value: point.location)
                }
                
                // Overlay with status information
                VStack {
                    if viewModel.touchPoints.count > 1 {
                        Text("✅ Multi-touch detected!")
                            .font(.title2)
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.black.opacity(0.7))
                            .cornerRadius(10)
                            .transition(.opacity)
                    }
                    
                    if viewModel.showSuccessMessage {
                        Text("✅ Multi-touch working properly!")
                            .font(.title3)
                            .foregroundColor(.white)
                            .padding()
                            .background(Color.green.opacity(0.8))
                            .cornerRadius(10)
                            .transition(.opacity)
                    }
                    
                    Spacer()
                    
                    Text("\(viewModel.touchPoints.count) finger\(viewModel.touchPoints.count == 1 ? "" : "s") touching")
                        .font(.title3)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.black.opacity(0.7))
                        .cornerRadius(10)
                        .padding(.bottom, 30)
                }
                .padding()
                .animation(.easeInOut, value: viewModel.touchPoints.count)
            }
            .background(Color.black)
            .navigationTitle("Multi-Touch Test")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    // MARK: - Preview
    struct MultiTouchTestView_Previews: PreviewProvider {
        static var previews: some View {
            NavigationView {
                MultiTouchTestView()
            }
            .preferredColorScheme(.dark)
        }
    }
    
    // MARK: - UIViewRepresentable for Multi-Touch
    struct MultiTouchRepresentable: UIViewRepresentable {
        @Binding var touchPoints: [TouchPoint]
        @State var viewSize: CGSize
        
        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.isMultipleTouchEnabled = true
            let gesture = TouchGesture(target: context.coordinator, action: #selector(Coordinator.handleTouch))
            view.addGestureRecognizer(gesture)
            return view
        }
        
        func updateUIView(_ uiView: UIView, context: Context) {}
        
        func makeCoordinator() -> Coordinator {
            Coordinator(self)
        }
        
        class Coordinator: NSObject {
            var parent: MultiTouchRepresentable
            
            init(_ parent: MultiTouchRepresentable) {
                self.parent = parent
            }
            
            @objc func handleTouch(_ gesture: TouchGesture) {
                parent.touchPoints = gesture.touchPoints
            }
        }
    }
    
    // MARK: - Custom UIGestureRecognizer
    class TouchGesture: UIGestureRecognizer {
        var touchPoints: [TouchPoint] = []
        private let colors: [Color] = [.red, .green, .blue, .orange, .purple]
        
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            updateTouches(touches)
        }
        
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            updateTouches(touches)
        }
        
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            for touch in touches {
                touchPoints.removeAll { $0.id as? UITouch == touch }
            }
        }
        
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            for touch in touches {
                touchPoints.removeAll { $0.id as? UITouch == touch }
            }
        }
        
        private func updateTouches(_ touches: Set<UITouch>) {
            for touch in touches {
                if let index = touchPoints.firstIndex(where: { $0.id as? UITouch == touch }) {
                    touchPoints[index].location = touch.location(in: view)
                } else if touchPoints.count < 5 {
                    let newPoint = TouchPoint(
                        id: touch,
                        location: touch.location(in: view),
                        color: colors[touchPoints.count % colors.count]
                    )
                    touchPoints.append(newPoint)
                }
            }
        }
        
    }
}
