// Plain facts written by hand: who bands are, what traders call them, where well-known rooms stand.
// No dates and no set lists, ever.

/// name|other names|initials used in file names
let bandRows = """
Grateful Dead|The Grateful Dead,Greatful Dead,The Warlocks|gd,gdead
Jerry Garcia Band|JGB,The Jerry Garcia Band|jgb
Jerry Garcia|Garcia|jg,jerry
Jerry Garcia & Merl Saunders|Garcia Saunders,Merl Saunders & Jerry Garcia|jgms,gs
Jerry Garcia & David Grisman|Garcia Grisman,Jerry Garcia David Grisman|jgdg
Jerry Garcia Acoustic Band||jgab
Jerry Garcia & John Kahn|Garcia Kahn|jgjk
Legion of Mary||lom
Old & In the Way|Old and In the Way|oaitw
Reconstruction||recon
Dead & Company|Dead and Co,Dead & Co|dac,deadco,deadandco,dc
The Dead||
The Other Ones||too,toos
Furthur|Further|furthur,further
Phil Lesh & Friends|Phil Lesh and Friends,Phil & Friends|paf,plf,phil,plq
RatDog|Bob Weir & RatDog,Ratdog,Bob Weir and Ratdog|rd,ratdog,rdog
Bob Weir|Bobby Weir|bw
Bobby Weir & Wolf Bros|Bob Weir & Wolf Bros,Wolf Bros|wolfbros,bwwb
Kingfish||kf,kingfish
Bobby and the Midnites|Bobby & The Midnites|batm
Mickey Hart Band||mhb
Billy & the Kids|Billy and the Kids|batk
7 Walkers|Seven Walkers|
New Riders of the Purple Sage|NRPS,New Riders|nrps
Robert Hunter||rh
Dark Star Orchestra|DSO|dso
Joe Russo's Almost Dead|JRAD|jrad
Phish||ph,phish
Trey Anastasio Band|TAB|tab,ta,trey
Trey Anastasio Trio||tat
Mike Gordon|Mike Gordon Band|mg,mgb
Page McConnell||pm
Vida Blue||vb,vidablue
Pork Tornado||pt
Oysterhead||oh,oysterhead
Ghosts of the Forest||gotf
Surrender to the Air||
Bustle in Your Hedgerow||
Widespread Panic|WSP|wsp,wp
JoJo Hermann|John Hermann|
Brute.||brute
Allman Brothers Band|The Allman Brothers Band,Allman Brothers,The Allman Brothers,ABB|abb,allmans
Gov't Mule|Government Mule,Govt Mule,Gov't. Mule|gm,mule,govtmule,gmule
Warren Haynes|Warren Haynes Band|wh,whb
Derek Trucks Band|The Derek Trucks Band|dtb
Tedeschi Trucks Band|TTB|ttb
Gregg Allman|Gregg Allman Band,Gregg Allman & Friends|ga
Dickey Betts|Dickey Betts & Great Southern,Dickey Betts Band|db
Hour Glass||
moe.|moe|moe
al.dente||
String Cheese Incident|The String Cheese Incident,SCI|sci
Umphrey's McGee|Umphreys|um,umphreys,uphreys
Disco Biscuits|The Disco Biscuits,tDB|db,tdb,biscuits
Sound Tribe Sector 9|STS9,Sound Tribe Sector Nine|sts9,sts
Lotus||lotus
Goose||goose
Vasudo||
Orebolo||
Billy Strings||bs,bmfs,billystrings
Greensky Bluegrass|GSBG|gsbg,gsb
Leftover Salmon||los,ls,lsalmon
Yonder Mountain String Band|YMSB|ymsb
Railroad Earth|RRE|rre
Infamous Stringdusters|The Infamous Stringdusters|tis
Trampled by Turtles||tbt
Hot Buttered Rum||hbr
Keller Williams||kw
Keller Williams Incident||kwi
Aquarium Rescue Unit|ARU,Col. Bruce Hampton & The Aquarium Rescue Unit|aru
Col. Bruce Hampton|Colonel Bruce Hampton|cbh
Fiji Mariners||
Medeski Martin & Wood|MMW,Medeski Martin and Wood|mmw
John Scofield||
Soulive||soulive
Lettuce||lettuce
Galactic||galactic
The Meters|Funky Meters|meters
Dumpstaphunk||
Karl Denson's Tiny Universe|KDTU|kdtu
Greyboy Allstars|The Greyboy Allstars|
The New Deal|New Deal|tnd
Particle||particle
Tea Leaf Green|TLG|tlg
ALO|Animal Liberation Orchestra|alo
New Monsoon||
Perpetual Groove|PGroove|pgroove,pg
Dopapod||dopapod
Papadosio||
Twiddle||twiddle
Pigeons Playing Ping Pong|PPPP|pppp
Spafford||spafford
Aqueous||aqueous
Eggy||eggy
Dogs in a Pile||diap
TAUK||tauk
The Werks|Werks|
Big Something||
Turkuaz||turkuaz
The Motet||motet
The Mantras||
The Slip||slip
Percy Hill||
Strangefolk||sf,strangefolk
God Street Wine|GSW|gsw
Ekoostik Hookah||hookah,eh
Max Creek||mc,maxcreek
Dispatch||dispatch
Guster||guster
O.A.R.|OAR,Of a Revolution|oar
Dave Matthews Band|DMB|dmb
Dave Matthews & Tim Reynolds|Dave & Tim,Dave Matthews and Tim Reynolds|dmtr,dt
Dave Matthews & Friends|Dave Matthews and Friends|dmf
Dave Matthews||dm
Tim Reynolds|TR3|tr3
Blues Traveler||bt
Spin Doctors||
Hootie & the Blowfish||
Rusted Root||rr
Big Head Todd & the Monsters|Big Head Todd,BHTM|bhtm
The Radiators|Radiators|rads,radiators
Little Feat||lf,littlefeat
The Subdudes|Subdudes|
Hot Tuna||ht,hottuna
Jorma Kaukonen||jk
Jefferson Airplane||ja,airplane
Jefferson Starship||js
Quicksilver Messenger Service|Quicksilver|qms
Big Brother & the Holding Company|Big Brother and the Holding Company|bbhc
Janis Joplin||jj
Moby Grape||
Country Joe & the Fish||
Santana||santana
Creedence Clearwater Revival|CCR|ccr
John Fogerty||
The Doors||doors
Love||
Buffalo Springfield||
The Byrds|Byrds|byrds
Flying Burrito Brothers|The Flying Burrito Brothers|fbb
Gram Parsons||
Commander Cody & His Lost Planet Airmen||
Crosby, Stills, Nash & Young|CSNY,Crosby Stills Nash and Young,Crosby Stills Nash & Young|csny
Crosby, Stills & Nash|CSN,Crosby Stills and Nash,Crosby Stills & Nash|csn
Stephen Stills|Manassas|
David Crosby||
Graham Nash||
Neil Young||ny,neil
Neil Young & Crazy Horse|Neil Young and Crazy Horse|nych
Neil Young & Promise of the Real||
Bob Dylan|Bob Dylan and His Band|bd,dylan
Bob Dylan & The Band|Bob Dylan and The Band|
The Band||tb,band
Levon Helm Band||lhb
Bruce Springsteen & the E Street Band|Bruce Springsteen and the E Street Band,Bruce Springsteen & The E-Street Band|bsesb
Bruce Springsteen||bs,boss,springsteen
Southside Johnny & the Asbury Jukes||
Tom Petty & the Heartbreakers|Tom Petty and the Heartbreakers|tpath,tp
Eagles|The Eagles|
Jackson Browne||
Linda Ronstadt||
Joni Mitchell||
James Taylor||jt
Carole King||
Van Morrison||vm
Them||
The Beatles|Beatles|
John Lennon||
Paul McCartney|Paul McCartney & Wings|macca
Wings||
George Harrison||
The Rolling Stones|Rolling Stones,Stones|rs,stones
The Who|Who|who
The Kinks|Kinks|
Cream||cream
Eric Clapton||ec,clapton
Derek & the Dominos|Derek and the Dominos|
Blind Faith||
Traffic||
Steve Winwood||
Led Zeppelin|Led Zep,Zeppelin|lz,zep,ledzep
Page & Plant|Jimmy Page & Robert Plant|
Robert Plant||
Jeff Beck|Jeff Beck Group|jb
The Yardbirds|Yardbirds|
Jimi Hendrix|The Jimi Hendrix Experience,Jimi Hendrix Experience,Hendrix|jh,jhe,hendrix
Band of Gypsys||
Pink Floyd||pf,floyd
David Gilmour||
Roger Waters||rw
Syd Barrett||
King Crimson||kc
Yes||yes
Genesis||genesis
Peter Gabriel||pg
Emerson, Lake & Palmer|ELP,Emerson Lake & Palmer,Emerson Lake and Palmer|elp
Jethro Tull||jt,tull
Gentle Giant||
Van der Graaf Generator||vdgg
Camel||
Caravan||
Soft Machine||
Gong||
Hawkwind||
Can||
Tangerine Dream||
Kraftwerk||
Deep Purple||dp
Rainbow||
Black Sabbath||
Ozzy Osbourne||
Uriah Heep||
Free||
Bad Company||
Humble Pie||
Small Faces||
Faces|The Faces|
Rod Stewart||
Fleetwood Mac||fm
Peter Green||
John Mayall & the Bluesbreakers||
Ten Years After||tya
Rory Gallagher||rg
Taste||
Thin Lizzy||
Queen||queen
David Bowie|Bowie|bowie
T. Rex|T Rex|
Roxy Music||
Mott the Hoople||
Slade||
The Clash|Clash|
Sex Pistols||
The Jam||
Elvis Costello & the Attractions||
The Police|Police|
Dire Straits||
Mark Knopfler||
U2||u2
Simple Minds||
The Cure|Cure|
The Smiths|Smiths|
Joy Division||
New Order||
Depeche Mode||dm
Radiohead||rh,radiohead
Oasis||
Blur||
Pulp||
Coldplay||
Muse||
R.E.M.|REM|rem
Pearl Jam||pj,pearljam
Nirvana||nirvana
Soundgarden||
Alice in Chains||
Mother Love Bone||
Temple of the Dog||
Mad Season||
Eddie Vedder||ev
Stone Temple Pilots|STP|
Smashing Pumpkins|The Smashing Pumpkins|sp
Jane's Addiction||
Red Hot Chili Peppers|RHCP|rhcp
Rage Against the Machine|RATM|ratm
Audioslave||
Foo Fighters||
Green Day||
Weezer||
Pixies|The Pixies|
Sonic Youth||
Dinosaur Jr.|Dinosaur Jr|
Pavement||
Guided by Voices|GBV|gbv
Yo La Tengo||ylt
Wilco||wilco
Uncle Tupelo||
Son Volt||
Jeff Tweedy|Tweedy|
Ryan Adams|Ryan Adams & The Cardinals|ra
Whiskeytown||
Lucinda Williams||
Steve Earle||
Drive-By Truckers|DBT,Drive By Truckers|dbt
Jason Isbell & the 400 Unit||
My Morning Jacket|MMJ|mmj
The Black Keys|Black Keys|
The White Stripes|White Stripes|
Jack White||
The Black Crowes|Black Crowes|bc,tbc,crowes
Chris Robinson Brotherhood|CRB|crb
North Mississippi Allstars|NMA|nma
Robert Randolph & the Family Band||rrfb
The Word||
Ben Harper|Ben Harper & the Innocent Criminals|bh
Jack Johnson||
John Butler Trio|JBT|jbt
Xavier Rudd||
G. Love & Special Sauce|G Love & Special Sauce,G. Love|
Michael Franti & Spearhead|Spearhead|
Sublime||
311||311
Primus||primus
Les Claypool|Les Claypool's Fearless Flying Frog Brigade,Colonel Les Claypool's Fearless Flying Frog Brigade|lcfffb
Tool||tool
A Perfect Circle||
Nine Inch Nails|NIN|nin
Metallica||
Megadeth||
Slayer||
Iron Maiden||
Judas Priest||
Guns N' Roses|Guns N Roses,Guns and Roses|gnr
Aerosmith||
Van Halen||vh
KISS||
AC/DC|ACDC|acdc
Rush||rush
Heart||
Journey||
Boston||
Kansas||
Styx||
ZZ Top||zz
Lynyrd Skynyrd||
Marshall Tucker Band|The Marshall Tucker Band|mtb
Charlie Daniels Band||cdb
Outlaws|The Outlaws|
Molly Hatchet||
Stevie Ray Vaughan & Double Trouble|Stevie Ray Vaughan and Double Trouble,SRV|srv
Johnny Winter||
Edgar Winter||
Buddy Guy||
B.B. King|BB King|
Muddy Waters||
Howlin' Wolf||
John Lee Hooker||
Albert King||
Freddie King||
Paul Butterfield Blues Band|Butterfield Blues Band|pbbb
Bonnie Raitt||
Ry Cooder||
Taj Mahal||
Frank Zappa|Zappa,Frank Zappa & The Mothers|fz,zappa
Mothers of Invention|The Mothers of Invention|moi
Captain Beefheart|Captain Beefheart & His Magic Band|
Dweezil Zappa|Zappa Plays Zappa|zpz
Steely Dan||sd
The Doobie Brothers|Doobie Brothers|
Chicago||
Blood, Sweat & Tears|Blood Sweat & Tears|
Tower of Power||
Sly & the Family Stone|Sly and the Family Stone|
Parliament-Funkadelic|P-Funk,Parliament Funkadelic,George Clinton & P-Funk|pfunk
George Clinton||
James Brown||
Prince|Prince & The Revolution|
Stevie Wonder||
Marvin Gaye||
Bob Marley & the Wailers|Bob Marley and the Wailers|bmw,bm
Peter Tosh||
Jimmy Cliff||
Toots & the Maytals|Toots and the Maytals|
Burning Spear||
Steel Pulse||
Miles Davis|Miles Davis Quintet|md,miles
John Coltrane|John Coltrane Quartet|jc
Thelonious Monk||
Charles Mingus||
Sun Ra|Sun Ra Arkestra|
Herbie Hancock|Herbie Hancock & The Headhunters|hh
Weather Report||wr
Return to Forever||rtf
Chick Corea||
Mahavishnu Orchestra||mo
John McLaughlin||
Shakti||
Pat Metheny|Pat Metheny Group|pmg
Bela Fleck & the Flecktones|Béla Fleck & the Flecktones,Bela Fleck and the Flecktones|bfft
Bela Fleck|Béla Fleck|
New Grass Revival||ngr
David Grisman Quintet||dgq
Tony Rice|Tony Rice Unit|
Sam Bush|Sam Bush Band|
Del McCoury Band|The Del McCoury Band|
Bill Monroe|Bill Monroe & The Blue Grass Boys|
Punch Brothers||
Nickel Creek||
Chris Thile||
Alison Krauss & Union Station||
Old Crow Medicine Show|OCMS|ocms
The Avett Brothers|Avett Brothers|
Mumford & Sons||
Sturgill Simpson||
Tyler Childers||
Chris Stapleton||
Willie Nelson||wn
Waylon Jennings||
Johnny Cash||
Merle Haggard||
Townes Van Zandt||tvz
Guy Clark||
John Prine||jp
Steve Goodman||
Gillian Welch||gw
David Rawlings Machine|Dave Rawlings Machine|drm
Donna the Buffalo||
Acoustic Syndicate||
Bruce Hornsby|Bruce Hornsby & The Range,Bruce Hornsby & The Noisemakers|bh
Tom Waits||tw
Leonard Cohen||lc
Nick Cave & the Bad Seeds|Nick Cave and the Bad Seeds|
Patti Smith|Patti Smith Group|
Television||
Talking Heads||th
David Byrne||
Ramones|The Ramones|
Blondie||
Lou Reed||lr
The Velvet Underground|Velvet Underground|vu
Iggy Pop||
The Stooges||
MC5||
Todd Rundgren|Todd Rundgren's Utopia|
Utopia||
Big Star||
Cheap Trick||
The Replacements|Replacements|
Husker Du|Hüsker Dü|
Minutemen||
fIREHOSE||
Black Flag||
Fugazi||
Bad Brains||
Built to Spill|BTS|bts
Modest Mouse||
Death Cab for Cutie|DCFC|
The Flaming Lips|Flaming Lips|fl
The Decemberists|Decemberists|
Arcade Fire||
The National|National|
Bon Iver||
Fleet Foxes||
Iron & Wine|Iron and Wine|
Sufjan Stevens||
Elliott Smith||es
Jeff Buckley||
Tim Buckley||
Nick Drake||
Richard Thompson|Richard & Linda Thompson|rt
Fairport Convention||
Pentangle|The Pentangle|
Steeleye Span||
Cowboy Junkies||
Tragically Hip|The Tragically Hip|
Blue Rodeo||
Barenaked Ladies|BNL|bnl
The War on Drugs|War on Drugs|twod
Kurt Vile|Kurt Vile & the Violators|
King Gizzard & the Lizard Wizard|King Gizzard and the Lizard Wizard,King Gizzard|kglw
Khruangbin||
Vampire Weekend||
Phantogram||
LCD Soundsystem||
Beastie Boys||
Joe Bonamassa||
Gary Clark Jr.|Gary Clark Jr|
John Mayer|John Mayer Trio|jm
Susan Tedeschi||
Anders Osborne||
Trombone Shorty|Trombone Shorty & Orleans Avenue|
Dirty Dozen Brass Band||ddbb
Rebirth Brass Band||
Dr. John|Dr John|
Neville Brothers|The Neville Brothers|
Garaj Mahal||
Steve Kimock Band|SKB|skb
Steve Kimock|Steve Kimock & Friends|sk
KVHW||kvhw
Zero||zero
Jazz Is Dead||jid
Everyone Orchestra||
Assembly of Dust|AOD|aod
Reid Genauer||
Ryan Montbleau Band||
Brothers Past||bp
Benevento Russo Duo|Benevento-Russo Duo,The Duo|
Marco Benevento||
American Babies||
Garage A Trois||gat
Critters Buggin||
Stanton Moore||
RAQ||raq
U-Melt||umelt
Conspirator||
The Heavy Pets|Heavy Pets|
Zach Deputy||
EOTO||eoto
Pretty Lights||
Bassnectar||
Shpongle||
Ozric Tentacles||
Ween||ween
Gene Ween||
Cake||
They Might Be Giants|TMBG|tmbg
Violent Femmes||
Camper Van Beethoven||cvb
Cracker||
Counting Crows||cc
Gin Blossoms||
Matchbox Twenty||
Goo Goo Dolls||
Tori Amos||
Ani DiFranco||ad
Indigo Girls||ig
Norah Jones||
Diana Krall||
Alanis Morissette||
Sheryl Crow||
Sarah McLachlan||
Fiona Apple||
PJ Harvey||
Bjork|Björk|
Sigur Ros|Sigur Rós|
Mogwai||
Explosions in the Sky||
Godspeed You! Black Emperor|Godspeed You Black Emperor|gybe
Porcupine Tree||pt
Steven Wilson||
Marillion||
Dream Theater||dt
Opeth||
Transatlantic||
Spock's Beard||
Flower Kings|The Flower Kings|
Magma||
Premiata Forneria Marconi|PFM|
Golden Earring||
Focus||
Midnight Oil||
Crowded House||
Split Enz||
Hunters & Collectors||
INXS||
Men at Work||
Phil Lesh||
Mickey Hart||
Trey Anastasio||
Commander Cody||
Levon Helm||
Tom Petty||
John Mayall||
Elvis Costello||
Jason Isbell||
Robert Randolph||
Stevie Ray Vaughan||
Bob Marley||
David Grisman||
Alison Krauss||
Nick Cave||
Ryan Montbleau||
"""

