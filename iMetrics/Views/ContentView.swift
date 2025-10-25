
import SwiftUI

// MARK: - Main View
struct ContentView: View {
    @StateObject private var testManager = TestManager()
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false

    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                ScrollView {
                    // Dynamically create the grid layout based on width
                    let columns = makeColumns(for: geometry.size.width)
                    
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach($testManager.testFeatures) { $feature in
                            NavigationLink(destination: TestDetailView(feature: $feature)) {
                                VStack(spacing: 12) {
                                    Image(systemName: feature.iconName)
                                        .font(.largeTitle)
                                        .foregroundColor(.accentColor)
                                    
                                    Text(feature.name)
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                        .multilineTextAlignment(.center)
                                        .foregroundColor(.primary)

                                    // Display status icon on the main grid
                                    if feature.status != .notRun {
                                        Image(systemName: feature.status == .passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                                            .foregroundColor(feature.status == .passed ? .green : .red)
                                            .font(.caption)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 110)
                                .background(.thinMaterial)
                                .cornerRadius(12)
                            }
                        }
                    }
                    
                }
            }
            .navigationTitle("iMetrics")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        isDarkMode.toggle()
                    }) {
                        Image(systemName: isDarkMode ? "moon.fill" : "sun.max.fill")
                            .font(.title2)
                            .foregroundColor(.accentColor)
                    }
                }
            }
        }
        .navigationViewStyle(.stack) // Use stacking navigation style for iPad
    }
    
    /// Calculates the number of grid columns based on the available width.
    /// - Parameter width: The width of the container view.
    /// - Returns: An array of GridItem objects for the LazyVGrid.
}

// MARK: - Helper Extensions
private extension ContentView {
    func makeColumns(for width: CGFloat) -> [GridItem] {
        let minColumnWidth: CGFloat = 120
        let maxColumns = 4
        let availableWidth = width - 32 // Account for padding
        let columnCount = min(Int(availableWidth / minColumnWidth), maxColumns)
        let columnWidth = max(availableWidth / CGFloat(columnCount), minColumnWidth)
        
        return Array(repeating: GridItem(.fixed(columnWidth), spacing: 16), count: columnCount)
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ContentView()
                .preferredColorScheme(.light)
            
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
