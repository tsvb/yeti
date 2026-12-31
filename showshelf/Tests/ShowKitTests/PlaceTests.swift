import Testing
@testable import ShowKit

/// What people write => room | town | state or province | country. "-" is an honest unknown; a missing country isn't checked.
private let written = """
Venue: Hollow Oak Ballroom; City: Duluth, MN => Hollow Oak Ballroom | Duluth | MN
Copper Lantern, Asheville, NC Sept => Copper Lantern | Asheville | NC
Hollow Oak Ballroom, Duluth, MN 14 => Hollow Oak Ballroom | Duluth | MN
Rialto Theatre, Tucson A => Rialto Theatre | Tucson | AZ
friends, Hollow Oak Ballroom, Duluth MN => Hollow Oak Ballroom | Duluth | MN
Hollow Oak Ballroom, Row 12, Duluth MN => Hollow Oak Ballroom | Duluth | MN
Hollow Oak Ballroom, spring run, Duluth MN => Hollow Oak Ballroom | Duluth | MN
upstairs at the Copper Lantern, Asheville NC => The Copper Lantern | Asheville | NC
What a night! Tipitina's, New Orleans => Tipitina's | New Orleans | LA
Taped on a borrowed deck. First Avenue, Minneapolis => First Avenue | Minneapolis | MN
Hartford, Connecticut Copper Lantern => Copper Lantern | Hartford | CT
Gent, Belgium Vooruit => Vooruit | Gent | - | Belgium
it's from the Hollow Oak Ballroom in Duluth MN => Hollow Oak Ballroom | Duluth | MN
The Vic Theatre night 2 => The Vic Theatre | Chicago | IL
Barrowland, Glasgow, day 2 => Barrowland | Glasgow | - | Scotland
Hollow Oak Ballroom, Friday the => Hollow Oak Ballroom | - | -
Civic Auditorium, Grand Rapids, MI => Civic Auditorium | Grand Rapids | MI
Grand Rapids, MI - Civic Auditorium => Civic Auditorium | Grand Rapids | MI
Zellerbach Hall - Berkeley, CA => Zellerbach Hall | Berkeley | CA
Memorial Aud., Burlington, VT => Memorial Aud. | Burlington | VT
Cumberland Co. Civic Ctr., Portland, Maine => Cumberland Co. Civic Ctr. | Portland | ME
Spokane Coliseum Spokane WA => Spokane Coliseum | Spokane | WA
The Lobster Pot, Rockland, ME => The Lobster Pot | Rockland | ME
Grizzly Rose / Denver / CO => Grizzly Rose | Denver | CO
Denver, CO => - | Denver | CO
Denver => - | Denver | -
Ann Arbor MI => - | Ann Arbor | MI
venue unknown, Duluth, MN => - | Duluth | MN
Unknown Venue - Duluth, MN => - | Duluth | MN
somewhere in Ohio => - | - | OH
live at The Paddock Club, Lexington, Kentucky => The Paddock Club | Lexington | KY
Live from the Paddock Club in Lexington, KY => The Paddock Club | Lexington | KY
livestream from the Paddock Club, Lexington, KY => The Paddock Club | Lexington | KY
@ Rusty Nail, Stowe VT => Rusty Nail | Stowe | VT
Agricultural Hall, Allentown, PA 18104 => Agricultural Hall | Allentown | PA
Lincoln Theatre, 126 E Cabarrus St, Raleigh, NC 27601 => Lincoln Theatre | Raleigh | NC
Alumni Hall, Saint Bonaventure University, Olean, NY => Alumni Hall, Saint Bonaventure University | Olean | NY
Patrick Gymnasium, University of Vermont, Burlington, VT => Patrick Gymnasium, University of Vermont | Burlington | VT
Barton Hall, Cornell University => Barton Hall, Cornell University | Ithaca | NY
Cornell University, Barton Hall, Ithaca, NY => Cornell University, Barton Hall | Ithaca | NY
The Fillmore West, San Francisco, CA => The Fillmore West | San Francisco | CA
Fillmore West => Fillmore West | San Francisco | CA
Main Stage, Hickory Hollow Festival, Turner's Farm, Mebane, NC => Hickory Hollow Festival, Turner's Farm | Mebane | NC
Creekside Stage - Pickin' in the Pines - Flagstaff, AZ => Pickin' in the Pines | Flagstaff | AZ
KFOG Studios, San Francisco, CA => KFOG Studios | San Francisco | CA
WXPN World Cafe, Philadelphia, PA => WXPN World Cafe | Philadelphia | PA
KEXP 90.3 FM Seattle => KEXP | Seattle | -
BBC Maida Vale Studios, London => BBC Maida Vale Studios | London | - | England
John Peel Session, BBC Maida Vale 4, London => BBC Maida Vale 4 | London | - | England
Winterland (KSAN broadcast) => Winterland | San Francisco | CA
Keystone, Palo Alto CA (early show) => Keystone | Palo Alto | CA
Park West, Chicago, IL late show => Park West | Chicago | IL
Beacon Theater, NYC - 2nd set => Beacon Theater | New York | NY
Chicago Theatre, Chicago, IL => Chicago Theatre | Chicago | IL
Chicago Theatre => Chicago Theatre | Chicago | -
Club 9, San Francisco => Club 9 | San Francisco | -
9:30 Club, Washington, D.C. => 9:30 Club | Washington | DC
9:30 Club, DC => 9:30 Club | Washington | DC
930 Club Washington DC => 930 Club | Washington | DC
Nassau Coliseum => Nassau Coliseum | Uniondale | NY
Washington Square Theatre, Boise, Idaho => Washington Square Theatre | Boise | ID
Boston Arms, London, England => Boston Arms | London | - | England
Texas Hall, Arlington, TX => Texas Hall | Arlington | TX
Georgia Theatre, Athens, GA => Georgia Theatre | Athens | GA
Tower Records, Nashville, TN => Tower Records | Nashville | TN
State Theatre, State College, PA => State Theatre | State College | PA
Kansas City Memorial Hall, Kansas City, Kansas => Kansas City Memorial Hall | Kansas City | KS
Trees, Dallas, Tex. => Trees | Dallas | TX
The Shed, Lake Havasu City, AZ => The Shed | Lake Havasu City | AZ
Mangy Moose Saloon, Teton Village, WY => Mangy Moose Saloon | Teton Village | WY
Harbor Pavilion, Virginia Beach, VA => Harbor Pavilion | Virginia Beach | VA
Seawalk Pavilion, Jacksonville Beach, FL => Seawalk Pavilion | Jacksonville Beach | FL
Troubadour, L.A. => Troubadour | Los Angeles | -
Starwood, LA => Starwood | Los Angeles | -
Grant's Tomb, NYC => Grant's Tomb | New York | NY
The Lobster Pot NYC => The Lobster Pot | New York | NY
Khyber Pass, Philly => Khyber Pass | Philadelphia | PA
Boarding House, S.F. => Boarding House | San Francisco | CA
Boarding House S.F. => Boarding House | San Francisco | CA
New York, NY => - | New York | NY
MADISON SQUARE GARDEN NEW YORK, NEW YORK => MADISON SQUARE GARDEN | NEW YORK | NY
Lone Star Cafe, New York, New York => Lone Star Cafe | New York | NY
Lone Star Cafe, Greenwich Village, New York NY => Lone Star Cafe | New York | NY
The Knitting Factory, Tribeca, New York, NY => The Knitting Factory | New York | NY
Warsaw, Brooklyn, New York => Warsaw | Brooklyn | NY
Warsaw, Brooklyn, NY => Warsaw | Brooklyn | NY
Town Hall, Seattle, Washington, USA => Town Hall | Seattle | WA | USA
Constitution Hall, Washington => Constitution Hall | Washington | DC
Cains Ballroom, Tulsa, Okla. => Cains Ballroom | Tulsa | OK
El Mocambo, Toronto, Ontario, Canada => El Mocambo | Toronto | ON | Canada
El Mocambo, Toronto => El Mocambo | Toronto | ON | Canada
Horseshoe Tavern - Toronto ON => Horseshoe Tavern | Toronto | ON
Le Spectrum, Montréal, Québec => Le Spectrum | Montréal | QC
The Forum, Halifax, Nova Scotia => The Forum | Halifax | NS
Toronto, CA - Convocation Hall => Convocation Hall | Toronto | ON | Canada
Festival Hall, Melbourne, Victoria, Australia => Festival Hall | Melbourne | VIC | Australia
Enmore Theatre, Sydney NSW => Enmore Theatre | Sydney | NSW
Ulster Hall, Belfast, Northern Ireland => Ulster Hall | Belfast | - | Northern Ireland
Sophiensäle, München, Deutschland => Sophiensäle | München | - | Germany
Markthalle, Hamburg (D) => Markthalle | Hamburg | - | Germany
Bremen, Stadthalle => Stadthalle | Bremen | - | Germany
Schauburg Bremen DE => Schauburg | Bremen | - | Germany
Stadsschouwburg, Groningen, NL => Stadsschouwburg | Groningen | - | Netherlands
Palazzo dello Sport, Bologna, Italia => Palazzo dello Sport | Bologna | - | Italy
Teatro Tenda, Milano (MI) => Teatro Tenda | Milano | - | Italy
MILANO 85 => - | MILANO | - | Italy
Pavillon Baltard, Nogent-sur-Marne, France => Pavillon Baltard | Nogent-sur-Marne | - | France
Le Rex, Toulouse => Le Rex | Toulouse | - | France
Paris, Olympia => Olympia | Paris | - | France
L'Olympia, Paris, France => L'Olympia | Paris | - | France
Sala Zeleste, Barcelona, España => Sala Zeleste | Barcelona | - | Spain
Konserthuset, Göteborg, Sverige => Konserthuset | Göteborg | - | Sweden
Folkets Hus, Umeå, Sweden => Folkets Hus | Umeå | - | Sweden
Kulttuuritalo, Helsinki => Kulttuuritalo | Helsinki | - | Finland
東京 渋谷公会堂 => Shibuya Public Hall | Tokyo | - | Japan
大阪・フェスティバルホール => フェスティバルホール | Osaka | - | Japan
Koseinenkin Kaikan, Osaka, Japan => Koseinenkin Kaikan | Osaka | - | Japan
Berlin, NH - Town Hall => Town Hall | Berlin | NH
Paris, Texas - Love Civic Center => Love Civic Center | Paris | TX
Bijou Theatre, Knoxville, TN (SBD) => Bijou Theatre | Knoxville | TN
Bijou Theatre, Knoxville, TN - Schoeps mk4 > V3 > DAT => Bijou Theatre | Knoxville | TN
Bijou Theatre, Knoxville, TN [taped by A. Person] => Bijou Theatre | Knoxville | TN
Bijou Theatre, Knoxville, TN - opening for The Somebodies => Bijou Theatre | Knoxville | TN
Bijou Theatre, Knoxville, TN - Summer Tour 1998 => Bijou Theatre | Knoxville | TN
Bijou Theatre, Knoxville, TN, night 2 => Bijou Theatre | Knoxville | TN
Bijou Theatre w/ Some Guest, Knoxville, TN => Bijou Theatre | Knoxville | TN
Roseland (actually the Orpheum), Boston MA => Orpheum Theatre | Boston | MA
Blue Ox?? (no, the Cabooze), Minneapolis => The Cabooze | Minneapolis | MN
Paramount Theatre, Denver (label says Rainbow Music Hall) => Paramount Theatre | Denver | CO
Not the Agora, it was the Music Hall, Cleveland, OH => The Music Hall | Cleveland | OH
Deer Creek => Deer Creek | Noblesville | IN
Teatro Castro Alves, Salvador, BA => Teatro Castro Alves | Salvador | BA
Circo Voador, Rio de Janeiro - RJ => Circo Voador | Rio de Janeiro | RJ
Opinião, Porto Alegre/RS, Brasil => Opinião | Porto Alegre | RS
The Barn Door, Elkton, New York (NY) => The Barn Door | Elkton | NY
Higher Ground, S. Burlington, VT => Higher Ground | S. Burlington | VT
Rusty Hinge, West Allis, WI => Rusty Hinge | West Allis | WI
Ao vivo - Barbican - London - England => Barbican | London | - | England
Дворец спорта, Ленинград, СССР => Дворец спорта | Ленинград | - | СССР
Palast der Republik, Berlin, DDR => Palast der Republik | Berlin | - | DDR
Стадион «Динамо», Минск, СССР!!! => Динамо | Минск | - | СССР
Palác Kultury, Praha, Czech Republic => Palác Kultury | Praha | - | Czech Republic
新宿 LOFT => LOFT | 新宿 | - | Japan
Nora's, Fargo, ND  Mar 9 2001 => Nora's | Fargo | ND
The Anvil, Duluth, MN June 3 => The Anvil | Duluth | MN
Zed's - Butte, MT 11/4/98 => Zed's | Butte | MT
1999-08-14 Copper Kettle Santa Fe NM => Copper Kettle | Santa Fe | NM
Cork - Savannah, GA => Cork | Savannah | GA
Paris - Austin, TX => Paris | Austin | TX
Leuven, Belgium (Het Depot) => Het Depot | Leuven | - | Belgium
Omaha, NE (Ranch House) => Ranch House | Omaha | NE
Oslo, Norway (Kroa) => Kroa | Oslo | - | Norway
河岸留言，台北 => 河岸留言 | Taipei | - | Taiwan
大会堂，香港 => 大会堂 | 香港 | - | Hong Kong
中野サンプラザ、東京 => Nakano Sunplaza | Tokyo | - | Japan
Seaview Hall Martha's Vineyard => Seaview Hall | Martha's Vineyard | MA
Hot Tin Roof, Martha's Vineyard, MA => Hot Tin Roof | Martha's Vineyard | MA
Surf Club, Long Island => Surf Club | Long Island | NY
The Muse, Nantucket => The Muse | Nantucket | MA
Harbor Bar Isle of Wight => Harbor Bar | Isle of Wight | - | England
Pali Hall, Maui => Pali Hall | Maui | HI
Mohawk outside, Austin TX => Mohawk | Austin | TX
Rusty Hinge inside, Boise ID => Rusty Hinge | Boise | ID
Asheville, NC (arena name keeps changing, look it up) => - | Asheville | NC
somewhere in Holland (VARA radio, hall not announced) => - | - | - | Netherlands
Rio de Janeiro, Brasil (local desconhecido) => - | Rio de Janeiro | - | Brazil
Nueva York, NY => - | New York | NY
Carnegie Hall, Nueva York => Carnegie Hall | New York | NY
930club wash dc => 9:30 Club | Washington | DC
7thStEntry Mpls MN => 7th Street Entry | Minneapolis | MN
Wacken Open Air, Germany => Wacken Open Air | Wacken | - | Germany
Cropredy Festival, England => Cropredy Festival | Cropredy | - | England
The Cap, Port Chester, NY => Capitol Theatre | Port Chester | NY
Copper Finches-The Fillmore-San Francisco => The Fillmore | San Francisco | CA
Los Copper Finches en el Carnegie Hall => Carnegie Hall | New York | NY
Night Owls (Paradiso, Amsterdam, Holland, May 3 1976) => Paradiso | Amsterdam | - | Netherlands
The Copper Tape (Rusty Hinge, Boise, ID) => Rusty Hinge | Boise | ID
National Theatre, Lagos, Nigeria => National Theatre | Lagos | - | Nigeria
Hotel Africa, Monrovia, Liberia => Hotel Africa | Monrovia | - | Liberia
Estadio Chile, Santiago de Chile => Estadio Chile | Santiago de Chile | - | Chile
Alte Oper, Frankfurt/Main => Alte Oper | Frankfurt | - | Germany
The Old Blue Lamp, London E2 => The Old Blue Lamp | London | - | England
Parque Verde, Rio => Parque Verde | Rio de Janeiro | - | Brazil
Praça Azul, RJ => Praça Azul | - | RJ
Teatro Azul, Bs As => Teatro Azul | Buenos Aires | - | Argentina
Palacio Verde, México DF => Palacio Verde | Mexico City | - | Mexico
Kupferkeller Bremen => Kupferkeller | Bremen | - | Germany
Venue not stated, Lyon => - | Lyon | - | France
Jan's Living Room, Goes, Holland => Jan's Living Room | Goes | - | Netherlands
n2 = Rusty Hinge, Chattanooga TN => Rusty Hinge | Chattanooga | TN
Academy, Brixton London => Academy | London | - | England
Hinge Hall, Bethnal Green London => Hinge Hall | London | - | England
Copper Sunfest, Greenvale Jamaica => Copper Sunfest | Greenvale | - | Jamaica
Old Hinge Kaffeehaus, Westborough Mass => Old Hinge Kaffeehaus | Westborough | MA
Ao Vivo Teatro Azul, Brasília => Teatro Azul | Brasília | - | Brazil
En vivo Teatro Azul, Madrid => Teatro Azul | Madrid | - | Spain
Rusty Hinge, Hollywood CA, Maxell XLII-90, only side A used => Rusty Hinge | Hollywood | CA
Elm St basement, Richmond VA. Four bands, one light bulb, in order => Elm St basement | Richmond | VA
Rusty Hinge, St. Louis MO => Rusty Hinge | St. Louis | MO
St. John's Hall, Ft. Worth TX => St. John's Hall | Fort Worth | TX
Copper Pop Festival, Lewisville TX, Labor Day Wknd => Copper Pop Festival | Lewisville | TX
Memorial Hall, Raleigh NC => Memorial Hall | Raleigh | NC
Rusty Hinge, Greenvale Vermont => Rusty Hinge | Greenvale | VT
Milton Keynes National Bowl, England => National Bowl | Milton Keynes | - | England
Riviera Chicago => The Riviera Theatre | Chicago | IL
於:大阪フェスティバルホール => Osaka Festival Hall | Osaka | - | Japan
Pine St something or other, it was the Hinge Zone, five bucks, Boise ID => Hinge Zone | Boise | ID
Copper 1998 Great American Music Hall, San Francisco => Great American Music Hall | San Francisco | CA
94 Barrowland Ballroom, Glasgow => Barrowland Ballroom | Glasgow | - | Scotland
Little Rusty Hinge Theatre, Boise ID => Little Rusty Hinge Theatre | Boise | ID
Teatro Azul, Buenos Aires, 21.30 hs => Teatro Azul | Buenos Aires | - | Argentina
Rusty Hinge, Boise ID, AUD B- 55m => Rusty Hinge | Boise | ID
Kupferkeller, Bremen, drei sehr lange Stücke => Kupferkeller | Bremen | - | Germany
the rusty hinge, Boise ID => the rusty hinge | Boise | ID
copper east downstairs, Boise ID => copper east downstairs | Boise | ID
Hinge Sin Rio, Austin TX => Hinge Sin Rio | Austin | TX
Uptown Theater KC MO => Uptown Theater | Kansas City | MO
Rosebud Pittsburgh PA => Rosebud | Pittsburgh | PA
The Channel Boston MA => The Channel | Boston | MA
Cicero's St. Louis MO => Cicero's | St. Louis | MO
Asheville, NC The Orange Peel => The Orange Peel | Asheville | NC
Köln, Stadtgarten => Stadtgarten | Köln | - | Germany
Cleveland Agora => Cleveland Agora | Cleveland | OH
Rock Im Park Nuernberg GER => Rock Im Park | Nürnberg | - | Germany
National Bowl, Milton Keynes => National Bowl | Milton Keynes | - | England
ExampleTown.com Arena, Asheville, NC => ExampleTown.com Arena | Asheville | NC
The Mill ... NO WAIT it was the Barn Door, Ames, Iowa => The Barn Door | Ames | IA
Red Rocks, Morrison, CO => Red Rocks | Morrison | CO
Red Rocks Amphitheatre, Denver CO => Red Rocks Amphitheatre | Denver | CO
Cobo Hall, Detroit, Michigan, U.S.A. => Cobo Hall | Detroit | MI | USA
Oakland Coliseum, Oakland CA => Oakland Coliseum | Oakland | CA
Horn's Punch Bowl, Tempe Arizona => Horn's Punch Bowl | Tempe | AZ
boise, id - neurolux => neurolux | boise | ID
MABEL'S, CHAMPAIGN, ILLINOIS => MABEL'S | CHAMPAIGN | IL
Paradiso Kleine Zaal, Amsterdam => Paradiso | Amsterdam | - | Netherlands
Reading Festival, Reading, England => Reading Festival | Reading | - | England
Stadio Comunale, Turin => Stadio Comunale | Turin | - | Italy
Blue Note, Columbia, Mo. => Blue Note | Columbia | MO
House of Blues, North Myrtle Beach, SC => House of Blues | North Myrtle Beach | SC
House of Blues Anaheim => House of Blues | Anaheim | -
House of Blues, Lake Buena Vista FL => House of Blues | Lake Buena Vista | FL
Village Green, Woodstock, Vermont => Village Green | Woodstock | VT
Fox Theatre, St. Louis, MO => Fox Theatre | St. Louis | MO
Saint Paul Civic Center, Saint Paul, Minn => Saint Paul Civic Center | Saint Paul | MN
Mt. Tam Theater, Mill Valley, Calif. => Mt. Tam Theater | Mill Valley | CA
"""