/// room|city|region|country|other names — only rooms whose name points at one town.
let venueRows = """
Barton Hall|Ithaca|NY|USA|Barton Hall Cornell University,Cornell University
Madison Square Garden|New York|NY|USA|MSG
Fillmore East|New York|NY|USA|
Fillmore West|San Francisco|CA|USA|
Fillmore Auditorium San Francisco|San Francisco|CA|USA|
Winterland|San Francisco|CA|USA|Winterland Arena,Winterland Ballroom
Avalon Ballroom|San Francisco|CA|USA|
Carousel Ballroom|San Francisco|CA|USA|
The Warfield|San Francisco|CA|USA|Warfield Theatre,Warfield Theater,Warfield
Great American Music Hall|San Francisco|CA|USA|
Bill Graham Civic Auditorium|San Francisco|CA|USA|
Cow Palace|Daly City|CA|USA|
Kezar Stadium|San Francisco|CA|USA|
Slim's|San Francisco|CA|USA|
Bimbo's 365 Club|San Francisco|CA|USA|
Greek Theatre Berkeley|Berkeley|CA|USA|William Randolph Hearst Greek Theatre
Berkeley Community Theatre|Berkeley|CA|USA|Berkeley Community Theater
Keystone Berkeley|Berkeley|CA|USA|
Freight & Salvage|Berkeley|CA|USA|
Oakland Coliseum Arena|Oakland|CA|USA|Oakland-Alameda County Coliseum Arena,Oakland Alameda County Coliseum
Oakland Auditorium Arena|Oakland|CA|USA|Oakland Auditorium
Henry J. Kaiser Convention Center|Oakland|CA|USA|Henry J Kaiser Convention Center,Kaiser Convention Center
Fox Theater Oakland|Oakland|CA|USA|
Shoreline Amphitheatre|Mountain View|CA|USA|Shoreline Amphitheater
Frost Amphitheatre|Stanford|CA|USA|Frost Amphitheater,Laurence Frost Amphitheatre
Sweetwater Music Hall|Mill Valley|CA|USA|
Terrapin Crossroads|San Rafael|CA|USA|
The Catalyst|Santa Cruz|CA|USA|Catalyst
Hollywood Bowl|Los Angeles|CA|USA|
Hollywood Palladium|Los Angeles|CA|USA|
The Forum|Inglewood|CA|USA|Great Western Forum,LA Forum,Los Angeles Forum
Whisky a Go Go|West Hollywood|CA|USA|Whisky A Go-Go,The Whisky
The Roxy|West Hollywood|CA|USA|Roxy Theatre West Hollywood
The Troubadour|West Hollywood|CA|USA|Troubadour
The Wiltern|Los Angeles|CA|USA|Wiltern Theatre,Wiltern Theater
Shrine Auditorium|Los Angeles|CA|USA|Shrine Exposition Hall
Santa Monica Civic Auditorium|Santa Monica|CA|USA|Santa Monica Civic
Long Beach Arena|Long Beach|CA|USA|
Irvine Meadows Amphitheatre|Irvine|CA|USA|Irvine Meadows
Ventura County Fairgrounds|Ventura|CA|USA|
Santa Barbara Bowl|Santa Barbara|CA|USA|
Red Rocks Amphitheatre|Morrison|CO|USA|Red Rocks,Red Rocks Amphitheater
Boulder Theater|Boulder|CO|USA|Boulder Theatre
Fox Theatre Boulder|Boulder|CO|USA|
Folsom Field|Boulder|CO|USA|
Fillmore Auditorium Denver|Denver|CO|USA|
Ogden Theatre|Denver|CO|USA|Ogden Theater
Bluebird Theater|Denver|CO|USA|Bluebird Theatre
Cervantes' Masterpiece Ballroom|Denver|CO|USA|Cervantes Masterpiece Ballroom
Mishawaka Amphitheatre|Bellvue|CO|USA|Mishawaka Amphitheater
Dick's Sporting Goods Park|Commerce City|CO|USA|Dicks Sporting Goods Park
Fiddler's Green Amphitheatre|Greenwood Village|CO|USA|
Telluride Town Park|Telluride|CO|USA|
Capitol Theatre Port Chester|Port Chester|NY|USA|
Capitol Theatre Passaic|Passaic|NJ|USA|
Beacon Theatre|New York|NY|USA|Beacon Theater
Radio City Music Hall|New York|NY|USA|
Carnegie Hall|New York|NY|USA|
Lincoln Center|New York|NY|USA|
Avery Fisher Hall|New York|NY|USA|
Irving Plaza|New York|NY|USA|
Bowery Ballroom|New York|NY|USA|
Mercury Lounge|New York|NY|USA|
Roseland Ballroom|New York|NY|USA|
Hammerstein Ballroom|New York|NY|USA|
Wetlands Preserve|New York|NY|USA|Wetlands
CBGB|New York|NY|USA|CBGBs
The Bottom Line|New York|NY|USA|Bottom Line
Village Vanguard|New York|NY|USA|
Cafe Au Go Go|New York|NY|USA|
Palladium New York|New York|NY|USA|
Brooklyn Bowl|Brooklyn|NY|USA|
Barclays Center|Brooklyn|NY|USA|
Forest Hills Stadium|Queens|NY|USA|Forest Hills Tennis Stadium
Shea Stadium|Queens|NY|USA|
Nassau Veterans Memorial Coliseum|Uniondale|NY|USA|Nassau Coliseum,Nassau Veterans Coliseum
Jones Beach Theater|Wantagh|NY|USA|Jones Beach,Jones Beach Amphitheater,Nikon at Jones Beach Theater
Saratoga Performing Arts Center|Saratoga Springs|NY|USA|SPAC
Rochester Community War Memorial|Rochester|NY|USA|
Onondaga County War Memorial|Syracuse|NY|USA|
Carrier Dome|Syracuse|NY|USA|
Buffalo Memorial Auditorium|Buffalo|NY|USA|
Bethel Woods Center for the Arts|Bethel|NY|USA|Bethel Woods
Darien Lake Performing Arts Center|Darien Center|NY|USA|Darien Lake PAC,Darien Lake
Knickerbocker Arena|Albany|NY|USA|
Palace Theatre Albany|Albany|NY|USA|
Giants Stadium|East Rutherford|NJ|USA|
Brendan Byrne Arena|East Rutherford|NJ|USA|Meadowlands Arena,Continental Airlines Arena,Izod Center
Roosevelt Stadium|Jersey City|NJ|USA|
Stone Pony|Asbury Park|NJ|USA|The Stone Pony
PNC Bank Arts Center|Holmdel|NJ|USA|Garden State Arts Center
The Spectrum|Philadelphia|PA|USA|Spectrum,Philadelphia Spectrum,Wachovia Spectrum,CoreStates Spectrum
Tower Theater Upper Darby|Upper Darby|PA|USA|Tower Theatre Upper Darby
Electric Factory|Philadelphia|PA|USA|
Mann Center for the Performing Arts|Philadelphia|PA|USA|Mann Music Center,Mann Center
Theatre of Living Arts|Philadelphia|PA|USA|Theater of Living Arts,TLA
JFK Stadium|Philadelphia|PA|USA|
Hersheypark Stadium|Hershey|PA|USA|Hershey Park Stadium
Star Lake Amphitheatre|Burgettstown|PA|USA|Star Lake Amphitheater,Post-Gazette Pavilion
Stanley Theatre Pittsburgh|Pittsburgh|PA|USA|
Boston Garden|Boston|MA|USA|
Orpheum Theatre Boston|Boston|MA|USA|
Boston Tea Party|Boston|MA|USA|
Boston Music Hall|Boston|MA|USA|
Wang Center|Boston|MA|USA|
House of Blues Boston|Boston|MA|USA|
Paradise Rock Club|Boston|MA|USA|
Great Woods|Mansfield|MA|USA|Great Woods Center for the Performing Arts,Tweeter Center Mansfield,Great Woods Amphitheater
Worcester Centrum|Worcester|MA|USA|The Centrum,Centrum Centre
The Palladium Worcester|Worcester|MA|USA|
Tanglewood|Lenox|MA|USA|
Somerville Theatre|Somerville|MA|USA|
Pearl Street|Northampton|MA|USA|Pearl Street Nightclub,Pearl Street Ballroom
Calvin Theatre|Northampton|MA|USA|Calvin Theater
Iron Horse Music Hall|Northampton|MA|USA|Iron Horse
Hartford Civic Center|Hartford|CT|USA|
The Meadows Music Theatre|Hartford|CT|USA|Meadows Music Theater,Meadows Music Center
New Haven Coliseum|New Haven|CT|USA|New Haven Veterans Memorial Coliseum
Toad's Place|New Haven|CT|USA|Toads Place
Providence Civic Center|Providence|RI|USA|
Lupo's Heartbreak Hotel|Providence|RI|USA|Lupos Heartbreak Hotel
Cumberland County Civic Center|Portland|ME|USA|
State Theatre Portland|Portland|ME|USA|
Higher Ground|South Burlington|VT|USA|
The Flynn Theatre|Burlington|VT|USA|Flynn Theatre,Flynn Theater
Nectar's|Burlington|VT|USA|Nectars
Merriweather Post Pavilion|Columbia|MD|USA|Merriweather Post,MPP
Capital Centre|Landover|MD|USA|Capital Center Landover,US Air Arena
Baltimore Civic Center|Baltimore|MD|USA|
Ram's Head Live|Baltimore|MD|USA|Rams Head Live
9:30 Club|Washington|DC|USA|930 Club
RFK Stadium|Washington|DC|USA|Robert F Kennedy Stadium
DAR Constitution Hall|Washington|DC|USA|Constitution Hall
Wolf Trap|Vienna|VA|USA|Wolf Trap Farm Park,Wolf Trap Filene Center
The Birchmere|Alexandria|VA|USA|Birchmere
Hampton Coliseum|Hampton|VA|USA|
The NorVa|Norfolk|VA|USA|Norva
Norfolk Scope|Norfolk|VA|USA|The Scope,Norfolk Scope Arena
Richmond Coliseum|Richmond|VA|USA|
The Mosque|Richmond|VA|USA|
Trax|Charlottesville|VA|USA|Trax Nightclub
Lockn' Festival|Arrington|VA|USA|Lockn
Greensboro Coliseum|Greensboro|NC|USA|Greensboro Coliseum Complex
Walnut Creek Amphitheatre|Raleigh|NC|USA|Walnut Creek Amphitheater
Dean Smith Center|Chapel Hill|NC|USA|Dean E Smith Center
Cameron Indoor Stadium|Durham|NC|USA|
Cat's Cradle|Carrboro|NC|USA|Cats Cradle
The Orange Peel|Asheville|NC|USA|Orange Peel
Asheville Civic Center|Asheville|NC|USA|
Fox Theatre Atlanta|Atlanta|GA|USA|
The Omni|Atlanta|GA|USA|Omni Coliseum
Variety Playhouse|Atlanta|GA|USA|
Tabernacle|Atlanta|GA|USA|The Tabernacle
Georgia Theatre|Athens|GA|USA|Georgia Theater
40 Watt Club|Athens|GA|USA|40 Watt
Oak Mountain Amphitheatre|Pelham|AL|USA|Oak Mountain Amphitheater
Ryman Auditorium|Nashville|TN|USA|The Ryman
Exit/In|Nashville|TN|USA|Exit In
Mid-South Coliseum|Memphis|TN|USA|
Tennessee Theatre|Knoxville|TN|USA|
Bonnaroo|Manchester|TN|USA|Bonnaroo Music Festival,Bonnaroo Music & Arts Festival
Tipitina's|New Orleans|LA|USA|Tipitinas
Saenger Theatre New Orleans|New Orleans|LA|USA|
The Warehouse New Orleans|New Orleans|LA|USA|
Maple Leaf Bar|New Orleans|LA|USA|
Armadillo World Headquarters|Austin|TX|USA|Armadillo
Stubb's|Austin|TX|USA|Stubbs,Stubb's Bar-B-Q,Stubbs BBQ
Antone's|Austin|TX|USA|Antones
Austin City Limits Studio|Austin|TX|USA|
Gruene Hall|New Braunfels|TX|USA|
Alpine Valley Music Theatre|East Troy|WI|USA|Alpine Valley,Alpine Valley Music Theater
Dane County Coliseum|Madison|WI|USA|Dane County Memorial Coliseum
The Rave|Milwaukee|WI|USA|Eagles Ballroom
Riverside Theater Milwaukee|Milwaukee|WI|USA|
Auditorium Theatre|Chicago|IL|USA|Auditorium Theater
Aragon Ballroom|Chicago|IL|USA|
Uptown Theatre|Chicago|IL|USA|Uptown Theater
The Riviera Theatre|Chicago|IL|USA|Riviera Theatre,Riviera Theater
Vic Theatre|Chicago|IL|USA|The Vic,Vic Theater,The Vic Theatre
Metro Chicago|Chicago|IL|USA|Cabaret Metro
Soldier Field|Chicago|IL|USA|
United Center|Chicago|IL|USA|
Wrigley Field|Chicago|IL|USA|
Northerly Island|Chicago|IL|USA|
Rosemont Horizon|Rosemont|IL|USA|Allstate Arena
Poplar Creek Music Theater|Hoffman Estates|IL|USA|Poplar Creek
Assembly Hall Champaign|Champaign|IL|USA|
Deer Creek Music Center|Noblesville|IN|USA|Deer Creek,Deer Creek Amphitheatre,Verizon Wireless Music Center,Ruoff Home Mortgage Music Center
Market Square Arena|Indianapolis|IN|USA|
Richfield Coliseum|Richfield|OH|USA|The Coliseum at Richfield
Blossom Music Center|Cuyahoga Falls|OH|USA|
Riverbend Music Center|Cincinnati|OH|USA|
Cincinnati Music Hall|Cincinnati|OH|USA|
Riverfront Coliseum|Cincinnati|OH|USA|
Bogart's|Cincinnati|OH|USA|Bogarts
Agora Theatre|Cleveland|OH|USA|Agora Ballroom,Agora Theater
Nelsonville Music Festival|Nelsonville|OH|USA|
Newport Music Hall|Columbus|OH|USA|
Buckeye Lake Music Center|Hebron|OH|USA|Buckeye Lake
Cobo Hall|Detroit|MI|USA|Cobo Arena
Grande Ballroom|Detroit|MI|USA|
Saint Andrew's Hall|Detroit|MI|USA|St. Andrew's Hall
Joe Louis Arena|Detroit|MI|USA|
Pine Knob Music Theatre|Clarkston|MI|USA|Pine Knob,DTE Energy Music Theatre
The Palace of Auburn Hills|Auburn Hills|MI|USA|Palace of Auburn Hills
Hill Auditorium|Ann Arbor|MI|USA|
Crisler Arena|Ann Arbor|MI|USA|
The Ark|Ann Arbor|MI|USA|
First Avenue|Minneapolis|MN|USA|1st Avenue
Guthrie Theater|Minneapolis|MN|USA|
Roy Wilkins Auditorium|St. Paul|MN|USA|
Kiel Auditorium|St. Louis|MO|USA|Kiel Opera House
Fox Theatre St. Louis|St. Louis|MO|USA|Fabulous Fox Theatre
Mississippi Nights|St. Louis|MO|USA|
Sandstone Amphitheatre|Bonner Springs|KS|USA|Sandstone Amphitheater
Uptown Theater Kansas City|Kansas City|MO|USA|
Memorial Hall Kansas City|Kansas City|KS|USA|
Walnut Valley Festival|Winfield|KS|USA|
Cain's Ballroom|Tulsa|OK|USA|Cains Ballroom
Zoo Amphitheatre|Oklahoma City|OK|USA|Zoo Amphitheater
Salt Palace|Salt Lake City|UT|USA|
Thomas & Mack Center|Las Vegas|NV|USA|Thomas and Mack Center
Sam Boyd Silver Bowl|Las Vegas|NV|USA|Sam Boyd Stadium
Aladdin Theatre Las Vegas|Las Vegas|NV|USA|
MGM Grand Garden Arena|Las Vegas|NV|USA|
Compton Terrace|Tempe|AZ|USA|
Celebrity Theatre|Phoenix|AZ|USA|Celebrity Theater
Rialto Theatre Tucson|Tucson|AZ|USA|
Memorial Coliseum Portland|Portland|OR|USA|Portland Memorial Coliseum
Crystal Ballroom|Portland|OR|USA|
Roseland Theater|Portland|OR|USA|Roseland Theatre
Arlene Schnitzer Concert Hall|Portland|OR|USA|Schnitzer Concert Hall
Autzen Stadium|Eugene|OR|USA|
Hult Center|Eugene|OR|USA|
McDonald Theatre|Eugene|OR|USA|
Oregon Country Fairgrounds|Veneta|OR|USA|Old Renaissance Faire Grounds
The Gorge Amphitheatre|George|WA|USA|Gorge Amphitheatre,The Gorge,Gorge Amphitheater
Paramount Theatre Seattle|Seattle|WA|USA|
Moore Theatre|Seattle|WA|USA|Moore Theater,The Moore
The Showbox|Seattle|WA|USA|Showbox
Key Arena|Seattle|WA|USA|
Hec Edmundson Pavilion|Seattle|WA|USA|
Waikiki Shell|Honolulu|HI|USA|
PNE Coliseum|Vancouver|BC|Canada|Pacific Coliseum
Commodore Ballroom|Vancouver|BC|Canada|
Maple Leaf Gardens|Toronto|ON|Canada|
Massey Hall|Toronto|ON|Canada|
Molson Amphitheatre|Toronto|ON|Canada|Molson Amphitheater
Copps Coliseum|Hamilton|ON|Canada|
Montreal Forum|Montreal|QC|Canada|Forum de Montreal
Metropolis Montreal|Montreal|QC|Canada|
Royal Albert Hall|London||England|
Wembley Arena|London||England|Empire Pool,Empire Pool Wembley,Wembley Empire Pool
Wembley Stadium|London||England|
Hammersmith Odeon|London||England|Hammersmith Apollo,Labatt's Apollo
Rainbow Theatre|London||England|Rainbow Theater
Lyceum Theatre|London||England|Lyceum Ballroom,The Lyceum
Shepherd's Bush Empire|London||England|Shepherds Bush Empire
Brixton Academy|London||England|
Marquee Club|London||England|The Marquee
Earls Court|London||England|Earl's Court,Earls Court Arena
Alexandra Palace|London||England|
The Roundhouse|London||England|Roundhouse
Royal Festival Hall|London||England|
Hyde Park|London||England|
Bickershaw Festival|Wigan||England|
Knebworth Park|Stevenage||England|Knebworth
Free Trade Hall|Manchester||England|Manchester Free Trade Hall
Newcastle City Hall|Newcastle||England|
Birmingham NEC|Birmingham||England|NEC Arena
Glastonbury Festival|Pilton||England|Glastonbury
Usher Hall|Edinburgh||Scotland|
Playhouse Theatre Edinburgh|Edinburgh||Scotland|Edinburgh Playhouse
Barrowland Ballroom|Glasgow||Scotland|Barrowlands,Barrowland
Green's Playhouse|Glasgow||Scotland|
Vicar Street|Dublin||Ireland|
Slane Castle|Slane||Ireland|
Paradiso|Amsterdam||Netherlands|The Paradiso,Paradiso Grote Zaal
Melkweg|Amsterdam||Netherlands|
Concertgebouw|Amsterdam||Netherlands|
Ahoy|Rotterdam||Netherlands|Ahoy Hal,Sportpaleis Ahoy
Vredenburg|Utrecht||Netherlands|Muziekcentrum Vredenburg
Olympia|Paris||France|L'Olympia,Olympia Theatre Paris,Olympia Theater Paris
Le Zenith|Paris||France|Zenith de Paris
Bataclan|Paris||France|Le Bataclan
Tivoli Concert Hall|Copenhagen||Denmark|Tivolis Koncertsal,Tivoli Koncertsal,Tivoli Gardens
Vega Copenhagen|Copenhagen||Denmark|Store Vega
Falkoner Teatret|Copenhagen||Denmark|Falkoner Theatre,Falkoner Centret
Roskilde Festival|Roskilde||Denmark|
Jahrhunderthalle|Frankfurt||Germany|Jahrhundert Halle
Alte Oper|Frankfurt||Germany|
Festhalle Frankfurt|Frankfurt||Germany|
Musikhalle|Hamburg||Germany|Laeiszhalle
Grugahalle|Essen||Germany|
Rheinhalle Dusseldorf|Dusseldorf||Germany|
Philipshalle|Dusseldorf||Germany|
Kongress-Saal|Munich||Germany|Kongresssaal Deutsches Museum
Olympiahalle|Munich||Germany|
Circus Krone|Munich||Germany|Circus-Krone-Bau
Waldbuhne|Berlin||Germany|Waldbühne
Deutschlandhalle|Berlin||Germany|
Tempodrom|Berlin||Germany|
Hallenstadion|Zurich||Switzerland|
Montreux Casino|Montreux||Switzerland|
Montreux Jazz Festival|Montreux||Switzerland|
Wiener Stadthalle|Vienna||Austria|
Ancienne Belgique|Brussels||Belgium|
Vorst Nationaal|Brussels||Belgium|Forest National
Konserthuset Stockholm|Stockholm||Sweden|
Scandinavium|Gothenburg||Sweden|
Palau Sant Jordi|Barcelona||Spain|
Nippon Budokan|Tokyo||Japan|Budokan,日本武道館,武道館
Festival Hall Osaka|Osaka||Japan|
Sydney Opera House|Sydney||Australia|
Hordern Pavilion|Sydney||Australia|
Festival Hall Melbourne|Melbourne||Australia|
"""

