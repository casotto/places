import Foundation
import Testing
@testable import Places

@Suite struct PlaceListTests {
    @Test func bundledSeedDecodes() throws {
        let seed = try #require(Bundle.main.url(forResource: "Seed", withExtension: nil))
        let data = try Data(contentsOf: seed.appendingPathComponent("nyc-christmas-lights/list.json"))
        let list = try PlaceList.decode(data, expectedID: "nyc-christmas-lights")
        #expect(list.places.count == 13)
        #expect(list.kind == .route)
        #expect(list.orderedPlaces.first?.name == "Macy's Herald Square")
        #expect(list.orderedPlaces.last?.name == "Columbus Circle Market")
        #expect(list.summaryLine == "13 stops · 2.5 mi · 2 h")
        for place in list.places {
            let photo = try #require(place.photo)
            let file = seed.appendingPathComponent("nyc-christmas-lights/img/\(photo.file)")
            #expect(ListCache.version(of: try Data(contentsOf: file)) == photo.sha)
            #expect(place.sections?.count == 2)
        }
    }

    @Test func routeIsSortedByOrder() throws {
        let list = try PlaceList.decode(Fixtures.listJSON(places: [("b", 2, nil), ("c", 3, nil), ("a", 1, nil)]))
        #expect(list.orderedPlaces.map(\.id) == ["a", "b", "c"])
    }

    @Test func newerSchemaIsRefused() {
        #expect(throws: PlaceListError.unsupportedSchema(2)) {
            try PlaceList.decode(Fixtures.listJSON(schema: 2))
        }
    }

    @Test func idMustMatchTheOneAskedFor() {
        #expect(throws: PlaceListError.self) {
            try PlaceList.decode(Fixtures.listJSON(id: "other"), expectedID: "walk")
        }
    }

    @Test(arguments: [
        ##"{"schema":1,"id":"walk","title":"t","kind":"route","accent":"#c98500","places":[]}"##,
        ##"{"schema":1,"id":"walk","title":"t","kind":"route","accent":"#c98500","places":[{"id":"a","name":"n","lat":95,"lon":0,"order":1}]}"##,
        ##"{"schema":1,"id":"walk","title":"t","kind":"route","accent":"#c98500","places":[{"id":"a","name":"n","lat":1,"lon":0}]}"##,
        ##"{"schema":1,"id":"walk","title":"t","kind":"area","accent":"#c98500","places":[{"id":"a","name":"n","lat":1,"lon":0},{"id":"a","name":"n","lat":1,"lon":0}]}"##,
        ##"{"schema":1,"id":"walk","title":"t","kind":"area","accent":"#c98500","places":[{"id":"a","name":"n","lat":1,"lon":0,"photo":{"file":"../x.jpg","sha":"0123456789abcdef"}}]}"##,
        ##"{"schema":1,"id":"../walk","title":"t","kind":"area","accent":"#c98500","places":[{"id":"a","name":"n","lat":1,"lon":0}]}"##,
        "not json",
    ])
    func invalidListsAreRefused(json: String) {
        #expect(throws: PlaceListError.self) {
            try PlaceList.decode(Data(json.utf8))
        }
    }

    @Test func slugRules() {
        #expect(Slug.isValid("nyc-christmas-lights"))
        #expect(!Slug.isValid("-lead"))
        #expect(!Slug.isValid("Upper"))
        #expect(!Slug.isValid("a/b"))
        #expect(!Slug.isValid("a\n"))
        #expect(Slug.isImageName("stop01.jpg"))
        #expect(!Slug.isImageName("a..jpg"))
        #expect(!Slug.isImageName("../a.jpg"))
        #expect(!Slug.isImageName("a.gif"))
    }

    @Test func categoryColourWinsOverAccent() throws {
        let json = ##"{"schema":1,"id":"area","title":"t","kind":"area","accent":"#c98500","categories":[{"id":"shop","name":"Shops","color":"#112233"}],"places":[{"id":"a","name":"n","lat":1,"lon":0,"category":"shop"},{"id":"b","name":"n","lat":1,"lon":0}]}"##
        let list = try PlaceList.decode(Data(json.utf8))
        #expect(list.colorHex(for: list.places[0]) == "#112233")
        #expect(list.colorHex(for: list.places[1]) == "#c98500")
        #expect(list.summaryLine == "2 places")
    }
}