/// Lines that hold no place at all.
private let nowhere = """
No Date
Venue not known
No Hall and No Town
Title Not Known
Morning
апрель
Lado A
SDB A- 38m
Program Log
My Music
private house concert
NY night 2
dzień 2
Friday the 13th
Mother's Day 88
21.30 hs
20 Uhr
12:41 one track
AUD B- 55m
zwei lange Stücke, ohne Titel und Datum
ten dollars
Subject
To
Channel
Maxell XLII-90
and she was in wonderful voice
in order
Memorial Day Weekend
hall not listed on the tape, no idea where
no idea where this is from
Orange Was The Color Of Her Dress 14:20
Great Dane CD 9022/A-B, made in Italy
date and hall not announced
Grabación del público
local desconhecido
Aufnahme aus dem Publikum
Set 1
Disc 2
SBD > DAT > CDR > EAC > SHN
Schoeps CMC6/mk41 > V3 > DA-P1
Nakamichi 700s > D5
3rd gen
w/ filler
w filler
Summer Tour 1998
World Tour 1981
www.example.com
http://example.org/shows
early show
2nd set only
taped by A. Person
Recorded by the band's crew
16 bit / 44.1 kHz
FM broadcast
Night 2
New Year's Eve
Unknown venue
TBA
soundcheck
Acoustic Set
"""