let regionRows = """
AL Alabama|AK Alaska|AZ Arizona|AR Arkansas|CA California|CO Colorado|CT Connecticut|DE Delaware|FL Florida|GA Georgia|HI Hawaii|ID Idaho|IL Illinois|IN Indiana|IA Iowa|KS Kansas|KY Kentucky|LA Louisiana|ME Maine|MD Maryland|MA Massachusetts|MI Michigan|MN Minnesota|MS Mississippi|MO Missouri|MT Montana|NE Nebraska|NV Nevada|NH New Hampshire|NJ New Jersey|NM New Mexico|NY New York|NC North Carolina|ND North Dakota|OH Ohio|OK Oklahoma|OR Oregon|PA Pennsylvania|RI Rhode Island|SC South Carolina|SD South Dakota|TN Tennessee|TX Texas|UT Utah|VT Vermont|VA Virginia|WA Washington|WV West Virginia|WI Wisconsin|WY Wyoming|DC District of Columbia|PR Puerto Rico
"""
let provinceRows = """
AB Alberta|BC British Columbia|MB Manitoba|NB New Brunswick|NL Newfoundland|NS Nova Scotia|ON Ontario|PE Prince Edward Island|QC Quebec|SK Saskatchewan|NSW New South Wales|QLD Queensland|VIC Victoria
"""
let countryRows = """
USA,US,United States,United States of America,U.S.A.|England|Scotland|Wales|Northern Ireland|UK,United Kingdom,Great Britain,GB,U.K.|Ireland,Republic of Ireland|Canada,CAN|Netherlands,The Netherlands,Holland,NL,Nederland|Germany,West Germany,Deutschland,GER,East Germany|France,FR|Belgium,BE,Belgique,Belgie|Luxembourg|Switzerland,CH,Schweiz,Suisse|Austria,AT,Österreich|Italy,Italia,IT|Spain,España|Portugal|Denmark,DK,Danmark|Sweden,SE,Sverige|Norway,Norge|Finland,Suomi|Iceland,Ísland|Poland,Polska|Czech Republic,Czechoslovakia|Hungary|Yugoslavia|Croatia|Slovenia|Greece|Turkey|Israel|Egypt|Russia|Japan,JP,日本|Australia,AUS|New Zealand,NZ|Mexico|Jamaica|Brazil,Brasil|Argentina|Chile|Dominican Republic|Costa Rica|South Africa|India|China|South Korea|Singapore|Bahamas
"""

