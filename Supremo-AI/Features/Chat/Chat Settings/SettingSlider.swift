import ScrechKit

struct SettingSlider: View {
    private let title: LocalizedStringKey
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    
    init(_ title: LocalizedStringKey, value: Binding<Double>, in range: ClosedRange<Double>) {
        self.title = title
        _value = value
        self.range = range
    }
    
    var body: some View {
        VStack {
            LabeledContent(title) {
                Text(value, format: .number.precision(.fractionLength(2)))
                    .monospacedDigit()
            }
            .accessibilityHidden(true)
            
            Slider(value: $value, in: range) {
                Text(title)
            }
            .labelsHidden()
        }
    }
}
