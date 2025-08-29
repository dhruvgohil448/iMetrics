
import SwiftUI

// MARK: - Placeholder Detail View
struct TestDetailView: View {
    let feature: TestFeature

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: feature.iconName)
                .font(.system(size: 60))
                .foregroundColor(.accentColor)
            
            Text(feature.name)
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text(feature.description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Spacer()
            
            Button(action: {
                // Action to start the test will be implemented here
            }) {
                Text("Start Test")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.accentColor)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            
        }
        .padding()
        .navigationTitle(feature.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