/// Towns common enough on tape labels to recognize without a comma or a state.
let cityRows = """
Aberdeen,Akron,Albany,Albuquerque,Alexandria,Allentown,Ames,Amherst,Amsterdam,Anaheim,Anchorage,Ann Arbor,Antwerp,Arcata,Arlington,Arnhem,Arrington,Asbury Park,Asheville,Ashland,Aspen,Athens,Atlanta,Atlantic City,Auburn,Auburn Hills,Augusta,Aurora,Austin,Avon,Bakersfield,Baltimore,Bangor,Barcelona,Basel,Baton Rouge,Belfast,Belgrade,Bend,Bergen,Berkeley,Berlin,Bern,Bethel,Bethlehem,Big Sky,Biloxi,Binghamton,Birmingham,Bloomington,Boise,Bologna,Bonn,Boone,Bordeaux,Boston,Boulder,Bozeman,Bradford,Breckenridge,Bremen,Brighton,Brisbane,Bristol,Bristow,Brooklyn,Brunswick,Brussels,Budapest,Buenos Aires,Buffalo,Burgettstown,Burlington,Calgary,Cambridge,Camden,Canandaigua,Canton,Carbondale,Cardiff,Carrboro,Cedar Rapids,Champaign,Chapel Hill,Charleston,Charlotte,Charlottesville,Chattanooga,Chicago,Chico,Christchurch,Cincinnati,Clarkston,Clemson,Cleveland,Clifton Park,Cologne,Colorado Springs,Columbia,Columbus,Commerce City,Concord,Copenhagen,Corvallis,Cork,Costa Mesa,Council Bluffs,Covington,Croydon,Crested Butte,Cuyahoga Falls,Dallas,Daly City,Davenport,Davis,Dayton,DeKalb,Del Mar,Denver,Des Moines,Detroit,Dortmund,Dresden,Dublin,Duluth,Durango,Durham,Dusseldorf,Düsseldorf,East Lansing,East Rutherford,East Troy,Easton,Edinburgh,Edmonton,Eindhoven,El Paso,Englewood,Erie,Essen,Eugene,Eureka,Evanston,Evansville,Fairfax,Falcon Ridge,Fargo,Fayetteville,Flagstaff,Flint,Florence,Fort Collins,Fort Lauderdale,Fort Wayne,Fort Worth,Frankfurt,Freiburg,Fresno,Fribourg,Gainesville,Garden City,Geneva,Genoa,Ghent,Glasgow,Glens Falls,Golden,Gothenburg,Grand Junction,Grand Rapids,Green Bay,Greensboro,Greenville,Groningen,Guelph,Hague,Halifax,Hamburg,Hamilton,Hampton,Hampton Beach,Hannover,Hanover,Hartford,Heidelberg,Helsinki,Hershey,Highgate,Hoboken,Holmdel,Honolulu,Horseheads,Houston,Hull,Huntington,Huntsville,Independence,Indianapolis,Indio,Inglewood,Innsbruck,Iowa City,Irvine,Isle of Wight,Ithaca,Jackson,Jacksonville,Jersey City,Jerusalem,Kalamazoo,Kansas City,Karlsruhe,Ketchum,Kingston,Kitchener,Knoxville,Köln,Kyoto,Lafayette,Laguna Beach,Lake Placid,Lake Tahoe,Lakeland,Lancaster,Landover,Lansing,Las Vegas,Lausanne,Lawrence,Leeds,Leicester,Leipzig,Lenox,Lexington,Lille,Lincoln,Lisbon,Little Rock,Liverpool,London,Long Beach,Los Angeles,Louisville,Lowell,Lubbock,Luxembourg,Lyon,Lyons,Macon,Madison,Madrid,Malmo,Manchester,Mannheim,Mansfield,Marseille,Melbourne,Memphis,Merriweather,Mexico City,Miami,Miami Beach,Middletown,Milan,Mill Valley,Milwaukee,Minneapolis,Missoula,Mobile,Monterey,Montpellier,Montreal,Montréal,Montreux,Morgantown,Morrison,Moscow,Mountain View,München,Munich,Muncie,Myrtle Beach,Nagoya,Nancy,Nantes,Napa,Nashville,New Brunswick,New Haven,New Orleans,New Paltz,New York,New York City,NYC,Newark,Newcastle,Newport,Newport News,Nice,Noblesville,Norfolk,Norman,Northampton,Northfield,Norwich,Nottingham,Nuremberg,Oakland,Ocean City,Ogden,Oklahoma City,Olympia,Omaha,Orlando,Orono,Osaka,Oslo,Ottawa,Oxford,Palo Alto,Paris,Park City,Pasadena,Passaic,Pensacola,Peoria,Perth,Philadelphia,Phoenix,Pittsburgh,Pittsfield,Plymouth,Port Chester,Portland,Portsmouth,Poughkeepsie,Prague,Princeton,Providence,Provo,Quebec City,Queens,Raleigh,Red Bank,Reno,Richfield,Richmond,Rio de Janeiro,Roanoke,Rochester,Rome,Rosemont,Rotterdam,Sacramento,Saginaw,Salem,Salina,Salt Lake City,San Antonio,San Bernardino,San Diego,San Francisco,San Jose,San Juan,San Luis Obispo,San Rafael,Santa Barbara,Santa Cruz,Santa Fe,Santa Monica,Santa Rosa,Sao Paulo,Sapporo,Saratoga,Saratoga Springs,Savannah,Schenectady,Scranton,Scottsdale,Seattle,Sebastopol,Sedona,Sheffield,Shreveport,Sioux Falls,Solana Beach,Somerville,South Bend,South Burlington,Southampton,Spokane,Springfield,St. Louis,Saint Louis,St. Paul,Saint Paul,St. Petersburg,Stamford,Stanford,Starkville,State College,Stateline,Steamboat Springs,Stockholm,Stockton,Stowe,Strasbourg,Stuttgart,Sunrise,Sydney,Syracuse,Tacoma,Tallahassee,Tampa,Tel Aviv,Telluride,Tempe,Terre Haute,The Hague,Tinley Park,Tokyo,Toledo,Topeka,Toronto,Toulouse,Towson,Trenton,Troy,Truckee,Tucson,Tulsa,Turin,Tuscaloosa,Uniondale,University Park,Upper Darby,Urbana,Utica,Utrecht,Vail,Valencia,Vancouver,Veneta,Venice,Ventura,Victoria,Vienna,Virginia Beach,Waco,Wallingford,Wantagh,Warsaw,Washington,Watkins Glen,Waterloo,Wellington,West Hollywood,West Lafayette,West Palm Beach,Wheeling,White Plains,White River Junction,Wichita,Wilkes-Barre,Williamsburg,Wilmington,Winnipeg,Winston-Salem,Winter Park,Woodstock,Worcester,Yokohama,York,Youngstown,Ypsilanti,Zurich,Zürich
"""

