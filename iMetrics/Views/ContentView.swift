
import SwiftUI

// MARK: - Main View
struct ContentView: View {
    @StateObject private var testManager = TestManager()
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false

    // Define the grid layout: 3 columns
    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(testManager.testFeatures) { feature in
                        NavigationLink(destination: TestDetailView(feature: feature)) {
                            VStack(spacing: 12) {
                                Image(systemName: feature.iconName)
                                    .font(.largeTitle)
                                    .foregroundColor(.accentColor)
                                
                                Text(feature.name)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .multilineTextAlignment(.center)
                                    .foregroundColor(.primary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 110)
                            .background(.thinMaterial)
                            .cornerRadius(12)
                        }
                    }
                }
                .padding()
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
        .animation(.easeInOut, value: isDarkMode)
    }
}



// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