private func shown(_ p: Place, country: Bool) -> String {
    ([p.venue, p.city, p.region] + (country ? [p.country] : [])).map { $0 ?? "-" }.joined(separator: " | ")
}
private func rows(_ s: String) -> [String] { s.split(separator: "\n").map(String.init) }

@Test func placesAsPeopleWriteThem() {
    for row in rows(written) {
        let half = splitOn(" => ", row), p = PlaceParser.parse(half[0])
        let got = shown(p.place, country: half[1].split(separator: "|").count == 4)
        if got != half[1] || p.strength == 0 { Issue.record("\(half[0]) => \(shown(p.place, country: true)) [\(p.strength)], wanted \(half[1])") }
    }
}

@Test func linesThatAreNoPlace() {
    for row in rows(nowhere) {
        let p = PlaceParser.parse(row)
        if p.place != Place() || p.strength > 0 { Issue.record("\(row) => \(shown(p.place, country: true)) [\(p.strength)]") }
    }
}

@Test func famousRoomsMisspelled() {
    for (said, city, want) in [("Wembly Areena", "London", "Wembley Arena"), ("Hammersmith Odean", "London", "Hammersmith Odeon"), ("Winterland Areana", "San Francisco", "Winterland"),
                               ("Madison Sqaure Garden", nil, "Madison Square Garden"), ("Redrocks Ampitheatre", "Morrison", "Red Rocks Amphitheatre"),
                               // Not every near miss is one.
                               ("Capital Theatre", nil, nil), ("Wembly Areena", "Leeds", nil), ("The Rusty Hinge", "San Francisco", nil), ("Boston Hall", "Boston", nil)] as [(String, String?, String?)] {
        #expect(Gazetteer.misspelledVenue(said, in: city).flatMap(Gazetteer.withoutTown) == want, "\(said), \(city ?? "-")")
    }
}