/// Country: towns there that share a name with no well-known American one.
let foreignRows = """
England: London,Liverpool,Leeds,Sheffield,Nottingham,Leicester,Brighton,Southampton,Coventry,Wolverhampton,Newcastle upon Tyne,Croydon,Milton Keynes,Stoke-on-Trent,Bournemouth,Ipswich,Aylesbury,Guildford,Hull,Derby,Knebworth,Glastonbury,Sunderland,Middlesbrough
Scotland: Edinburgh,Glasgow,Dundee,Inverness
Wales: Cardiff,Swansea
Northern Ireland: Belfast
Ireland: Dublin,Cork,Galway,Limerick,Slane
Netherlands: Amsterdam,Rotterdam,Utrecht,Eindhoven,Groningen,Arnhem,Nijmegen,Den Haag,The Hague,Tilburg,Haarlem,Leiden,Maastricht,Enschede,Zwolle,Den Bosch,Breda,Hengelo,Landgraaf
Belgium: Brussels,Bruxelles,Brussel,Antwerp,Antwerpen,Ghent,Gent,Liege,Leuven,Werchter,Brugge,Bruges,Hasselt,Charleroi
Germany: Berlin,Hamburg,Munich,München,Cologne,Köln,Koeln,Frankfurt,Frankfurt am Main,Düsseldorf,Duesseldorf,Stuttgart,Essen,Dortmund,Bremen,Hannover,Leipzig,Dresden,Nuremberg,Nürnberg,Mannheim,Karlsruhe,Freiburg,Heidelberg,Bonn,Münster,Bochum,Offenbach,Oberhausen,Bielefeld,Würzburg,Augsburg,Regensburg,Erlangen,Loreley,Wiesbaden,Mainz,Saarbrücken,Kiel,Ulm,Tübingen,Aachen,Kassel,Braunschweig,Ludwigshafen,Neu-Isenburg
France: Paris,Lyon,Marseille,Toulouse,Bordeaux,Lille,Nantes,Strasbourg,Montpellier,Rennes,Grenoble,Nîmes,Clermont-Ferrand,Dijon,Rouen,Reims,Antibes,Juan-les-Pins,Colmar
Switzerland: Zurich,Geneva,Genève,Basel,Bern,Lausanne,Montreux,Fribourg,Winterthur,Luzern,Lugano,Nyon
Austria: Vienna,Wien,Graz,Linz,Salzburg,Innsbruck,Wiesen
Italy: Rome,Roma,Milan,Milano,Turin,Torino,Bologna,Florence,Firenze,Genoa,Genova,Naples,Napoli,Verona,Venezia,Padova,Pisa,Perugia,Modena,Rimini,Udine,Pistoia,Mestre,Treviso,Brescia,Bari,Cesena
Spain: Madrid,Barcelona,Valencia,Sevilla,Bilbao,Zaragoza,San Sebastian,Benicassim,Mallorca
Portugal: Lisbon,Lisboa,Porto
Denmark: Copenhagen,København,Aarhus,Odense,Roskilde,Aalborg
Sweden: Stockholm,Gothenburg,Göteborg,Malmö,Lund,Uppsala,Hultsfred
Norway: Oslo,Bergen,Trondheim,Stavanger
Finland: Helsinki,Tampere,Turku,Seinajoki
Iceland: Reykjavik
Poland: Warsaw,Warszawa,Krakow,Gdansk,Poznan,Katowice,Wroclaw
Czech Republic: Prague,Praha,Brno
Hungary: Budapest
Croatia: Zagreb
Slovenia: Ljubljana
Greece: Thessaloniki
Turkey: Istanbul
Israel: Tel Aviv,Jerusalem,Haifa
Russia: Leningrad
Japan: Tokyo,Osaka,Nagoya,Yokohama,Kyoto,Sapporo,Fukuoka,Hiroshima,Sendai,Kobe,Kawasaki
Australia: Sydney,Brisbane,Adelaide,Perth,Canberra,Hobart,Byron Bay,Fremantle,Geelong
New Zealand: Auckland,Christchurch,Dunedin
Brazil: Sao Paulo,Rio de Janeiro,Belo Horizonte,Porto Alegre,Curitiba,Brasilia
Argentina: Buenos Aires
Mexico: Mexico City,Guadalajara,Cancun,Riviera Maya,Puerto Aventuras
Canada: Toronto,Montreal,Montréal,Vancouver,Ottawa,Calgary,Edmonton,Winnipeg,Quebec City,Halifax,Saskatoon,Kitchener,Guelph
Jamaica: Negril,Montego Bay
"""

