import ScrechKit

struct MapPlaceRow: View {
    private let place: MapPlace
    
    init(_ place: MapPlace) {
        self.place = place
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(place.name)
                    .headline()
                
                if let address = place.address {
                    Text(address)
                        .footnote()
                        .secondary()
                }
                
                if let distance = place.distanceText {
                    Text(distance)
                        .footnote()
                        .secondary()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            if let url = place.mapsURL {
                Link("Open in Maps", destination: url)
                    .subheadline()
            }
        }
    }
}