/// More American towns with a stage or a campus.
let moreCityRows = """
Pomona,Falls Church,Bowling Green,Santa Clara,Santa Ana,San Mateo,San Marcos,San Bernardino,Petaluma,Marin City,Novato,Fairfax,Sausalito,Ojai,Paso Robles,Redding,Ukiah,Laytonville,Grass Valley,Nevada City,Quincy,Bolinas,Cotati,Healdsburg,Bend,Medford,Hood River,Bellingham,Everett,Redmond,Yakima,Walla Walla,Pullman,Coeur d'Alene,Sandpoint,Idaho Falls,Whitefish,Billings,Helena,Butte,Jackson Hole,Laramie,Cheyenne,Casper,Pueblo,Greeley,Loveland,Longmont,Nederland,Dillon,Frisco,Snowmass,Snowmass Village,Glenwood Springs,Keystone,Buena Vista,Salida,Pagosa Springs,Gunnison,Oklahoma City,Stillwater,Norman,Lawton,Denton,Fort Worth,Ft Worth,Ft Collins,Ft Lauderdale,Galveston,Corpus Christi,McAllen,Amarillo,Abilene,Beaumont,College Station,New Braunfels,Kerrville,Luckenbach,Bossier City,Houma,Lake Charles,Hattiesburg,Starkville,Gulfport,Pelham,Montgomery,Dothan,Auburn,Live Oak,Panama City,Fort Myers,Sarasota,Clearwater,Daytona Beach,Boca Raton,Coconut Grove,Key West,Pompano Beach,Jupiter,Decatur,Marietta,Alpharetta,Duluth,Statesboro,Valdosta,Spartanburg,Hilton Head,Clemson,Mount Pleasant,Winston-Salem,Black Mountain,Wilkesboro,Cullowhee,Rocky Mount,Floyd,Blacksburg,Harrisonburg,Fredericksburg,Lynchburg,Bristol,Johnson City,Murfreesboro,Manchester,Pikeville,Lexington,Covington,Huntington,Charles Town,Thornville,Oxford,Athens,Oberlin,Nelsonville,Mansfield,Sandusky,Kalamazoo,East Lansing,Marquette,Traverse City,Battle Creek,Royal Oak,Pontiac,Ferndale,Fort Wayne,Valparaiso,Gary,Terre Haute,DeKalb,Carbondale,Rockford,Joliet,Elgin,Evanston,Highland Park,Tinley Park,Davenport,Rock Island,Moline,Dubuque,Cedar Falls,Sioux City,La Crosse,LaCrosse,Eau Claire,Stevens Point,Oshkosh,Appleton,East Troy,Menomonie,Rochester,St Cloud,Mankato,Moorhead,Grand Forks,Bismarck,Rapid City,Sioux Falls,St Charles,Lake Ozark,Branson,Fayetteville,Hot Springs,Eureka Springs,Salina,Winfield,Potsdam,Oswego,Oneonta,Oneida,Geneseo,Brockport,Cortland,Hempstead,Stony Brook,Port Jefferson,Patchogue,Westbury,Bay Shore,Montauk,Woodbury,Cooperstown,Saugerties,Katonah,Tarrytown,Peekskill,Kingston,Rhinebeck,Morristown,Montclair,Sayreville,Asbury Park,Wildwood,Atlantic City,Teaneck,Hackensack,Lakewood,Millville,Bryn Mawr,Ardmore,West Chester,Harrisburg,Lancaster,Bloomsburg,Lewisburg,Altoona,Johnstown,Stroudsburg,Camp Hill,Newark,Frederick,Annapolis,College Park,Silver Spring,Rockville,Bethesda,Danbury,Bridgeport,Norwalk,Westport,Fairfield,New London,Storrs,Middletown,Waterbury,Willimantic,Pawtucket,Westerly,Charlestown,Waltham,Framingham,Hyannis,Truro,Falmouth,Great Barrington,North Adams,Fitchburg,Southbridge,Newburyport,Durham,Keene,Laconia,Gilford,Plymouth,Hanover,Montpelier,Rutland,Killington,Brattleboro,Castleton,Middlebury,Stowe,Waitsfield,Lewiston,Augusta,Brunswick,Waterville,Limestone,Maui,Hilo,Kahului,Lahaina,Fairbanks,Hoboken,Gothenburg NE
"""

/// Local and older names for towns: English name, then the others.
let cityAliasRows = """
Milan,Milano|Rome,Roma|Turin,Torino|Florence,Firenze|Genoa,Genova|Naples,Napoli|Venice,Venezia|Munich,München,Muenchen|Cologne,Köln,Koeln|Nuremberg,Nürnberg,Nuernberg|Düsseldorf,Duesseldorf|Vienna,Wien|Geneva,Genève,Genf|Zurich,Zürich,Zuerich|Gothenburg,Göteborg|Malmö,Malmoe|Copenhagen,København,Kobenhavn|Brussels,Bruxelles,Brussel|Antwerp,Antwerpen|Ghent,Gent|The Hague,Den Haag,'s-Gravenhage|Warsaw,Warszawa|Prague,Praha|Lisbon,Lisboa|Seville,Sevilla|Moscow,Moskva|New York,NYC,New York City,N.Y.C.|Tokyo,東京|Osaka,大阪|Nagoya,名古屋|Yokohama,横浜|Kyoto,京都|Sapporo,札幌|Fukuoka,福岡|Hiroshima,広島|Sendai,仙台|Montreal,Montréal|San Francisco,SF,S.F.|Los Angeles,L.A.|Philadelphia,Philly|Fort Collins,Ft. Collins|Fort Worth,Ft. Worth|Fort Lauderdale,Ft. Lauderdale|Washington,Washington DC
"""
