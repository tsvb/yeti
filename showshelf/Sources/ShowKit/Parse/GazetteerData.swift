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
Phil Lesh & Friends|Phil Lesh and Friends,Phil & Friends,Phil & Phriends,Phil Lesh & Phriends|paf,plf,phil,plq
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
Widespread Panic|WSP,Panic|wsp,wp
JoJo Hermann|John Hermann|
Brute.||brute
Allman Brothers Band|The Allman Brothers Band,Allman Brothers,The Allman Brothers,Allman Bros,Allman Bros Band,ABB,Allmans|abb,allmans
Gov't Mule|Mule,Government Mule,Govt Mule,Gov't. Mule|gm,mule,govtmule,gmule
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
Disco Biscuits|The Disco Biscuits,tDB,Biscuits|db,tdb,biscuits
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
Jefferson Airplane|Airplane|ja,airplane
Jefferson Starship||js
Quicksilver Messenger Service|Quicksilver|qms
Big Brother & the Holding Company|Big Brother and the Holding Company|bbhc
Janis Joplin||jj
Moby Grape||
Country Joe & the Fish||
Santana||santana
Creedence Clearwater Revival|CCR,Creedence|ccr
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
Bob Dylan|Bob Dylan and His Band,Dylan|bd,dylan
Bob Dylan & The Band|Bob Dylan and The Band|
The Band||tb,band
Levon Helm Band||lhb
Bruce Springsteen & the E Street Band|Bruce Springsteen and the E Street Band,Bruce Springsteen & The E-Street Band|bsesb
Bruce Springsteen|Springsteen|bs,boss,springsteen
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
Led Zeppelin|Led Zep,Zeppelin,Zep|lz,zep,ledzep
Page & Plant|Jimmy Page & Robert Plant|
Robert Plant||
Jeff Beck|Jeff Beck Group|jb
The Yardbirds|Yardbirds|
Jimi Hendrix|The Jimi Hendrix Experience,Jimi Hendrix Experience,Hendrix|jh,jhe,hendrix
Band of Gypsys||
Pink Floyd|Floyd|pf,floyd
David Gilmour||
Roger Waters||rw
Syd Barrett||
King Crimson||kc
Yes||yes
Genesis||genesis
Peter Gabriel||pg
Emerson, Lake & Palmer|ELP,Emerson Lake & Palmer,Emerson Lake and Palmer|elp
Jethro Tull|Tull|jt,tull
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
Black Sabbath|Sabbath|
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
The Black Crowes|Black Crowes,Crowes|bc,tbc,crowes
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
Iron Maiden|Maiden|
Judas Priest|Priest|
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
Lynyrd Skynyrd|Skynyrd|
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
Frank Zappa|Zappa|fz,zappa
Frank Zappa & The Mothers of Invention|Frank Zappa & The Mothers,FZ & Mothers,FZ & The Mothers,Zappa & Mothers,Zappa & The Mothers|
Mothers of Invention|The Mothers of Invention|moi
Captain Beefheart|Captain Beefheart & His Magic Band|
Dweezil Zappa||
Zappa Plays Zappa|ZPZ|zpz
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
Panic! at the Disco|Panic at the Disco|
At the Drive-In||
Bill Evans||
Sonny Rollins||
Dexter Gordon||
Art Blakey & The Jazz Messengers|Art Blakey and the Jazz Messengers,Art Blakey,The Jazz Messengers,Art Blakey's Jazz Messengers|
Ornette Coleman||
Eric Dolphy||
Cecil Taylor||
Pharoah Sanders|Pharoah Saunders|
Archie Shepp||
Albert Ayler||
McCoy Tyner||
Joe Henderson||
Wayne Shorter||
Freddie Hubbard||
Lee Morgan||
Horace Silver||
Hank Mobley||
Jackie McLean||
Bobby Hutcherson||
Cedar Walton||
Max Roach||
Elvin Jones||
Tony Williams Lifetime||
Keith Jarrett||
Gary Burton||
Jaco Pastorius||
Larry Coryell||
John Abercrombie||
Ralph Towner||
Oregon||
Jan Garbarek||
Enrico Rava||
Tomasz Stańko||
Esbjörn Svensson Trio|E.S.T.|
Brad Mehldau||
Joshua Redman||
Kurt Rosenwinkel||
Dave Holland||
Dave Douglas||
Bill Frisell||
John Zorn||
Masada||
Naked City||
Steve Lacy||
Mal Waldron||
Chet Baker||
Stan Getz||
Gerry Mulligan||
Dave Brubeck||
Paul Desmond||
Oscar Peterson||
Ahmad Jamal||
Dizzy Gillespie||
Charlie Parker||
Duke Ellington||
Count Basie||
Ella Fitzgerald||
Billie Holiday||
Sarah Vaughan||
Nina Simone||
Betty Carter||
Rahsaan Roland Kirk|Roland Kirk|
Yusef Lateef||
Art Ensemble of Chicago|The Art Ensemble of Chicago|
Anthony Braxton||
Sam Rivers||
Don Cherry||
Lester Bowie||
World Saxophone Quartet||
Abdullah Ibrahim|Dollar Brand|
Hugh Masekela||
Hiromi|Hiromi Uehara|
Kamasi Washington||
Robert Glasper||
Snarky Puppy||
The Bad Plus||
Vijay Iyer||
Peter Brötzmann||
Evan Parker||
Albert Mangelsdorff||
Schlippenbach Trio|Alexander von Schlippenbach Trio|
Klaus Doldinger's Passport||
Nucleus||
Joan Baez||
Pete Seeger||
Phil Ochs||
Tom Paxton||
Dave Van Ronk||
Tim Hardin||
Nanci Griffith||
Emmylou Harris||
Iris DeMent||
Greg Brown||
Bill Morrissey||
Cheryl Wheeler||
Patty Larkin||
Dar Williams||
Suzanne Vega||
Shawn Colvin||
Tracy Chapman||
Judy Collins||
Gordon Lightfoot||
Bert Jansch||
John Renbourn||
Sandy Denny||
John Martyn||
Martin Carthy||
Christy Moore||
Planxty||
The Bothy Band||
The Chieftains||
Clannad||
The Dubliners||
The Pogues||
The Waterboys||
Billy Bragg||
Kate Wolf||
Utah Phillips|U. Utah Phillips|
Stan Rogers||
Hazel Dickens & Alice Gerrard|Hazel & Alice|
Doc Watson||
Doc & Merle Watson||
Flatt & Scruggs||
The Stanley Brothers||
Ralph Stanley||
Jimmy Martin||
The Country Gentlemen||
The Seldom Scene||
J.D. Crowe & the New South|J.D. Crowe|
Lonesome River Band||
IIIrd Tyme Out|Russell Moore & IIIrd Tyme Out|
Tim O'Brien||
Hot Rize||
Uncle Earl||
The Klezmatics||
Anthrax||
Exodus||
Testament||
Kreator||
Sodom||
Destruction||
Celtic Frost||
Bathory||
Venom||
Mercyful Fate||
King Diamond||
Motörhead||
Saxon||
Diamond Head||
Dio||
Accept||
Scorpions||
Manowar||
Candlemass||
Saint Vitus||
Pentagram||
Sepultura||
Cannibal Corpse||
Morbid Angel||
Obituary||
Deicide||
Napalm Death||
Carcass||
Bolt Thrower||
Entombed||
Dismember||
At the Gates||
In Flames||
Meshuggah||
Mayhem||
Darkthrone||
Emperor||
Immortal||
Gorgoroth||
Neurosis||
Eyehategod||
Lamb of God||
Burn the Priest||
Mastodon||
Pantera||
Type O Negative||
Voivod||
GWAR||
Municipal Waste||
Minor Threat||
Circle Jerks||
Dead Kennedys||
Descendents||
Meat Puppets||
Cro-Mags||
Agnostic Front||
D.R.I.||
Suicidal Tendencies||
Corrosion of Conformity||
Misfits|The Misfits|
The Damned||
Buzzcocks||
Stiff Little Fingers||
The Undertones||
Gang of Four||
Wire||
The Fall||
Killing Joke||
Bauhaus||
Siouxsie and the Banshees|Siouxsie & The Banshees,Siouxsie|
Subhumans||
Discharge||
The Exploited||
The Ex||
Avail||
Brian Eno||
Status Quo||
Procol Harum||
The J. Geils Band||
Dave Mason||
Wet Willie||
NRBQ||
The Modern Lovers||
Suicide||
Talk Talk||
Echo & the Bunnymen||
The Psychedelic Furs||
Cocteau Twins||
Dead Can Dance||
My Bloody Valentine||
Ride||
Slowdive||
The Jesus and Mary Chain||
Spacemen 3||
Spiritualized||
Mercury Rev||
The Wedding Present||
Teenage Fanclub||
Swans||
The Breeders||
Throwing Muses||
Low||
Codeine||
Slint||
Tortoise||
Stereolab||
Boards of Canada||
Aphex Twin||
The Birthday Party||
Einstürzende Neubauten||
The Jayhawks||
Calexico||
Giant Sand||
Lucero||
Neko Case||
Big Thief||
Bettie Serveert||
Daryll-Ann||
Shearwater||
Sharon Van Etten||
MJ Lenderman||
Neu!||
Faust||
Amon Düül II||
Ash Ra Tempel||
Popol Vuh||
Embryo||
Guru Guru||
Ange||
Univers Zero||
Banco del Mutuo Soccorso||
Area||
Le Orme||
Perigeo||
Goblin||
Fabrizio De André|Fabrizio De Andre,De André,DeAndre|
Paolo Conte||
Lucio Dalla||
Lucio Battisti||
Franco Battiato||
Serge Gainsbourg||
Jacques Brel||
Georges Brassens||
Noir Désir||
Mano Negra||
Manu Chao||
Paco de Lucía||
Camarón de la Isla||
Triana||
Héroes del Silencio||
Soda Stereo||
Charly García||
Luis Alberto Spinetta||
Serú Girán||
Mercedes Sosa||
Astor Piazzolla||
Víctor Jara||
Inti-Illimani||
Silvio Rodríguez||
Buena Vista Social Club||
Café Tacvba|Café Tacuba|
Caifanes||
Os Mutantes|Mutantes|
Caetano Veloso||
Gilberto Gil||
Gal Costa||
Milton Nascimento||
Jorge Ben||
Hermeto Pascoal||
Egberto Gismonti||
Chico Science & Nação Zumbi||
Fela Kuti||
King Sunny Adé||
Ali Farka Touré||
Toumani Diabaté||
Salif Keita||
Youssou N'Dour||
Orchestra Baobab||
Tinariwen||
Mdou Moctar||
Bombino||
Mulatu Astatke||
Miriam Makeba||
Ladysmith Black Mambazo||
Lee "Scratch" Perry||
Ravi Shankar||
Anoushka Shankar||
Ali Akbar Khan||
Nusrat Fateh Ali Khan||
Zakir Hussain||
Trilok Gurtu||
Yellow Magic Orchestra||
Ryuichi Sakamoto||
Boredoms||
Boris||
Acid Mothers Temple||
Fishmans||
はっぴいえんど|Happy End|
四人囃子|Yonin Bayashi|
Kronos Quartet||
Philip Glass Ensemble||
Steve Reich||
Penguin Cafe Orchestra||
Yo-Yo Ma||
Silk Road Ensemble||
Glenn Gould||
Vladimir Horowitz||
Martha Argerich||
Arvo Pärt||
Jacques Loussier Trio|Jacques Loussier|
Nigel Kennedy||
Ludovico Einaudi||
Nils Frahm||
Max Richter||
Son House||
Mississippi John Hurt||
Skip James||
Etta James||
Aretha Franklin||
Otis Redding||
Al Green||
Curtis Mayfield||
Sam & Dave||
Earth, Wind & Fire||
Gil Scott-Heron||
Chicago Transit Authority||
Old 97's||
Songs: Ohia||
John Hartford||
The SteelDrivers||
Dry Branch Fire Squad||
Pert Near Sandstone||
Charlie Parr||
Mike Watt||
Magnolia Electric Co.||
The Bottle Rockets||
Slobberbone||
BR5-49||
Dale Watson||
Wayne Hancock||
Robbie Fulks||
Kelly Willis||
Bruce Robison||
Joe Ely||
Butch Hancock||
Jimmie Dale Gilmore||
Terry Allen||
Jerry Jeff Walker||
Ray Wylie Hubbard||
Blaze Foley||
Hayes Carll||
James McMurtry||
Slaid Cleaves||
Mary Gauthier||
Patty Griffin||
Christine Lavin||
Eric Andersen||
Ramblin' Jack Elliott||
Rosalie Sorrels||
Norman Blake||
Tut Taylor||
The Nashville Bluegrass Band||
Blue Highway||
Mountain Heart||
The Johnson Mountain Boys||
Jim & Jesse||
The Osborne Brothers||
Mac Wiseman||
Larry Sparks||
Balfa Brothers||
BeauSoleil||
Buckwheat Zydeco||
Clifton Chenier||
Boozoo Chavis||
Beau Jocque||
Steve Riley and the Mamou Playboys||
Flaco Jimenez||
Texas Tornados||
Tito Puente||
Eddie Palmieri||
Ray Barretto||
Celia Cruz||
Los Van Van||
Irakere||
Ruben Blades||
Willie Colon||
Hector Lavoe||
Maria Bethania||
Fito Paez||
Ebenezer Obey||
Baaba Maal||
Thomas Mapfumo||
Franco & TPOK Jazz||
Hariprasad Chaurasia||
Shivkumar Sharma||
Vilayat Khan||
Culture||
Israel Vibration||
Black Uhuru||
Third World||
Gregory Isaacs||
Dennis Brown||
Mad Professor||
The Skatalites||
Augustus Pablo||
Klaus Schulze||
Hatfield and the North||
Henry Cow||
Art Zoyd||
Samla Mammas Manna||
Jean-Luc Ponty||
Alain Bashung||
Jacques Higelin||
Dominique A||
Yann Tiersen||
Francesco De Gregori||
Czeslaw Niemen||
Kult||
Maanam||
Republika||
The Plastic People of the Universe||
Kino||
Akvarium||
Boris Grebenshchikov||
Les Rallizes Denudes||
Merzbow||
High Rise||
Ghost||
Keiji Haino||
Soul Asylum||
Big Black||
Shellac||
The Jesus Lizard||
Unwound||
Drive Like Jehu||
Jawbox||
Bikini Kill||
Sleater-Kinney||
Team Dresch||
Sebadoh||
Superchunk||
Archers of Loaf||
Polvo||
Galaxie 500||
Luna||
Lush||
Magazine||
Swell Maps||
The Sisters of Mercy||
The Go-Betweens||
The Triffids||
Hoodoo Gurus||
Radio Birdman||
The Saints||
Cold Chisel||
The Church||
The Chills||
The Clean||
Gorguts||
Cryptopsy||
Kataklysm||
Enslaved||
Coroner||
Autopsy||
Overkill||
Sleep||
Electric Wizard||
The Obsessed||
Kyuss||
Fu Manchu||
High on Fire||
David S. Ware||
Derek Bailey||
Dewey Redman||
Charlie Haden||
Paul Motian||
Johnny Griffin||
Phil Woods||
Zoot Sims||
Art Pepper||
Woody Shaw||
Tony Williams||
Carmen McRae||
Abbey Lincoln||
Bang on a Can All-Stars||
Steve Reich and Musicians||
Ohio Players||
Bootsy Collins||
Zapp||
Cameo||
The Bar-Kays||
Con Funk Shun||
Maze featuring Frankie Beverly||
Teddy Pendergrass||
Donny Hathaway||
Bobby Womack||
Johnnie Taylor||
Little Milton||
Bobby "Blue" Bland||
Z.Z. Hill||
Otis Clay||
Public Enemy||
Boogie Down Productions||
De La Soul||
A Tribe Called Quest||
Gang Starr||
Black Star||
The Pharcyde||
Digable Planets||
MF DOOM||
"""

/// main band|bands its members lead or led
let relativeRows = """
Grateful Dead|Jerry Garcia Band|Jerry Garcia|Jerry Garcia & Merl Saunders|Jerry Garcia & David Grisman|Jerry Garcia Acoustic Band|Jerry Garcia & John Kahn|Legion of Mary|Old & In the Way|Reconstruction|Dead & Company|The Dead|The Other Ones|Furthur|Phil Lesh & Friends|Phil Lesh|RatDog|Bob Weir|Bobby Weir & Wolf Bros|Kingfish|Bobby and the Midnites|Mickey Hart Band|Mickey Hart|Billy & the Kids|7 Walkers|New Riders of the Purple Sage|Robert Hunter|Dark Star Orchestra|Joe Russo's Almost Dead
Phish|Trey Anastasio Band|Trey Anastasio|Trey Anastasio Trio|Mike Gordon|Page McConnell|Vida Blue|Pork Tornado|Oysterhead|Ghosts of the Forest|Surrender to the Air
Widespread Panic|JoJo Hermann|Brute.
Allman Brothers Band|Gov't Mule|Warren Haynes|Derek Trucks Band|Tedeschi Trucks Band|Gregg Allman|Dickey Betts|Hour Glass
Dave Matthews Band|Dave Matthews|Dave Matthews & Tim Reynolds|Dave Matthews & Friends|Tim Reynolds
moe.|al.dente
Goose|Vasudo|Orebolo
Jerry Garcia Band|Legion of Mary|Reconstruction|Jerry Garcia & Merl Saunders
Primus|Les Claypool|Oysterhead
Wilco|Jeff Tweedy|Uncle Tupelo
The Beatles|John Lennon|Paul McCartney|George Harrison|Wings
Led Zeppelin|Page & Plant|Robert Plant
Pink Floyd|David Gilmour|Roger Waters|Syd Barrett
Frank Zappa|Dweezil Zappa
Dweezil Zappa|Zappa Plays Zappa
Ween|Gene Ween
The Black Crowes|Chris Robinson Brotherhood
Genesis|Peter Gabriel
"""

/// room|city|region|country|other names — only rooms whose name points at one town.
let venueRows = """
The Tivoli|Brisbane||Australia|
Beat Kitchen|Chicago|IL|USA|
Heineken Music Hall|Amsterdam||Netherlands|~HMH
Big Cypress Seminole Reservation||FL|USA|~Big Cypress
Liquid Room Tokyo|Tokyo||Japan|恵比寿リキッドルーム,リキッドルーム,Ebisu Liquid Room,Shinjuku Liquid Room
MASS MoCA|North Adams|MA|USA|Massachusetts Museum of Contemporary Art
Snow Ridge Ski Area|Turin|NY|USA|~Snow Ridge
Barton Hall|Ithaca|NY|USA|Barton Hall Cornell University,Cornell University
Madison Square Garden|New York|NY|USA|MSG
Fillmore East|New York|NY|USA|
Fillmore West|San Francisco|CA|USA|
Fillmore Auditorium San Francisco|San Francisco|CA|USA|Fillmore San Francisco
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
Whisky a Go Go|West Hollywood|CA|USA|Whisky A Go-Go,The Whisky,Whiskey a Go Go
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
Dick's Sporting Goods Park|Commerce City|CO|USA|~Dick's,Dicks Sporting Goods Park
Fiddler's Green Amphitheatre|Greenwood Village|CO|USA|
Telluride Town Park|Telluride|CO|USA|
Capitol Theatre Port Chester|Port Chester|NY|USA|~The Cap,The Cap Port Chester,Cap Theatre Port Chester
Capitol Theatre Passaic|Passaic|NJ|USA|
Beacon Theatre|New York|NY|USA|~The Beacon,Beacon Theater
Radio City Music Hall|New York|NY|USA|~Radio City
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
The Spectrum|Philadelphia|PA|USA|Philly Spectrum,Spectrum,Philadelphia Spectrum,Wachovia Spectrum,CoreStates Spectrum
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
Lupo's Heartbreak Hotel|Providence|RI|USA|~Lupo's,~Lupos,Lupos Heartbreak Hotel
Cumberland County Civic Center|Portland|ME|USA|
State Theatre Portland|Portland|ME|USA|
Higher Ground|South Burlington|VT|USA|
The Flynn Theatre|Burlington|VT|USA|Flynn Theatre,Flynn Theater
Nectar's|Burlington|VT|USA|Nectars
Merriweather Post Pavilion|Columbia|MD|USA|~Merriweather,Merriweather Post,MPP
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
40 Watt Club|Athens|GA|USA|40 Watt,The 40 Watt
Oak Mountain Amphitheatre|Pelham|AL|USA|Oak Mountain Amphitheater
Ryman Auditorium|Nashville|TN|USA|The Ryman
Exit/In|Nashville|TN|USA|Exit In
Mid-South Coliseum|Memphis|TN|USA|
Tennessee Theatre|Knoxville|TN|USA|
Bonnaroo|Manchester|TN|USA|Bonnaroo Music Festival,Bonnaroo Music & Arts Festival,Bonnaroo Music and Arts Festival
Tipitina's|New Orleans|LA|USA|Tipitinas
Saenger Theatre New Orleans|New Orleans|LA|USA|
The Warehouse New Orleans|New Orleans|LA|USA|
Maple Leaf Bar|New Orleans|LA|USA|
Armadillo World Headquarters|Austin|TX|USA|Armadillo
Stubb's|Austin|TX|USA|Stubbs,Stubb's Bar-B-Q,Stubbs BBQ,Stubb's BBQ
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
First Avenue|Minneapolis|MN|USA|1st Avenue,First Ave,1st Ave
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
Hammersmith Odeon|London||England|~Hammy O,Hammersmith Apollo,Labatt's Apollo
Rainbow Theatre|London||England|Rainbow Theater,The Rainbow,Finsbury Park Astoria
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
Knebworth Park|Stevenage||England|Knebworth,Knebworth House,Knebworth Festival
Free Trade Hall|Manchester||England|Manchester Free Trade Hall
Newcastle City Hall|Newcastle||England|City Hall Newcastle
Birmingham NEC|Birmingham||England|NEC Arena
Glastonbury Festival|Pilton||England|Glastonbury,Glastonbury Fayre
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
Vredenburg|Utrecht||Netherlands|Muziekcentrum Vredenburg,TivoliVredenburg
Olympia|Paris||France|L'Olympia,Olympia Theatre Paris,Olympia Theater Paris
Le Zenith|Paris||France|Zenith de Paris
Bataclan|Paris||France|Le Bataclan
Tivoli Concert Hall|Copenhagen||Denmark|Tivolis Koncertsal,Tivoli Koncertsal,Tivoli Gardens
Vega Copenhagen|Copenhagen||Denmark|Store Vega
Falkoner Teatret|Copenhagen||Denmark|Falkoner Theatre,Falkoner Centret
Roskilde Festival|Roskilde||Denmark|
Jahrhunderthalle|Frankfurt||Germany|Jahrhundert Halle,Jahrhunderthalle Hoechst
Alte Oper|Frankfurt||Germany|
Festhalle Frankfurt|Frankfurt||Germany|
Musikhalle|Hamburg||Germany|Laeiszhalle
Grugahalle|Essen||Germany|
Rheinhalle Dusseldorf|Dusseldorf||Germany|
Philipshalle|Dusseldorf||Germany|Philips Halle
Kongress-Saal|Munich||Germany|Kongresssaal Deutsches Museum
Olympiahalle|Munich||Germany|
Circus Krone|Munich||Germany|Circus-Krone-Bau
Waldbuhne|Berlin||Germany|Waldbühne
Deutschlandhalle|Berlin||Germany|
Tempodrom|Berlin||Germany|
Hallenstadion|Zurich||Switzerland|
Montreux Casino|Montreux||Switzerland|
Montreux Jazz Festival|Montreux||Switzerland|Casino de Montreux
Wiener Stadthalle|Vienna||Austria|Stadthalle Wien
Ancienne Belgique|Brussels||Belgium|AB Brussels,L'Ancienne Belgique
Vorst Nationaal|Brussels||Belgium|Forest National
Konserthuset Stockholm|Stockholm||Sweden|
Scandinavium|Gothenburg||Sweden|
Palau Sant Jordi|Barcelona||Spain|
Nippon Budokan|Tokyo||Japan|Budokan,日本武道館,武道館
Festival Hall Osaka|Osaka||Japan|
Sydney Opera House|Sydney||Australia|
Hordern Pavilion|Sydney||Australia|
Festival Hall Melbourne|Melbourne||Australia|
Station Inn|Nashville|TN|USA|The Station Inn
3rd & Lindsley|Nashville|TN|USA|3rd and Lindsley
Bluebird Cafe Nashville|Nashville|TN|USA|
Amoeba Music Hollywood|Hollywood|CA|USA|Amoeba Hollywood
Amoeba Music San Francisco|San Francisco|CA|USA|
McCabe's Guitar Shop|Santa Monica|CA|USA|McCabes Guitar Shop,McCabe's,McCabes
Ash Grove|Los Angeles|CA|USA|The Ash Grove
Universal Amphitheatre|Universal City|CA|USA|Universal Amphitheater,Gibson Amphitheatre
Pauley Pavilion|Los Angeles|CA|USA|
Los Angeles Memorial Coliseum|Los Angeles|CA|USA|LA Coliseum
Staples Center|Los Angeles|CA|USA|
Rose Bowl|Pasadena|CA|USA|
Belly Up Tavern|Solana Beach|CA|USA|
Humphrey's by the Bay|San Diego|CA|USA|Humphreys by the Bay,Humphrey's,Humphreys
San Diego Sports Arena|San Diego|CA|USA|
Golden Hall|San Diego|CA|USA|
Anaheim Stadium|Anaheim|CA|USA|
Cal Expo Amphitheatre|Sacramento|CA|USA|Cal Expo,Cal Expo Amphitheater
Boarding House San Francisco|San Francisco|CA|USA|
The Matrix San Francisco|San Francisco|CA|USA|
The Independent San Francisco|San Francisco|CA|USA|
Cafe du Nord|San Francisco|CA|USA|Cafe Du Nord
Bottom of the Hill|San Francisco|CA|USA|
Golden Gate Park|San Francisco|CA|USA|Golden Gate Park Polo Field,Golden Gate Park Polo Fields,Speedway Meadow
Longshoremen's Hall|San Francisco|CA|USA|
Masonic Auditorium San Francisco|San Francisco|CA|USA|
Lion's Share|San Anselmo|CA|USA|The Lion's Share
Keystone Palo Alto|Palo Alto|CA|USA|
Mystic Theatre|Petaluma|CA|USA|Mystic Theater
Hopmonk Tavern Novato|Novato|CA|USA|
Kuumbwa Jazz Center|Santa Cruz|CA|USA|
Laguna Seca|Monterey|CA|USA|Laguna Seca Raceway,Laguna Seca Recreation Area
Konocti Harbor|Kelseyville|CA|USA|Konocti Harbor Resort
Ventura Theatre|Ventura|CA|USA|Ventura Theater
McNichols Arena|Denver|CO|USA|McNichols Sports Arena
Rainbow Music Hall|Denver|CO|USA|
Mammoth Gardens|Denver|CO|USA|
Paramount Theatre Denver|Denver|CO|USA|
Aggie Theatre|Fort Collins|CO|USA|Aggie Theater
Mishawaka Inn|Bellvue|CO|USA|
Double Diamond|Aspen|CO|USA|The Double Diamond
Belly Up Aspen|Aspen|CO|USA|
Wheeler Opera House|Aspen|CO|USA|
Sheridan Opera House|Telluride|CO|USA|
Gothic Theatre|Englewood|CO|USA|Gothic Theater
Gerald R Ford Amphitheater|Vail|CO|USA|Gerald R. Ford Amphitheatre
State Bridge Lodge|Bond|CO|USA|State Bridge
Academy of Music New York|New York|NY|USA|
Academy of Music Philadelphia|Philadelphia|PA|USA|
Academy of Music Northampton|Northampton|MA|USA|
Town Hall New York|New York|NY|USA|
Apollo Theater New York|New York|NY|USA|
A&R Studios|New York|NY|USA|A & R Studios,A&R Recording Studios
Electric Lady Studios|New York|NY|USA|
Lone Star Roadhouse|New York|NY|USA|
Max's Kansas City|New York|NY|USA|Maxs Kansas City
Tramps New York|New York|NY|USA|
Terminal 5|New York|NY|USA|
Webster Hall|New York|NY|USA|
Bowery Electric|New York|NY|USA|
Le Poisson Rouge|New York|NY|USA|(Le) Poisson Rouge
Blue Note New York|New York|NY|USA|
Birdland New York|New York|NY|USA|
Yankee Stadium|Bronx|NY|USA|
Gaelic Park|Bronx|NY|USA|
Felt Forum|New York|NY|USA|
Randall's Island|New York|NY|USA|Randalls Island
Central Park SummerStage|New York|NY|USA|Summerstage
Wollman Rink|New York|NY|USA|Wollman Skating Rink
My Father's Place|Roslyn|NY|USA|My Fathers Place
Westbury Music Fair|Westbury|NY|USA|
Bearsville Theater|Bearsville|NY|USA|Bearsville Theatre
Levon Helm Studios|Woodstock|NY|USA|
Watkins Glen Grand Prix Racecourse|Watkins Glen|NY|USA|Watkins Glen Grand Prix Course
Glens Falls Civic Center|Glens Falls|NY|USA|
Times Union Center|Albany|NY|USA|Pepsi Arena
RPI Fieldhouse|Troy|NY|USA|RPI Field House
Rich Stadium|Orchard Park|NY|USA|
Wellmont Theatre|Montclair|NJ|USA|Wellmont Theater
Starland Ballroom|Sayreville|NJ|USA|
Boardwalk Hall|Atlantic City|NJ|USA|
Main Point|Bryn Mawr|PA|USA|The Main Point
Keswick Theatre|Glenside|PA|USA|Keswick Theater
Ardmore Music Hall|Ardmore|PA|USA|
Trocadero Theatre|Philadelphia|PA|USA|The Trocadero,Trocadero,The Troc
World Cafe Live|Philadelphia|PA|USA|
WXPN World Cafe|Philadelphia|PA|USA|World Cafe,The World Cafe,World Cafe WXPN
Penn's Landing|Philadelphia|PA|USA|Penns Landing
Three Rivers Stadium|Pittsburgh|PA|USA|
Pittsburgh Civic Arena|Pittsburgh|PA|USA|Mellon Arena
Syria Mosque|Pittsburgh|PA|USA|
Rec Hall|University Park|PA|USA|Rec Hall Penn State University
Stabler Arena|Bethlehem|PA|USA|
Croc Rock|Allentown|PA|USA|Crocodile Rock,Crocodile Rock Cafe
Schaefer Stadium|Foxborough|MA|USA|Sullivan Stadium,Foxboro Stadium
Passim|Cambridge|MA|USA|Club Passim
Nightstage|Cambridge|MA|USA|
Jonathan Swift's|Cambridge|MA|USA|
Berklee Performance Center|Boston|MA|USA|
Avalon Boston|Boston|MA|USA|
Cape Cod Coliseum|South Yarmouth|MA|USA|
Cape Cod Melody Tent|Hyannis|MA|USA|
Springfield Civic Center|Springfield|MA|USA|
Palace Theatre Waterbury|Waterbury|CT|USA|
Mohegan Sun Arena|Uncasville|CT|USA|
Dillon Stadium|Hartford|CT|USA|
The Strand Providence|Providence|RI|USA|
Fort Adams State Park|Newport|RI|USA|
Memorial Auditorium Burlington|Burlington|VT|USA|
Hunt's|Burlington|VT|USA|
Shelburne Museum|Shelburne|VT|USA|
Cumberland Civic Center|Portland|ME|USA|
Verizon Center|Washington|DC|USA|MCI Center
Lisner Auditorium|Washington|DC|USA|
The Bayou|Washington|DC|USA|
The Cellar Door|Washington|DC|USA|Cellar Door
Blues Alley|Washington|DC|USA|
Baltimore Arena|Baltimore|MD|USA|
Cole Field House|College Park|MD|USA|
Painters Mill Music Fair|Owings Mills|MD|USA|
Jiffy Lube Live|Bristow|VA|USA|Nissan Pavilion
Virginia Beach Amphitheater|Virginia Beach|VA|USA|
John Paul Jones Arena|Charlottesville|VA|USA|
Charlotte Coliseum|Charlotte|NC|USA|
Winston-Salem Memorial Coliseum|Winston-Salem|NC|USA|LJVM Coliseum
Reynolds Coliseum|Raleigh|NC|USA|
Lincoln Theatre Raleigh|Raleigh|NC|USA|
Amos' Southend|Charlotte|NC|USA|Amos Southend
Chastain Park Amphitheatre|Atlanta|GA|USA|Chastain Park
Philips Arena|Atlanta|GA|USA|
Smith's Olde Bar|Atlanta|GA|USA|Smiths Olde Bar
Great Southeast Music Hall|Atlanta|GA|USA|
Macon City Auditorium|Macon|GA|USA|
Suwannee Music Park|Live Oak|FL|USA|Spirit of the Suwannee Music Park,Spirit of the Suwannee
Lakeland Civic Center|Lakeland|FL|USA|
Hollywood Sportatorium|Hollywood|FL|USA|Sportatorium
Bayfront Center|St. Petersburg|FL|USA|
Jannus Landing|St. Petersburg|FL|USA|
Skipper's Smokehouse|Tampa|FL|USA|Skippers Smokehouse
Boutwell Auditorium|Birmingham|AL|USA|
Zydeco Birmingham|Birmingham|AL|USA|
Municipal Auditorium New Orleans|New Orleans|LA|USA|
Superdome|New Orleans|LA|USA|Louisiana Superdome
Howlin' Wolf New Orleans|New Orleans|LA|USA|
UNO Lakefront Arena|New Orleans|LA|USA|Kiefer Lakefront Arena
New Orleans Arena|New Orleans|LA|USA|
Fair Grounds Race Course|New Orleans|LA|USA|
Liberty Hall Houston|Houston|TX|USA|
Old Quarter Houston|Houston|TX|USA|
Fitzgerald's|Houston|TX|USA|Fitzgeralds
Sam Houston Coliseum|Houston|TX|USA|
Frank Erwin Center|Austin|TX|USA|
La Zona Rosa|Austin|TX|USA|
Continental Club Austin|Austin|TX|USA|
Cactus Cafe|Austin|TX|USA|
Gilley's|Pasadena|TX|USA|Gilleys
Zilker Park|Austin|TX|USA|
Reunion Arena|Dallas|TX|USA|
Starplex Amphitheatre|Dallas|TX|USA|Coca-Cola Starplex,Starplex
Tarrant County Convention Center|Fort Worth|TX|USA|
Barton Coliseum|Little Rock|AR|USA|
Summit Houston|Houston|TX|USA|
Marcus Amphitheater|Milwaukee|WI|USA|Marcus Amphitheatre
Shank Hall|Milwaukee|WI|USA|
Barrymore Theatre|Madison|WI|USA|Barrymore Theater
Alliant Energy Center|Madison|WI|USA|
Lounge Ax|Chicago|IL|USA|
Park West|Chicago|IL|USA|
Old Town School of Folk Music|Chicago|IL|USA|
Chicago Stadium|Chicago|IL|USA|
International Amphitheatre|Chicago|IL|USA|
Arie Crown Theatre|Chicago|IL|USA|Arie Crown Theater
Double Door|Chicago|IL|USA|
Schubas|Chicago|IL|USA|Schuba's,Schubas Tavern
Kinetic Playground|Chicago|IL|USA|
Bill's Blues Bar|Evanston|IL|USA|
Mabel's|Champaign|IL|USA|
World Music Theatre|Tinley Park|IL|USA|World Music Theater,New World Music Theatre
Mississippi River Festival|Edwardsville|IL|USA|
Bluebird Nightclub Bloomington|Bloomington|IN|USA|
Second Story Bloomington|Bloomington|IN|USA|
Egyptian Room|Indianapolis|IN|USA|
Murat Theatre|Indianapolis|IN|USA|Murat Theater
Public Auditorium Cleveland|Cleveland|OH|USA|
Beachland Ballroom|Cleveland|OH|USA|
Polaris Amphitheater|Columbus|OH|USA|
Legend Valley|Thornville|OH|USA|
Hara Arena|Dayton|OH|USA|
Freedom Hall|Louisville|KY|USA|
Louisville Gardens|Louisville|KY|USA|
Rupp Arena|Lexington|KY|USA|
Louisville Palace|Louisville|KY|USA|
Headliners Music Hall|Louisville|KY|USA|
Masonic Temple Detroit|Detroit|MI|USA|
Pontiac Silverdome|Pontiac|MI|USA|
Meadow Brook Music Theatre|Rochester|MI|USA|Meadowbrook Music Festival,Meadow Brook Music Festival
Blind Pig|Ann Arbor|MI|USA|The Blind Pig
Wings Stadium|Kalamazoo|MI|USA|
The Cabooze|Minneapolis|MN|USA|Cabooze
Orpheum Theatre Minneapolis|Minneapolis|MN|USA|
Turf Club St. Paul|St. Paul|MN|USA|
Duluth Entertainment Convention Center|Duluth|MN|USA|
The Pageant|St. Louis|MO|USA|Pageant
Blueberry Hill|St. Louis|MO|USA|Blueberry Hill Duck Room
Riverport Amphitheatre|Maryland Heights|MO|USA|Riverport Amphitheater
Cowtown Ballroom|Kansas City|MO|USA|
Arrowhead Stadium|Kansas City|MO|USA|
Kemper Arena|Kansas City|MO|USA|
Starlight Theatre|Kansas City|MO|USA|Starlight Theater
Liberty Hall Lawrence|Lawrence|KS|USA|
The Bottleneck|Lawrence|KS|USA|Bottleneck
Ranch Bowl|Omaha|NE|USA|
Pershing Auditorium|Lincoln|NE|USA|
Kiva Auditorium|Albuquerque|NM|USA|
Paolo Soleri Amphitheater|Santa Fe|NM|USA|Paolo Soleri,Paolo Soleri Amphitheatre
Mesa Amphitheatre|Mesa|AZ|USA|Mesa Amphitheater
Desert Sky Pavilion|Phoenix|AZ|USA|Blockbuster Desert Sky Pavilion
The Joint|Las Vegas|NV|USA|
Lawlor Events Center|Reno|NV|USA|
Hard Rock Hotel Las Vegas|Las Vegas|NV|USA|
Park West Ski Area|Park City|UT|USA|
Delta Center|Salt Lake City|UT|USA|
The Zephyr Club|Salt Lake City|UT|USA|Zephyr Club
Wilma Theatre|Missoula|MT|USA|Wilma Theater
Adams Field House|Missoula|MT|USA|
Mangy Moose|Teton Village|WY|USA|Mangy Moose Saloon
Neptune Theatre|Seattle|WA|USA|Neptune Theater
Tractor Tavern|Seattle|WA|USA|
Paramount Northwest|Seattle|WA|USA|
Kingdome|Seattle|WA|USA|The Kingdome
Marymoor Park|Redmond|WA|USA|
Tacoma Dome|Tacoma|WA|USA|
Spokane Coliseum|Spokane|WA|USA|
La Luna|Portland|OR|USA|
Rose Garden Arena|Portland|OR|USA|
Aladdin Theater Portland|Portland|OR|USA|
Horning's Hideout|North Plains|OR|USA|Hornings Hideout
WOW Hall|Eugene|OR|USA|W.O.W. Hall
Cuthbert Amphitheater|Eugene|OR|USA|Cuthbert Amphitheatre
Britt Pavilion|Jacksonville|OR|USA|Britt Festival
Lahaina Civic Center|Lahaina|HI|USA|
Neal Blaisdell Center|Honolulu|HI|USA|Blaisdell Arena,Neal S. Blaisdell Center
Queen Elizabeth Theatre Vancouver|Vancouver|BC|Canada|
Thunderbird Stadium|Vancouver|BC|Canada|
Agrodome|Vancouver|BC|Canada|
Stampede Corral|Calgary|AB|Canada|
Saddledome|Calgary|AB|Canada|
Winnipeg Arena|Winnipeg|MB|Canada|
El Mocambo|Toronto|ON|Canada|
Horseshoe Tavern|Toronto|ON|Canada|
Varsity Stadium|Toronto|ON|Canada|
O'Keefe Centre|Toronto|ON|Canada|
Convocation Hall Toronto|Toronto|ON|Canada|
Ontario Place Forum|Toronto|ON|Canada|
Danforth Music Hall|Toronto|ON|Canada|
Kitchener Memorial Auditorium|Kitchener|ON|Canada|
Ottawa Civic Centre|Ottawa|ON|Canada|
Place des Arts|Montreal|QC|Canada|
Bell Centre|Montreal|QC|Canada|Molson Centre
Le Spectrum|Montreal|QC|Canada|Spectrum de Montreal
Place des Nations|Montreal|QC|Canada|
Colisée de Québec|Quebec City|QC|Canada|Colisee de Quebec
BBC Maida Vale Studios|London||England|Maida Vale Studios,BBC Maida Vale,Maida Vale,Maida Vale 1,Maida Vale 2,Maida Vale 3,Maida Vale 4,Maida Vale 5,Maida Vale Studio 4,BBC Maida Vale Studio 4
BBC Paris Theatre|London||England|
Ronnie Scott's|London||England|Ronnie Scotts,Ronnie Scott's Jazz Club
100 Club|London||England|The 100 Club
Dingwalls|London||England|
Middle Earth|London||England|
UFO Club|London||England|
Crystal Palace Bowl|London||England|
Hope & Anchor|London||England|Hope and Anchor
Town & Country Club|London||England|Town and Country Club
Queen Elizabeth Hall|London||England|
Drury Lane Theatre|London||England|Theatre Royal Drury Lane
Union Chapel|London||England|
Milton Keynes National Bowl|Milton Keynes||England|National Bowl,Milton Keynes Bowl
Friars|Aylesbury||England|Friars Aylesbury
Donington Park|Castle Donington||England|
Bingley Hall|Stafford||England|
Birmingham Odeon|Birmingham||England|
Birmingham Town Hall|Birmingham||England|
Leeds University Refectory|Leeds||England|Leeds Refectory,University Refectory Leeds
Sheffield City Hall|Sheffield||England|
Manchester Apollo|Manchester||England|
The Haçienda|Manchester||England|Hacienda
Colston Hall|Bristol||England|
Brighton Dome|Brighton||England|The Dome Brighton
Southampton Guildhall|Southampton||England|
Cardiff Capitol|Cardiff||Wales|
Glasgow Apollo|Glasgow||Scotland|
King Tut's Wah Wah Hut|Glasgow||Scotland|King Tuts Wah Wah Hut,King Tut's
Caird Hall|Dundee||Scotland|
Ulster Hall|Belfast||Northern Ireland|
Whelan's|Dublin||Ireland|Whelans
Olympia Theatre Dublin|Dublin||Ireland|
RDS Arena|Dublin||Ireland|RDS Dublin
De Doelen|Rotterdam||Netherlands|
De Oosterpoort|Groningen||Netherlands|Oosterpoort
Vera Groningen|Groningen||Netherlands|
Carré|Amsterdam||Netherlands|Theater Carré,Koninklijk Theater Carré
Pinkpop|Landgraaf||Netherlands|
013|Tilburg||Netherlands|Poppodium 013
Rock Werchter|Werchter||Belgium|Torhout Werchter
Effenaar|Eindhoven||Netherlands|
Palais des Sports Paris|Paris||France|
Élysée Montmartre|Paris||France|Elysee Montmartre
Salle Pleyel|Paris||France|
La Cigale|Paris||France|
New Morning|Paris||France|
Pavillon de Paris|Paris||France|
Le Transbordeur|Villeurbanne||France|Transbordeur
Halle Tony Garnier|Lyon||France|
Loreley Amphitheater|St. Goarshausen||Germany|Freilichtbühne Loreley,Loreleyfelsen
Westfalenhalle|Dortmund||Germany|Westfalenhallen
Stadthalle Offenbach|Offenbach||Germany|
Große Freiheit 36|Hamburg||Germany|Grosse Freiheit 36
Star-Club|Hamburg||Germany|Star Club Hamburg
Fabrik Hamburg|Hamburg||Germany|
Markthalle Hamburg|Hamburg||Germany|
Ernst-Merck-Halle|Hamburg||Germany|Ernst Merck Halle
Alabamahalle|Munich||Germany|Alabama Halle
Quasimodo|Berlin||Germany|
SO36|Berlin||Germany|SO 36
Quartier Latin Berlin|Berlin||Germany|
Batschkapp|Frankfurt||Germany|
E-Werk Köln|Cologne||Germany|
Sporthalle Köln|Cologne||Germany|
Rock am Ring|Nürburg||Germany|
Volkshaus Zürich|Zurich||Switzerland|
Rote Fabrik|Zurich||Switzerland|
Gurtenfestival|Bern||Switzerland|
Palalido|Milan||Italy|
Vigorelli|Milan||Italy|Velodromo Vigorelli
Stadio San Siro|Milan||Italy|San Siro,Stadio Giuseppe Meazza
Arena di Verona|Verona||Italy|
Piper Club|Rome||Italy|
Teatro Tendastrisce|Rome||Italy|Teatro Tenda a Strisce
Sala Razzmatazz|Barcelona||Spain|Razzmatazz
Pabellón del Real Madrid|Madrid||Spain|
Johanneshovs Isstadion|Stockholm||Sweden|
Gröna Lund|Stockholm||Sweden|Grona Lund
Fasching|Stockholm||Sweden|
Globen|Stockholm||Sweden|
Ullevi|Göteborg||Sweden|Nya Ullevi
Konserthuset Göteborg|Göteborg||Sweden|
Brøndby Hallen|Copenhagen||Denmark|Brondby Hallen
Montmartre Copenhagen|Copenhagen||Denmark|Jazzhus Montmartre
KB Hallen|Copenhagen||Denmark|KB-Hallen
Chateau Neuf|Oslo||Norway|
Rockefeller|Oslo||Norway|Rockefeller Music Hall
Ekeberghallen|Oslo||Norway|
Kulttuuritalo|Helsinki||Finland|
Tavastia|Helsinki||Finland|Tavastia Klubi
Sala Kongresowa|Warsaw||Poland|
Luzhniki Stadium|Moscow||Russia|Luzhniki
Orchard Hall|Tokyo||Japan|オーチャードホール,Bunkamura Orchard Hall
Shibuya Public Hall|Tokyo||Japan|渋谷公会堂,Shibuya Kokaido
Tokyo Dome|Tokyo||Japan|東京ドーム
Nakano Sunplaza|Tokyo||Japan|中野サンプラザ,Nakano Sun Plaza
Hibiya Open-Air Concert Hall|Tokyo||Japan|日比谷野外音楽堂,日比谷野外大音楽堂,Hibiya Yagai Ongakudo
Tokyo Koseinenkin Kaikan|Tokyo||Japan|東京厚生年金会館,新宿厚生年金会館,Shinjuku Koseinenkin Kaikan
Yoyogi National Gymnasium|Tokyo||Japan|国立代々木競技場,Yoyogi Olympic Pool
Blue Note Tokyo|Tokyo||Japan|ブルーノート東京
Club Quattro Shibuya|Tokyo||Japan|渋谷クラブクアトロ,Shibuya Club Quattro
Osaka-jo Hall|Osaka||Japan|大阪城ホール,Osaka Castle Hall,Osakajo Hall
Osaka Festival Hall|Osaka||Japan|大阪フェスティバルホール
Osaka Koseinenkin Kaikan|Osaka||Japan|大阪厚生年金会館
Yokohama Arena|Yokohama||Japan|横浜アリーナ
Nagoya City Public Hall|Nagoya||Japan|名古屋市公会堂,Nagoya Shi Kokaido
Kyoto Kaikan|Kyoto||Japan|京都会館
Enmore Theatre|Sydney||Australia|
Randwick Racecourse|Sydney||Australia|
Myer Music Bowl|Melbourne||Australia|Sidney Myer Music Bowl
Palais Theatre Melbourne|Melbourne||Australia|
Corner Hotel|Melbourne||Australia|The Corner Hotel
Thebarton Theatre|Adelaide||Australia|
Western Springs|Auckland||New Zealand|Western Springs Stadium
Keystone Korner|San Francisco|CA|USA|
Cropredy Festival|Cropredy||England|Fairport's Cropredy Convention,Cropredy Convention,Cropredy,Cropredy Reunion Festival
Reading Festival|Reading||England|National Jazz and Blues Festival Reading
Isle of Wight Festival|Isle of Wight||England|
Cambridge Folk Festival|Cambridge||England|Cherry Hinton Hall
Bath Festival|Bath||England|Bath Festival of Blues
Wacken Open Air|Wacken||Germany|
Rock im Park|Nürnberg||Germany|
Burg Herzberg Festival|Breitenbach am Herzberg||Germany|
Moers Festival|Moers||Germany|Moers New Jazz Festival,Moers Jazz Festival
Haldern Pop|Haldern||Germany|
Hurricane Festival|Scheeßel||Germany|
Molde Jazz Festival|Molde||Norway|Moldejazz,Molde International Jazz Festival
Kongsberg Jazz Festival|Kongsberg||Norway|Kongsberg Jazzfestival
Pori Jazz|Pori||Finland|Pori Jazz Festival,Kirjurinluoto
Ruisrock|Turku||Finland|
Provinssirock|Seinäjoki||Finland|
Hultsfred Festival|Hultsfred||Sweden|Hultsfredsfestivalen
Umbria Jazz|Perugia||Italy|Umbria Jazz Festival
Paléo Festival|Nyon||Switzerland|Paleo Festival,Paléo Festival Nyon
Willisau Jazz Festival|Willisau||Switzerland|Jazz Festival Willisau,Mohren
Nice Jazz Festival|Nice||France|Arènes de Cimiez,Arenes de Cimiez,Jardins de Cimiez,Grande Parade du Jazz
Jazz à Juan|Antibes||France|Antibes Jazz Festival,Juan-les-Pins Jazz Festival,Pinède Gould,Pinede Gould
Jazz à Vienne|Vienne||France|Théâtre Antique de Vienne
Festival de Marciac|Marciac||France|Jazz in Marciac
ABC No Rio|New York|NY|USA|ABC NoRio
Eurockéennes|Belfort||France|Eurockeennes,Les Eurockéennes,Eurockéennes de Belfort,Les Eurockéennes de Belfort
Vieilles Charrues|Carhaix||France|Festival des Vieilles Charrues
Rock en Seine|Saint-Cloud||France|
Amougies Festival|Amougies||Belgium|Festival d'Amougies
Jazz Bilzen|Bilzen||Belgium|
Jazz Middelheim|Antwerp||Belgium|
Dour Festival|Dour||Belgium|
Holland Pop Festival|Rotterdam||Netherlands|Kralingen,Kralingse Bos,Holland Pop,Kralingen Festival
Lowlands|Biddinghuizen||Netherlands|Lowlands Festival,A Campingflight to Lowlands Paradise
Primavera Sound|Barcelona||Spain|Parc del Fòrum,Parc del Forum
San Sebastián Jazz Festival|San Sebastián||Spain|Jazzaldia,San Sebastian Jazz Festival
Benicàssim Festival|Benicàssim||Spain|Benicassim,Festival Internacional de Benicàssim
Jarocin Festival|Jarocin||Poland|
Sziget Festival|Budapest||Hungary|Sziget
Exit Festival|Novi Sad||Serbia|Petrovaradin Fortress
Fuji Rock Festival|Naeba||Japan|Fuji Rock,Naeba Ski Resort
Rock in Rio|Rio de Janeiro||Brazil|Cidade do Rock
Coachella|Indio|CA|USA|Coachella Festival,Empire Polo Club,Empire Polo Field
Monterey Pop Festival|Monterey|CA|USA|Monterey International Pop Festival,Monterey Fairgrounds,Monterey County Fairgrounds
Monterey Jazz Festival|Monterey|CA|USA|
Newport Jazz Festival|Newport|RI|USA|
Newport Folk Festival|Newport|RI|USA|
Telluride Bluegrass Festival|Telluride|CO|USA|Telluride Bluegrass
RockyGrass|Lyons|CO|USA|Rockygrass Festival,Planet Bluegrass
MerleFest|Wilkesboro|NC|USA|Merlefest
FloydFest|Floyd|VA|USA|Floydfest
High Sierra Music Festival|Quincy|CA|USA|
Strawberry Music Festival|Yosemite|CA|USA|Camp Mather
Philadelphia Folk Festival|Schwenksville|PA|USA|Old Pool Farm
Grey Fox Bluegrass Festival|Oak Hill|NY|USA|Grey Fox
Winnipeg Folk Festival|Birds Hill Park|MB|Canada|Birds Hill Park
Mariposa Folk Festival|Orillia|ON|Canada|
Edmonton Folk Festival|Edmonton|AB|Canada|Gallagher Park
Vancouver Folk Festival|Vancouver|BC|Canada|Jericho Beach Park
Montreal Jazz Festival|Montreal|QC|Canada|Montreal International Jazz Festival,Festival International de Jazz de Montréal
Chicago Blues Festival|Chicago|IL|USA|
Pitchfork Music Festival|Chicago|IL|USA|Union Park
Lollapalooza||||
Big Ears Festival|Knoxville|TN|USA|Big Ears
Hardly Strictly Bluegrass|San Francisco|CA|USA|Hardly Strictly Bluegrass Festival
Pickathon|Happy Valley|OR|USA|Pendarvis Farm
Farm Aid Champaign|Champaign|IL|USA|
Canecão|Rio de Janeiro||Brazil|Canecao
Circo Voador|Rio de Janeiro||Brazil|
Teatro Castro Alves|Salvador||Brazil|
Ginásio do Ibirapuera|São Paulo||Brazil|Ginasio do Ibirapuera
Obras Sanitarias|Buenos Aires||Argentina|Estadio Obras,Estadio Obras Sanitarias
Estadio River Plate|Buenos Aires||Argentina|River Plate,Estadio Monumental
Luna Park|Buenos Aires||Argentina|Estadio Luna Park
Teatro Opera Buenos Aires|Buenos Aires||Argentina|
Palacio de los Deportes México|Mexico City||Mexico|
Auditorio Nacional|Mexico City||Mexico|
Foro Sol|Mexico City||Mexico|
Estadio Nacional de Chile|Santiago||Chile|
Teatro Teresa Carreño|Caracas||Venezuela|Teatro Teresa Carreno
Poliedro de Caracas|Caracas||Venezuela|El Poliedro,Poliedro
Teatro Karl Marx|Havana||Cuba|Karl Marx Theater
Shrine Lagos|Lagos||Nigeria|Afrika Shrine,The Shrine Lagos,New Afrika Shrine
Teatro Monumental|Madrid||Spain|
Rock-Ola|Madrid||Spain|Rock Ola,Sala Rock-Ola
Sala El Sol|Madrid||Spain|
Las Ventas|Madrid||Spain|Plaza de Toros de Las Ventas
Palau de la Música|Barcelona||Spain|Palau de la Musica,Palau de la Música Catalana
Sala Zeleste|Barcelona||Spain|Zeleste
Plaza de Toros Monumental|Barcelona||Spain|La Monumental
Coliseu dos Recreios|Lisbon||Portugal|Coliseu de Lisboa
Aula Magna|Lisbon||Portugal|
Coliseu do Porto|Porto||Portugal|
Pavilhão de Cascais|Cascais||Portugal|Pavilhao de Cascais,Pavilhão Dramático de Cascais
Lycabettus Theatre|Athens||Greece|Lycabettus Theater,Lykavittos
Harbiye Open Air Theatre|Istanbul||Turkey|Harbiye Açıkhava
Lucerna|Prague||Czech Republic|Lucerna Velký sál,Velký sál Lucerny,Lucerna Hall
Petőfi Csarnok|Budapest||Hungary|Petofi Csarnok,PeCsa
Népstadion|Budapest||Hungary|Nepstadion
Dom Sportova|Zagreb||Croatia|
Stodoła|Warsaw||Poland|Klub Stodoła,Stodola
Spodek|Katowice||Poland|Hala Spodek
Wiener Konzerthaus|Vienna||Austria|
Arena Wien|Vienna||Austria|
Szene Wien|Vienna||Austria|
Porgy & Bess|Vienna||Austria|Porgy and Bess
Kaufleuten|Zurich||Switzerland|
Kaserne Basel|Basel||Switzerland|
Reitschule|Bern||Switzerland|Dachstock Reitschule
Fri-Son|Fribourg||Switzerland|
Vortex Jazz Club|London||England|The Vortex
Cafe Oto|London||England|Café Oto
Jazz Cafe London|London||England|
Hammersmith Palais|London||England|
Roundhouse London|London||England|Roundhouse Chalk Farm,Chalk Farm Roundhouse
Mean Fiddler London|London||England|
Half Moon Putney|London||England|The Half Moon Putney
Troubadour London|London||England|
Bishopsgate Institute|London||England|
Leadmill|Sheffield||England|The Leadmill
Eric's|Liverpool||England|Erics,Eric's Club
Cavern Club|Liverpool||England|The Cavern
Rock City Nottingham|Nottingham||England|
Mothers Club|Birmingham||England|Mothers Erdington
Barbarella's|Birmingham||England|Barbarellas
Preston Guildhall|Preston||England|Preston Guild Hall
Leas Cliff Hall|Folkestone||England|
De Montfort Hall|Leicester||England|
Queen's Hall Edinburgh|Edinburgh||Scotland|
National Stadium Dublin|Dublin||Ireland|
Tivoli Utrecht|Utrecht||Netherlands|Tivoli Oudegracht
BIMhuis|Amsterdam||Netherlands|Bimhuis
De Melkweg|Amsterdam||Netherlands|
Cirque Royal|Brussels||Belgium|Koninklijk Circus
Théâtre 140|Brussels||Belgium|Theatre 140
Palais des Beaux-Arts|Brussels||Belgium|Bozar
Vooruit|Ghent||Belgium|De Vooruit
Onkel Pö|Hamburg||Germany|Onkel Pö's Carnegie Hall,Onkel Po,Onkel Pö's,Onkel Po's
Kant Kino|Berlin||Germany|Kantkino
Metropol Berlin|Berlin||Germany|
Zirkus Krone|Munich||Germany|Zirkus-Krone-Bau,Circus Krone Bau
Rudi-Sedlmayer-Halle|Munich||Germany|Rudi Sedlmayer Halle
Domicile München|Munich||Germany|
Jazzhaus Freiburg|Freiburg||Germany|
Gruga-Halle|Essen||Germany|
Ratinger Hof|Düsseldorf||Germany|
Musikhalle Hamburg|Hamburg||Germany|
Stadtgarten Köln|Cologne||Germany|
Die Glocke|Bremen||Germany|
Sala Borsa|Bologna||Italy|
Palasport Bologna|Bologna||Italy|
PalaEur|Rome||Italy|Palaeur,Palasport Rome
Teatro Lirico Milano|Milan||Italy|
Rolling Stone Milano|Milan||Italy|
Forum di Assago|Assago||Italy|Mediolanum Forum,FilaForum,Filaforum di Assago
Théâtre de la Ville|Paris||France|
Salle Wagram|Paris||France|
Maison de la Radio|Paris||France|Studio 104,Studio 105
Théâtre du Châtelet|Paris||France|Theatre du Chatelet
Hippodrome de Pantin|Paris||France|
Le Trabendo|Paris||France|Trabendo
Point Éphémère|Paris||France|Point Ephemere
Le Palace|Paris||France|
Rose Bonbon|Paris||France|
Gibus|Paris||France|Le Gibus
Studio Davout|Paris||France|
Trocadéro Bordeaux|Bordeaux||France|
Pit Inn|Tokyo||Japan|Shinjuku Pit Inn,新宿ピットイン
Liquidroom|Tokyo||Japan|LIQUIDROOM,Liquid Room Tokyo
Nippon Seinenkan|Tokyo||Japan|日本青年館
Yubin Chokin Hall|Tokyo||Japan|Yubin Chokin Kaikan,郵便貯金ホール
Sun Plaza Hall Osaka|Osaka||Japan|
Taku Taku|Kyoto||Japan|磔磔
Queen Elizabeth Stadium|Hong Kong||Hong Kong|
Capitol Theatre Sydney|Sydney||Australia|
State Theatre Sydney|Sydney||Australia|
Selina's|Sydney||Australia|Selinas,Selina's Coogee Bay Hotel,Coogee Bay Hotel
Forum Theatre Melbourne|Melbourne||Australia|
Espy|Melbourne||Australia|The Espy,Esplanade Hotel
Festival Hall Brisbane|Brisbane||Australia|
Memorial Drive|Adelaide||Australia|Memorial Drive Park
Powerstation|Auckland||New Zealand|The Powerstation
Mohawk|Austin|TX|USA|The Mohawk,Mohawk Austin
Emo's|Austin|TX|USA|Emos
Raul's|Austin|TX|USA|Rauls
Hole in the Wall Austin|Austin|TX|USA|
Union Transfer|Philadelphia|PA|USA|
Khyber Pass|Philadelphia|PA|USA|The Khyber,Khyber Pass Pub
Maxwell's|Hoboken|NJ|USA|Maxwells
City Gardens|Trenton|NJ|USA|
Fort Reno|Washington|DC|USA|Fort Reno Park
d.c. space|Washington|DC|USA|DC Space
Black Cat|Washington|DC|USA|The Black Cat
Wilson Center|Washington|DC|USA|
Sin-é|New York|NY|USA|Sin-e
Tonic New York|New York|NY|USA|
Knitting Factory|New York|NY|USA|
The Kitchen New York|New York|NY|USA|
Mudd Club|New York|NY|USA|
Danceteria|New York|NY|USA|
Hurrah New York|New York|NY|USA|
Peppermint Lounge|New York|NY|USA|
Five Spot|New York|NY|USA|Five Spot Cafe,The Five Spot
Half Note|New York|NY|USA|The Half Note
Slugs' Saloon|New York|NY|USA|Slugs New York
Sweet Basil|New York|NY|USA|
Bradley's|New York|NY|USA|
Fat Tuesday's|New York|NY|USA|Fat Tuesdays
Village Gate|New York|NY|USA|The Village Gate
Smalls Jazz Club|New York|NY|USA|Smalls New York
Silent Barn|Brooklyn|NY|USA|
Market Hotel|Brooklyn|NY|USA|
Death by Audio|Brooklyn|NY|USA|
Music Hall of Williamsburg|Brooklyn|NY|USA|Northsix
The Rat|Boston|MA|USA|Rathskeller Boston
Jazz Workshop|Boston|MA|USA|
Paul's Mall|Boston|MA|USA|Pauls Mall
T.T. the Bear's|Cambridge|MA|USA|TT the Bear's,T.T. the Bear's Place,TT the Bears
Great Scott|Allston|MA|USA|
7th Street Entry|Minneapolis|MN|USA|7th St Entry,7th St. Entry,Seventh Street Entry
Longhorn Bar|Minneapolis|MN|USA|Jay's Longhorn
O'Cayz Corral|Madison|WI|USA|Ocayz Corral
Empty Bottle|Chicago|IL|USA|The Empty Bottle
Fireside Bowl|Chicago|IL|USA|
Hideout Chicago|Chicago|IL|USA|
Jazz Showcase|Chicago|IL|USA|
The Agora|Cleveland|OH|USA|Cleveland Agora
Baker's Keyboard Lounge|Detroit|MI|USA|
Magic Stick|Detroit|MI|USA|
Starwood|West Hollywood|CA|USA|The Starwood
Masque Los Angeles|Los Angeles|CA|USA|
Hong Kong Cafe|Los Angeles|CA|USA|
Shelly's Manne-Hole|Los Angeles|CA|USA|Shelly's Manne Hole
Lighthouse Cafe|Hermosa Beach|CA|USA|The Lighthouse Hermosa Beach
Olympic Auditorium|Los Angeles|CA|USA|
Country Club Reseda|Reseda|CA|USA|
Spaceland|Los Angeles|CA|USA|
The Smell|Los Angeles|CA|USA|
Jabberjaw|Los Angeles|CA|USA|
On Broadway|San Francisco|CA|USA|On Broadway Theater
924 Gilman|Berkeley|CA|USA|924 Gilman Street,Gilman Street,Gilman St
Mabuhay Gardens|San Francisco|CA|USA|The Mabuhay
Both/And|San Francisco|CA|USA|Both And Club
Jazz Workshop San Francisco|San Francisco|CA|USA|
Yoshi's|Oakland|CA|USA|Yoshis
Crocodile Cafe|Seattle|WA|USA|The Crocodile
OK Hotel|Seattle|WA|USA|
Satyricon Portland|Portland|OR|USA|
Slim's Olde Bar|Raleigh|NC|USA|
Gerde's Folk City|New York|NY|USA|Gerdes Folk City,Folk City
Gaslight Cafe|New York|NY|USA|The Gaslight New York
Club 47|Cambridge|MA|USA|
Caffe Lena|Saratoga Springs|NY|USA|Caffè Lena
"""

let regionRows = """
AL Alabama|AK Alaska|AZ Arizona|AR Arkansas|CA California|CO Colorado|CT Connecticut|DE Delaware|FL Florida|GA Georgia|HI Hawaii|ID Idaho|IL Illinois|IN Indiana|IA Iowa|KS Kansas|KY Kentucky|LA Louisiana|ME Maine|MD Maryland|MA Massachusetts|MI Michigan|MN Minnesota|MS Mississippi|MO Missouri|MT Montana|NE Nebraska|NV Nevada|NH New Hampshire|NJ New Jersey|NM New Mexico|NY New York|NC North Carolina|ND North Dakota|OH Ohio|OK Oklahoma|OR Oregon|PA Pennsylvania|RI Rhode Island|SC South Carolina|SD South Dakota|TN Tennessee|TX Texas|UT Utah|VT Vermont|VA Virginia|WA Washington|WV West Virginia|WI Wisconsin|WY Wyoming|DC District of Columbia|PR Puerto Rico
"""
let provinceRows = """
AB Alberta|BC British Columbia|MB Manitoba|NB New Brunswick|NL Newfoundland|NS Nova Scotia|ON Ontario|PE Prince Edward Island|QC Quebec|SK Saskatchewan|NSW New South Wales|QLD Queensland|VIC Victoria
"""
let countryRows = """
USA,US,United States,United States of America,U.S.A.|England|Scotland|Wales|Northern Ireland|UK,United Kingdom,Great Britain,GB,U.K.|Ireland,Republic of Ireland|Canada,CAN|Netherlands,The Netherlands,Holland,NL,Nederland|Germany,West Germany,Alemania,Allemagne,Duitsland,Germania,Tyskland,Deutschland,GER,East Germany|France,FR,FRA,Frankreich,Frankrijk,Francia|Belgium,BE,Belgique,Belgie,Belgien,België,Bélgica,Belgio|Luxembourg|Switzerland,CH,Schweiz,Suisse,Suiza,Svizzera,Zwitserland|Austria,AT,Österreich,Oostenrijk|Italy,Italia,IT,ITA,Italien,Italië|Spain,España,Spagna,Spanien,Spanje,ESP|Portugal|Denmark,DK,Danmark,Dänemark,Danemark,Denemarken|Sweden,SE,Sverige,Schweden,Suède,Svezia,Suecia,Zweden,Ruotsi|Norway,Norge,Norwegen,Norvège,Noorwegen,Noruega|Finland,Suomi|Iceland,Ísland|Poland,Polska,Polen,Pologne,Polonia|Czech Republic,Czechoslovakia,Czechia,Česká republika,Česko,ČR,Tschechien|Hungary,Magyarország,Ungarn,Hongrie|Yugoslavia|Croatia|Slovenia|Greece,Ελλάδα,Griechenland,Grèce|Turkey|Israel|Egypt|Russia|Japan,JP,日本,Japón,Giappone,Japon|Australia,AUS|New Zealand,NZ|Mexico,México,Mexique,Mexiko|Jamaica|Brazil,Brasil,Brasilien,Brésil,Brazilië|Argentina|Chile|Dominican Republic|Costa Rica|South Africa|India|China|South Korea,Korea|Singapore|Bahamas|Slovakia|Serbia|Romania|Bulgaria|Estonia|Latvia|Lithuania|Ukraine|Taiwan,台灣|Thailand|Philippines|Colombia|Peru|Monaco|Malta|Cuba|Morocco|Nigeria|Ghana|Senegal,Sénégal|Mali|Kenya|Zimbabwe|Ethiopia|Tunisia,Tunisie|Algeria,Algérie|Congo,Zaire,Zaïre|Angola|Mozambique|Cameroon,Cameroun|Ivory Coast,Côte d'Ivoire|Liberia|Sierra Leone|Guinea,Guinée|Burkina Faso|Uganda|Tanzania|Zambia|Botswana|Namibia|Madagascar|Lebanon,Liban|Iran|Pakistan|Vietnam|Indonesia|Malaysia|Hong Kong|Trinidad and Tobago,Trinidad & Tobago,Trinidad|Barbados|Haiti,Haïti|Puerto Rico|Venezuela|Uruguay|Paraguay|Ecuador|Bolivia|Guatemala|Panama,Panamá|Nicaragua|El Salvador|Honduras|Belarus,Беларусь|Bosnia,Bosnia and Herzegovina|Macedonia|Montenegro|Albania|Cyprus|Nepal|Fiji|Greenland|Faroe Islands|Isle of Man
"""

/// Towns common enough on tape labels to recognize without a comma or a state.
let cityRows = """
Aberdeen,Akron,Albany,Albuquerque,Alexandria,Allentown,Ames,Amherst,Amsterdam,Anaheim,Anchorage,Ann Arbor,Antwerp,Arcata,Arlington,Arnhem,Arrington,Asbury Park,Asheville,Ashland,Aspen,Athens,Atlanta,Atlantic City,Auburn,Auburn Hills,Augusta,Aurora,Austin,Avon,Bakersfield,Baltimore,Bangor,Barcelona,Basel,Baton Rouge,Belfast,Belgrade,Bend,Bergen,Berkeley,Berlin,Bern,Bethel,Bethlehem,Big Sky,Biloxi,Binghamton,Birmingham,Bloomington,Boise,Bologna,Bonn,Boone,Bordeaux,Boston,Boulder,Bozeman,Bradford,Breckenridge,Bremen,Brighton,Brisbane,Bristol,Bristow,Brooklyn,Brunswick,Brussels,Budapest,Buenos Aires,Buffalo,Burgettstown,Burlington,Calgary,Cambridge,Camden,Canandaigua,Canton,Carbondale,Cardiff,Carrboro,Cedar Rapids,Champaign,Chapel Hill,Charleston,Charlotte,Charlottesville,Chattanooga,Chicago,Chico,Christchurch,Cincinnati,Clarkston,Clemson,Cleveland,Clifton Park,Cologne,Colorado Springs,Columbia,Columbus,Commerce City,Concord,Copenhagen,Corvallis,Cork,Costa Mesa,Council Bluffs,Covington,Croydon,Crested Butte,Cuyahoga Falls,Dallas,Daly City,Davenport,Davis,Dayton,DeKalb,Del Mar,Denver,Des Moines,Detroit,Dortmund,Dresden,Dublin,Duluth,Durango,Durham,Dusseldorf,Düsseldorf,East Lansing,East Rutherford,East Troy,Easton,Edinburgh,Edmonton,Eindhoven,El Paso,Englewood,Erie,Essen,Eugene,Eureka,Evanston,Evansville,Fairfax,Falcon Ridge,Fargo,Fayetteville,Flagstaff,Flint,Florence,Fort Collins,Fort Lauderdale,Fort Wayne,Fort Worth,Frankfurt,Freiburg,Fresno,Fribourg,Gainesville,Garden City,Geneva,Genoa,Ghent,Glasgow,Glens Falls,Golden,Gothenburg,Grand Junction,Grand Rapids,Green Bay,Greensboro,Greenville,Groningen,Guelph,Hague,Halifax,Hamburg,Hamilton,Hampton,Hampton Beach,Hannover,Hanover,Hartford,Heidelberg,Helsinki,Hershey,Highgate,Hoboken,Holmdel,Honolulu,Horseheads,Houston,Hull,Huntington,Huntsville,Independence,Indianapolis,Indio,Inglewood,Innsbruck,Iowa City,Irvine,Isle of Wight,Ithaca,Jackson,Jacksonville,Jersey City,Jerusalem,Kalamazoo,Kansas City,Karlsruhe,Ketchum,Kingston,Kitchener,Knoxville,Köln,Kyoto,Lafayette,Laguna Beach,Lake Placid,Lake Tahoe,Lakeland,Lancaster,Landover,Lansing,Las Vegas,Lausanne,Lawrence,Leeds,Leicester,Leipzig,Lenox,Lexington,Lille,Lincoln,Lisbon,Little Rock,Liverpool,London,Long Beach,Los Angeles,Louisville,Lowell,Lubbock,Luxembourg,Lyon,Lyons,Macon,Madison,Madrid,Malmo,Manchester,Mannheim,Mansfield,Marseille,Melbourne,Memphis,Merriweather,Mexico City,Miami,Miami Beach,Middletown,Milan,Mill Valley,Milwaukee,Minneapolis,Missoula,Mobile,Monterey,Montpellier,Montreal,Montréal,Montreux,Morgantown,Morrison,Moscow,Mountain View,München,Munich,Muncie,Myrtle Beach,Nagoya,Nancy,Nantes,Napa,Nashville,New Brunswick,New Haven,New Orleans,New Paltz,New York,New York City,NYC,Newark,Newcastle,Newport,Newport News,Nice,Noblesville,Norfolk,Norman,Northampton,Northfield,Norwich,Nottingham,Nuremberg,Oakland,Ocean City,Ogden,Oklahoma City,Olympia,Omaha,Orlando,Orono,Osaka,Oslo,Ottawa,Oxford,Palo Alto,Paris,Park City,Pasadena,Passaic,Pensacola,Peoria,Perth,Philadelphia,Phoenix,Pittsburgh,Pittsfield,Plymouth,Port Chester,Portland,Portsmouth,Poughkeepsie,Prague,Princeton,Providence,Provo,Quebec City,Queens,Raleigh,Red Bank,Reno,Richfield,Richmond,Rio de Janeiro,Roanoke,Rochester,Rome,Rosemont,Rotterdam,Sacramento,Saginaw,Salem,Salina,Salt Lake City,San Antonio,San Bernardino,San Diego,San Francisco,San Jose,San Juan,San Luis Obispo,San Rafael,Santa Barbara,Santa Cruz,Santa Fe,Santa Monica,Santa Rosa,Sao Paulo,Sapporo,Saratoga,Saratoga Springs,Savannah,Schenectady,Scranton,Scottsdale,Seattle,Sebastopol,Sedona,Sheffield,Shreveport,Sioux Falls,Solana Beach,Somerville,South Bend,South Burlington,Southampton,Spokane,Springfield,St. Louis,Saint Louis,St. Paul,Saint Paul,St. Petersburg,Stamford,Stanford,Starkville,State College,Stateline,Steamboat Springs,Stockholm,Stockton,Stowe,Strasbourg,Stuttgart,Sunrise,Sydney,Syracuse,Tacoma,Tallahassee,Tampa,Tel Aviv,Telluride,Tempe,Terre Haute,The Hague,Tinley Park,Tokyo,Toledo,Topeka,Toronto,Toulouse,Towson,Trenton,Troy,Truckee,Tucson,Tulsa,Turin,Tuscaloosa,Uniondale,University Park,Upper Darby,Urbana,Utica,Utrecht,Vail,Valencia,Vancouver,Veneta,Venice,Ventura,Victoria,Vienna,Virginia Beach,Waco,Wallingford,Wantagh,Warsaw,Washington,Watkins Glen,Waterloo,Wellington,West Hollywood,West Lafayette,West Palm Beach,Wheeling,White Plains,White River Junction,Wichita,Wilkes-Barre,Williamsburg,Wilmington,Winnipeg,Winston-Salem,Winter Park,Woodstock,Worcester,Yokohama,York,Youngstown,Ypsilanti,Zurich,Zürich
"""

/// Country: towns there that share a name with no well-known American one.
let foreignRows = """
Germany: Paderborn,Schwerin,Weimar,Rüsselsheim,Ruesselsheim,Breitenbach,Balve
France: Dunkerque,La Courneuve,Marciac,Montbéliard,Orléans,Roubaix,Saint-Nazaire,Tourcoing,Châteauvallon,Saint-Ouen,Bobigny
Italy: Lecce,Umbertide,Imola,Pordenone
Poland: Opole,Rzeszów,Jarocin,Białystok,Częstochowa,Zielona Góra,Olsztyn,Kielce,Gliwice,Bielsko-Biała
Sweden: Karlskrona
Norway: Skien
Denmark: Herning
Finland: Joensuu,Kerava
Netherlands: Middelburg,Biddinghuizen
Belgium: Louvain-la-Neuve,Roeselare,Wetteren
Spain: Valladolid,A Coruña,La Coruña,Terrassa,Sabadell,Girona,Hospitalet
England: Blackpool,Carlisle,Dunstable,Luton,Maidstone,Rhyl,Salford,St Albans,Tunbridge Wells,Worthing,Hebden Bridge
Scotland: Kirkcaldy
Ireland: Castlebar
Czech Republic: Olomouc,Liberec,České Budějovice
Argentina: Rosario,Mendoza,Tucumán,Neuquén,Bahía Blanca
Brazil: Manaus,Olinda,Petrópolis
Mexico: Toluca,Querétaro
Uruguay: Punta del Este
Peru: Cusco
Japan: Matsumoto,Naha
Russia: Новосибирск,Novosibirsk,Свердловск,Sverdlovsk
Canada: Longueuil,North Bay,Rimouski,Whitehorse,Drummondville,Jonquière,Salmon Arm
England: Reading,Bracknell,Bradford,Canterbury,Cheltenham,Chelmsford,Colchester,Doncaster,Donington,Castle Donington,Exeter,Folkestone,Gateshead,Gillingham,Hastings,Hatfield,Hemel Hempstead,Huddersfield,Kidderminster,Kingston upon Hull,Knebworth,Leamington Spa,Loughborough,Margate,Middlesbrough,Newcastle-under-Lyme,Newcastle-upon-Tyne,Oldham,Penzance,Peterborough,Pilton,Redcar,Salisbury,Scarborough,Shrewsbury,Slough,Southend,Southend-on-Sea,St. Albans,Stevenage,Stockport,Sunderland,Swindon,Taunton,Torquay,Uxbridge,Wakefield,Walsall,Warrington,Watford,Weymouth,Wigan,Woking,Hammersmith,Brixton
Scotland: Stirling,Kilmarnock,Paisley,Motherwell
Wales: Aberystwyth,Llangollen
Ireland: Waterford,Kilkenny,Dundalk,Lisdoonvarna,Sligo
Netherlands: Alkmaar,Almelo,Amersfoort,Apeldoorn,Bergen op Zoom,Delft,Deventer,Dordrecht,Drachten,Geleen,Gouda,Heerenveen,Heerlen,Helmond,Hilversum,Hoofddorp,Leeuwarden,Lichtenvoorde,Nijverdal,Purmerend,Rijswijk,Roosendaal,Scheveningen,Sittard,Uden,Venlo,Vlissingen,Weert,Zaandam,Zoetermeer,'s-Hertogenbosch,Zutphen,Lochem
Belgium: Mechelen,Kortrijk,Oostende,Ostend,Namur,Louvain,Torhout,Deinze,Diksmuide,Dranouter,Lokeren,Sint-Niklaas,Turnhout,Verviers,Aalst,Brugelette
Germany: Aachen,Aschaffenburg,Augsburg,Bamberg,Bayreuth,Bielefeld,Bochum,Bonn,Braunschweig,Bremerhaven,Burghausen,Chemnitz,Coburg,Cottbus,Darmstadt,Dinslaken,Duisburg,Erfurt,Erlangen,Esslingen,Flensburg,Friedrichshafen,Fulda,Fürth,Gelsenkirchen,Giessen,Göttingen,Hanau,Heilbronn,Hildesheim,Ingolstadt,Jena,Kaiserslautern,Kassel,Kempten,Kiel,Koblenz,Konstanz,Krefeld,Leverkusen,Lörrach,Lübeck,Ludwigsburg,Ludwigshafen,Lüneburg,Magdeburg,Mainz,Marburg,Moers,Mönchengladbach,Mülheim,Münster,Neuss,Oberhausen,Offenbach,Offenburg,Oldenburg,Osnabrück,Passau,Pforzheim,Ravensburg,Recklinghausen,Regensburg,Reutlingen,Rosenheim,Rostock,Saarbrücken,Scheessel,Schweinfurt,Siegen,Sindelfingen,Solingen,Trier,Tübingen,Tuttlingen,Ulm,Wiesbaden,Wilhelmshaven,Wolfsburg,Wuppertal,Würzburg,Zwickau,Haldern,Loreley,St. Goarshausen
France: Aix-en-Provence,Amiens,Angers,Angoulême,Annecy,Arles,Avignon,Belfort,Besançon,Béziers,Biarritz,Blois,Bourges,Brest,Caen,Cannes,Carhaix,Chambéry,Clermont Ferrand,Évreux,La Rochelle,Le Havre,Le Mans,Limoges,Lorient,Metz,Montreuil,Mulhouse,Nimes,Perpignan,Poitiers,Quimper,Saint-Étienne,Saint-Brieuc,Saint-Malo,Sète,Toulon,Troyes,Valence,Vannes,Villeurbanne,Ramonville,Fréjus
Switzerland: Aarau,Biel,Bienne,Chur,La Chaux-de-Fonds,Lucerne,Luzern,Neuchâtel,Pratteln,Solothurn,St. Gallen,Willisau,Frauenfeld,Leysin,Locarno
Austria: Bregenz,Dornbirn,Klagenfurt,St. Pölten,Villach,Hohenems,Ebensee,Nickelsdorf
Italy: Ancona,Alessandria,Arezzo,Bergamo,Bolzano,Cagliari,Catania,Correggio,Cremona,Ferrara,Forlì,Livorno,Lucca,Mantova,Messina,Novara,Palermo,Parma,Pavia,Pesaro,Pescara,Piacenza,Prato,Ravenna,Reggio Emilia,Riccione,Rovereto,Sanremo,San Remo,Savona,Siena,Taormina,Trento,Trieste,Varese,Vicenza,Viareggio,Viterbo,Sesto San Giovanni,Monza,Collegno,Roncade,Azzano Decimo
Spain: Alicante,Badajoz,Badalona,Burgos,Cadiz,Cartagena,Castellón,Córdoba,Gijón,Girona,Granada,Huesca,Ibiza,La Coruña,León,Logroño,Málaga,Murcia,Oviedo,Palma de Mallorca,Pamplona,Salamanca,San Sebastián,Santander,Santiago de Compostela,Tarragona,Vitoria,Vitoria-Gasteiz,Donostia
Portugal: Braga,Cascais,Coimbra,Guimarães,Vilar de Mouros,Paredes de Coura
Denmark: Esbjerg,Horsens,Kolding,Randers,Skanderborg,Sønderborg,Tønder,Vejle,Viborg,Århus,Helsingør
Sweden: Borås,Borlänge,Eskilstuna,Falun,Gävle,Halmstad,Helsingborg,Jönköping,Kalmar,Karlstad,Linköping,Luleå,Norrköping,Örebro,Östersund,Skellefteå,Sölvesborg,Södertälje,Sundsvall,Umeå,Västerås,Växjö,Visby,Emmaboda
Norway: Bodø,Drammen,Fredrikstad,Halden,Kongsberg,Kristiansand,Lillehammer,Molde,Tønsberg,Tromsø,Notodden,Horten
Finland: Espoo,Jyväskylä,Kotka,Kuopio,Lahti,Oulu,Pori,Rovaniemi,Seinäjoki,Ruisrock
Poland: Bydgoszcz,Chorzów,Gdynia,Kraków,Kostrzyn,Lódz,Łódź,Lublin,Poznań,Sopot,Szczecin,Toruń,Wrocław,Zabrze
Czech Republic: Ostrava,Pardubice,Plzeň,Hradec Králové,Trutnov
Slovakia: Bratislava,Košice
Hungary: Debrecen,Pécs,Szeged,Miskolc
Croatia: Pula,Rijeka,Zadar,Dubrovnik
Slovenia: Maribor
Serbia: Beograd,Novi Sad
Romania: Bucharest,Cluj,Timisoara
Bulgaria: Sofia
Greece: Patras,Heraklion,Piraeus
Turkey: Ankara,Izmir
Estonia: Tallinn,Tartu
Latvia: Riga
Lithuania: Vilnius
Ukraine: Kiev,Kyiv,Lviv,Odesa
Russia: Moskva,Москва,Ленинград,Санкт-Петербург,Novosibirsk,Sverdlovsk
Israel: Caesarea,Beersheba,Eilat,Ramat Gan
Japan: Chiba,Kanazawa,Niigata,Okayama,Kumamoto,Kagoshima,Matsuyama,Saitama,Urayasu,Takamatsu,Naeba,Hakodate,Shizuoka,Hamamatsu
South Korea: Seoul,Busan
China: Beijing,Shanghai,Hong Kong
Taiwan: Taipei,Kaohsiung,台北,高雄
Thailand: Bangkok
Philippines: Manila
India: Mumbai,Bombay,New Delhi,Calcutta,Bangalore
South Africa: Johannesburg,Cape Town
Australia: Ballarat,Bendigo,Cairns,Gold Coast,Tamworth,Townsville,Wollongong,Surfers Paradise,St Kilda,Toowoomba
New Zealand: Palmerston North,Queenstown
Brazil: São Paulo,Recife,Fortaleza,Florianópolis,Goiânia,Campinas,Belém,Brasília
Argentina: La Plata,Mar del Plata
Chile: Valparaíso
Peru: 
Colombia: Bogotá,Bogota,Medellín
Mexico: Monterrey,Puebla,Tijuana,Playa del Carmen,Ciudad de México,Zapopan
Canada: Banff,Barrie,Brampton,Burnaby,Canmore,Charlottetown,Chicoutimi,Edmonton,Fredericton,Gatineau,Kamloops,Kelowna,Lethbridge,Mississauga,Moncton,Nanaimo,Niagara-on-the-Lake,Oshawa,Pickering,Prince George,Red Deer,Salmo,Saint John,Sherbrooke,St. Catharines,St. John's,Sudbury,Squamish,Thunder Bay,Tofino,Trois-Rivières,Québec City,Whistler
England: London,Liverpool,Leeds,Sheffield,Nottingham,Leicester,Brighton,Southampton,Coventry,Wolverhampton,Newcastle upon Tyne,Croydon,Milton Keynes,Stoke-on-Trent,Bournemouth,Ipswich,Aylesbury,Guildford,Hull,Knebworth,Glastonbury,Sunderland,Middlesbrough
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
Nigeria: Lagos,Ibadan,Kaduna,Abuja,Kano,Enugu
Ghana: Accra,Kumasi
Senegal: Dakar,Thiès
Mali: Bamako,Timbuktu
Kenya: Nairobi,Mombasa
Zimbabwe: Harare,Bulawayo
South Africa: Johannesburg,Cape Town,Durban,Pretoria,Soweto,Grahamstown
Ethiopia: Addis Ababa
Egypt: Cairo,Giza,Gizeh
Morocco: Casablanca,Marrakech,Marrakesh,Essaouira,Fez,Rabat
Tunisia: Tunis,Carthage
Algeria: Algiers,Oran
Congo: Kinshasa,Brazzaville
Angola: Luanda
Mozambique: Maputo
Cameroon: Yaoundé,Douala
Ivory Coast: Abidjan
Liberia: Monrovia
Lebanon: Baalbek
Israel: Tel Aviv,Jerusalem,Haifa,Caesarea,Eilat
Turkey: Istanbul,Ankara,Izmir
Iran: Tehran,Shiraz
India: Mumbai,Bombay,Calcutta,Kolkata,New Delhi,Delhi,Madras,Chennai,Bangalore,Pune
Pakistan: Karachi,Lahore,Islamabad
Thailand: Bangkok
Indonesia: Jakarta,Bandung,Surabaya
Philippines: Manila,Quezon City
Malaysia: Kuala Lumpur
Singapore: Singapore
South Korea: Seoul,Busan,Incheon
China: Beijing,Shanghai,Guangzhou,Wuhan,北京,上海
Cuba: Havana,La Habana,Santiago de Cuba
Jamaica: Kingston Jamaica,Montego Bay,Ocho Rios,Negril
Trinidad and Tobago: Port of Spain
Colombia: Bogotá,Bogota,Medellín,Medellin
Venezuela: Caracas,Maracaibo
Peru: Lima
Chile: Santiago,Santiago de Chile,Valparaíso,Valparaiso,Viña del Mar
Uruguay: Montevideo
Argentina: Mar del Plata,La Plata
Paraguay: Asunción
Ecuador: Quito,Guayaquil
Mexico: Guadalajara,Monterrey,Tijuana,Puebla
Puerto Rico: San Juan
Ukraine: Kyiv,Kiev,Kharkiv,Lviv,Odessa Ukraine,Киев,Київ,Харьков
Belarus: Minsk,Минск
Latvia: Riga
Lithuania: Vilnius,Kaunas
Estonia: Tallinn,Tartu
Romania: Bucharest,Cluj,Timișoara
Bulgaria: Plovdiv
Serbia: Belgrade,Beograd,Novi Sad
Croatia: Zagreb
Slovenia: Ljubljana,Maribor
Slovakia: Bratislava
Bosnia: Sarajevo
Iceland: Reykjavík
Luxembourg: Esch-sur-Alzette
England: Isle of Wight
Isle of Man: Douglas
Hong Kong: 香港
Taiwan: 高雄,台中
Japan: 渋谷,新宿,下北沢,恵比寿,六本木,代官山,原宿,青山,Shibuya,Shimokitazawa
Brazil: Salvador,Porto Alegre,Belo Horizonte,Curitiba,Recife,Brasília,Brasilia,Fortaleza,Florianópolis,Florianopolis,Campinas,Barueri,Goiânia,Goiania,Niterói,Niteroi,Santos,Belém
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

/// Short and old-fashioned ways to write a town: the English name, then the others.
let cityAliasRows = """
Rio de Janeiro,Rio|Buenos Aires,Bs As,BsAs,Bs. As.|Mexico City,México DF,Mexico DF,México D.F.,Mexico D.F.,CDMX|Minneapolis,Mpls|Washington,Wash DC,Wash D.C.,Washington DC|New York,NYC,New York City,N.Y.C.|San Francisco,SF,S.F.|Los Angeles,L.A.|Philadelphia,Philly|Fort Collins,Ft. Collins|Fort Worth,Ft. Worth|Fort Lauderdale,Ft. Lauderdale
"""

/// One town in several languages: the English name, then the others. The scorer uses this list too, so only true translations belong here, and no name may stand for two towns.
let townLanguageRows = """
Milan,Milano,Mailand,Milán|Rome,Roma|Turin,Torino|Florence,Firenze,Florenz|Genoa,Genova|Naples,Napoli,Neapel|Venice,Venezia,Venedig|Padua,Padova|Mantua,Mantova|Leghorn,Livorno
Munich,München,Muenchen,Monaco di Baviera|Cologne,Köln,Koeln,Keulen|Nuremberg,Nürnberg,Nuernberg|Düsseldorf,Duesseldorf|Hanover,Hannover|Mainz,Mayence|Aachen,Aix-la-Chapelle|Regensburg,Ratisbon|Berlin,Berlín,Berlino,Berlijn
Vienna,Wien,Viena,Wenen|Geneva,Genève,Genf|Zurich,Zürich,Zuerich|Lucerne,Luzern|Basel,Basle,Bâle|Bern,Berne|Fribourg,Freiburg im Üechtland
Brussels,Bruxelles,Brussel,Brüssel,Bruselas|Antwerp,Antwerpen,Anvers,Amberes|Ghent,Gent,Gand|Bruges,Brugge|Liège,Lüttich,Luik|Leuven,Louvain|Ostend,Oostende|Mechelen,Malines|Kortrijk,Courtrai|The Hague,Den Haag,'s-Gravenhage,La Haye|Den Bosch,'s-Hertogenbosch
Copenhagen,København,Kobenhavn,Kopenhagen,Köpenhamn,Copenhague|Gothenburg,Göteborg,Goteborg|Malmö,Malmoe|Stockholm,Estocolmo,Stoccolma|Aarhus,Århus|Aalborg,Ålborg|Elsinore,Helsingør|Helsinki,Helsingfors|Turku,Åbo|Tampere,Tammerfors
Warsaw,Warszawa,Warschau,Varsovia|Krakow,Kraków,Cracow,Krakau|Wroclaw,Wrocław,Breslau|Gdansk,Gdańsk,Danzig|Lodz,Łódź|Poznan,Poznań|Prague,Praha,Prag,Praag|Plzen,Plzeň,Pilsen|Brno,Brünn
Moscow,Moskva,Москва,Moskau,Moscú,Moscou|Leningrad,Ленинград|Saint Petersburg,Санкт-Петербург|Novosibirsk,Новосибирск|Sverdlovsk,Свердловск|Kiev,Kyiv,Киев,Київ|Lviv,Львов,Львів,Lvov|Belgrade,Beograd,Београд|Bucharest,București,Bucuresti|Sofia,София
Athens,Αθήνα,Athina,Athen,Atenas|Thessaloniki,Θεσσαλονίκη,Salonica|Lisbon,Lisboa,Lissabon,Lisbonne|Porto,Oporto|Seville,Sevilla|Saragossa,Zaragoza|San Sebastián,Donostia|A Coruña,La Coruña|Girona,Gerona
Paris,París,Parigi,Parijs|Strasbourg,Straßburg,Strassburg|Dunkirk,Dunkerque|Lyon,Lione|Marseille,Marseilles
London,Londres,Londra,Londen|New York,Nueva York,Nova York,Nova Iorque|Philadelphia,Filadelfia|New Orleans,Nueva Orleans|Mexico City,Ciudad de México|Montreal,Montréal|Jerusalem,ירושלים|Tel Aviv,תל אביב|Istanbul,İstanbul
Tokyo,東京,Tokio|Osaka,大阪|Kobe,神戸|Nagoya,名古屋|Yokohama,横浜|Kyoto,京都|Sapporo,札幌|Fukuoka,福岡|Hiroshima,広島|Sendai,仙台|Taipei,台北|Kaohsiung,高雄
"""

/// Towns whose name on a hall says where it is: "Spokane Coliseum".
let lenderRows = """
Chicago,Boston,Seattle,Denver,Detroit,Cleveland,Pittsburgh,Philadelphia,Baltimore,Cincinnati,Milwaukee,Minneapolis,Indianapolis,Louisville,Nashville,Memphis,Atlanta,New Orleans,Los Angeles,San Francisco,San Diego,San Jose,San Antonio,Oakland,Sacramento,Spokane,Tacoma,Tulsa,Oklahoma City,Omaha,Wichita,Des Moines,Kansas City,St. Louis,Saint Louis,St. Paul,Saint Paul,Albuquerque,Tucson,Las Vegas,Reno,Salt Lake City,Boise,Toronto,Montreal,Vancouver,Ottawa,Calgary,Edmonton,Winnipeg,Tampa,Miami,Jacksonville,Charlottesville,Asheville,Greensboro,Winston-Salem,Raleigh,Knoxville,Chattanooga,Syracuse,Rochester,Schenectady,Poughkeepsie,Hartford,Worcester,Berkeley,Santa Cruz,Santa Monica,Santa Barbara,San Bernardino,Long Beach,Pasadena,Fresno
"""

/// Parts of a big town. They say nothing about the room, and the town is what counts.
let neighborhoodRows = """
公館,西門町,信義,Lapa,Pinheiros,Vila Madalena,Ipanema,Palermo Viejo,San Telmo,Gracia,Trastevere,Ottensen,Schwabing,Bethnal Green,Shoreditch,Dalston,Stoke Newington,Whitechapel,Shepherds Bush,Kentish Town,Finsbury Park,Deptford,Peckham,Friedrichshain,Prenzlauer Berg,Neukölln,Pigalle,Montmartre,Greenwich Village,East Village,West Village,Lower East Side,Upper West Side,Upper East Side,SoHo,Tribeca,Harlem,Midtown,Chelsea,Hell's Kitchen,Bushwick,Greenpoint,Red Hook,Haight-Ashbury,Haight,Mission District,North Beach,Tenderloin,South of Market,SoMa,Capitol Hill,Wicker Park,Lincoln Park,Lakeview,Wrigleyville,Logan Square,Camden Town,Kentish Town,Islington,Shoreditch,Hammersmith,Kreuzberg,Neukölln,Friedrichshain,Prenzlauer Berg,St. Pauli,Allston,Jamaica Plain,Northern Liberties,Fishtown,South Philly,Deep Ellum,French Quarter,Little Five Points,Silver Lake,Echo Park,Queen Street West,Gastown,Downtown,Shibuya,Shinjuku,渋谷,新宿
"""

/// Still more towns that turn up on tapes.
let townRows = """
Birmingham,Auburn,Mobile,Florence,Tuscaloosa,Muscle Shoals,Juneau,Girdwood,Talkeetna,Prescott,Bisbee,Glendale,Fayetteville,Jonesboro,Eureka Springs,Alameda,Angels Camp,Arroyo Grande,Bakersfield,Burbank,Carlsbad,Chula Vista,Cloverdale,Cupertino,Emeryville,Encinitas,Escondido,Felton,Fort Bragg,Fullerton,Garberville,Guerneville,Half Moon Bay,Hermosa Beach,Hollywood,Hopland,Huntington Beach,Irvine,Joshua Tree,La Jolla,Laguna Beach,Livermore,Los Gatos,Malibu,Mammoth Lakes,Manteca,Martinez,Mendocino,Menlo Park,Merced,Modesto,Moraga,Morro Bay,Moss Landing,Newport Beach,Nicasio,Northridge,Oceanside,Orinda,Oroville,Oxnard,Pacifica,Palm Desert,Palm Springs,Petaluma,Placerville,Pleasanton,Point Reyes Station,Quincy,Redlands,Redondo Beach,Redway,Redwood City,Reseda,Riverside,Rohnert Park,Roseville,Salinas,San Anselmo,San Clemente,San Juan Capistrano,San Pedro,Santa Rosa,Saratoga,Sonoma,South Lake Tahoe,Squaw Valley,Tahoe City,Thousand Oaks,Topanga,Turlock,Universal City,Vallejo,Van Nuys,Visalia,Walnut Creek,Watsonville,Westwood,Whittier,Woodland Hills,Yreka,Yountville,Avon,Basalt,Bayfield,Black Hawk,Broomfield,Colorado Springs,Copper Mountain,Creede,Crestone,Estes Park,Glenwood Springs,Greenwood Village,Lyons,Mancos,Montrose,Ouray,Palisade,Paonia,Ridgway,Bellvue,Ridgefield,New Britain,New Milford,Norwich,Old Saybrook,Rehoboth Beach,Dewey Beach,Wilmington,Apopka,Bradenton,Cocoa Beach,Coral Gables,Delray Beach,DeLand,Fort Pierce,Hallandale,Hialeah,Jacksonville Beach,Kissimmee,Lake Buena Vista,Lake Worth,Lakeland,Miami Beach,Ocala,Orange Park,Pembroke Pines,St. Augustine,St. Pete,Tarpon Springs,Vero Beach,West Palm Beach,Winter Haven,Ybor City,Avondale Estates,Carrollton,Columbus,Dahlonega,Duluth,Macon,Milledgeville,Norcross,Tybee Island,Honolulu,Kailua,Kihei,Paia,Hailey,Pocatello,Sun Valley,Bloomington,Champaign,Chillicothe,Cicero,Dekalb,Edwardsville,Elk Grove Village,Glen Ellyn,Grayslake,Hoffman Estates,Lake Forest,Macomb,Merrillville,Mokena,Naperville,Oak Park,Palatine,Rosemont,Schaumburg,Skokie,St. Charles,Urbana,Chesterton,Fishers,Greencastle,Lafayette,Muncie,Nashville,New Albany,Noblesville,West Lafayette,Burlington,Cedar Falls,Council Bluffs,Decorah,Grinnell,Mason City,Emporia,Lawrence,Overland Park,Berea,Louisville,Owensboro,Baton Rouge,Harahan,Metairie,Thibodaux,Bar Harbor,Bangor,Biddeford,Farmington,Kennebunkport,Old Orchard Beach,Orono,Rockport,Saco,Skowhegan,Baltimore,Bowie,Cumberland,Ellicott City,Gaithersburg,Hagerstown,Largo,Laurel,Timonium,Upper Marlboro,Amherst,Andover,Brockton,Brookline,Canton,Chicopee,Cohasset,Dartmouth,Edgartown,Fall River,Foxboro,Foxborough,Gloucester,Greenfield,Holyoke,Hyannis,Ipswich,Lowell,Marlborough,Medford,Nantasket,Nantucket,Natick,New Bedford,North Dartmouth,Northfield,Oak Bluffs,Plymouth,Provincetown,Salem,South Deerfield,South Hadley,Sturbridge,Turners Falls,Walpole,Watertown,Wellesley,Wellfleet,Williamstown,Allendale,Big Rapids,Clarkston,Dearborn,Grand Haven,Grand Rapids,Houghton,Interlochen,Mount Clemens,Mount Pleasant,Muskegon,Petoskey,Port Huron,Rothbury,Sterling Heights,Ypsilanti,Bemidji,Brainerd,Mankato,St. Cloud,Winona,Biloxi,Jackson,Oxford,Tupelo,Cape Girardeau,Columbia,Hannibal,Joplin,Maryland Heights,Rolla,Sedalia,Springfield,Bigfork,Bozeman,Great Falls,Kalispell,Big Sky,Lincoln,Ogallala,Carson City,Elko,Henderson,Incline Village,Laughlin,Primm,Concord,Conway,Hampton,Manchester,Nashua,North Conway,Portsmouth,Somersworth,Bayonne,Belmar,Bloomfield,Camden,Cherry Hill,Cranford,Englewood,Glassboro,Jersey City,Long Branch,Madison,Mahwah,Montclair,Mount Laurel,New Brunswick,Paramus,Paterson,Piscataway,Point Pleasant,Rahway,Red Bank,Rutherford,Sea Bright,Seaside Heights,Somerville,South Orange,Stanhope,Teaneck,Union City,West Long Branch,West Orange,Woodbridge,Angel Fire,Las Cruces,Red River,Santa Fe,Silver City,Taos,Alfred,Amagansett,Annandale-on-Hudson,Armonk,Ausable Forks,Batavia,Bearsville,Bethel,Binghamton,Canandaigua,Clifton Park,Corning,Croton-on-Hudson,Delhi,East Hampton,Elmira,Elmont,Farmingdale,Flushing,Fredonia,Garden City,Glens Falls,Great Neck,Greenvale,Hamilton,Huntington,Island Park,Lake George,Lake Placid,Lewiston,Long Beach,Loudonville,Mamaroneck,Massapequa,Monticello,Mount Kisco,Mount Vernon,New Paltz,New Rochelle,Niagara Falls,Nyack,Old Westbury,Olean,Oneonta,Oswego,Pawling,Plainview,Plattsburgh,Pleasantville,Riverhead,Roslyn,Sag Harbor,Saranac Lake,Selden,Smithtown,Southampton,Staten Island,Bronx,Stone Ridge,Suffern,Swan Lake,Tarrytown,Trumansburg,Wantagh,Warrensburg,Watkins Glen,West Point,Westhampton Beach,Woodstock,Yonkers,Boone,Brevard,Carrboro,Cherokee,Fletcher,Gastonia,Greenville,Hickory,High Point,Kill Devil Hills,Mebane,Nags Head,New Bern,Saxapahaw,Swannanoa,Wrightsville Beach,Minot,Athens,Bowling Green,Cuyahoga Falls,Gambier,Hebron,Legend Valley,Lima,Marietta,Massillon,Oberlin,Thornville,Toledo,Yellow Springs,Youngstown,Norman,Tahlequah,Ashland,Astoria,Bend,Cave Junction,Corvallis,Cottage Grove,Eugene,Grants Pass,Hillsboro,Hood River,Jacksonville,Klamath Falls,Lincoln City,McMinnville,North Plains,Pendleton,Redmond,Tigard,Troutdale,Welches,Allentown,Ambler,Annville,Bensalem,Bethlehem,Burgettstown,Clarion,Collegeville,Easton,Erie,Gettysburg,Glenside,Greensburg,Haverford,Hazleton,Hershey,Jim Thorpe,Kutztown,Latrobe,Mansfield,Millersville,Millvale,Montage Mountain,Moon Township,New Hope,Norristown,Phoenixville,Pottstown,Schwenksville,Scranton,Selinsgrove,Sellersville,Shippensburg,Slippery Rock,Swarthmore,Uniontown,Upper Darby,Villanova,Wilkes-Barre,Williamsport,York,Narragansett,Newport,Warwick,Woonsocket,Charleston,Folly Beach,Hartsville,Isle of Palms,Myrtle Beach,North Charleston,North Myrtle Beach,Rock Hill,Deadwood,Sturgis,Vermillion,Clarksville,Cookeville,Gatlinburg,Sewanee,Bandera,Dripping Springs,Fredericksburg,Grand Prairie,Killeen,Lubbock,Marfa,Odessa,Plano,Round Rock,San Angelo,Spicewood,Terlingua,Texarkana,The Woodlands,Waco,Wichita Falls,Heber City,Moab,Ogden,Orem,Provo,Snowbird,Springdale,St. George,West Valley City,Bondville,Essex Junction,Fairlee,Highgate,Lyndonville,Montpelier,Putney,Quechee,Stratton,Williston,Winooski,Ashburn,Bristow,Chantilly,Farmville,Galax,Glen Allen,Glen Echo,Lexington,Manassas,McLean,Norfolk,Radford,Reston,Staunton,Vienna,Williamsburg,Winchester,Bainbridge Island,Bremerton,Chelan,Cheney,Cle Elum,Darrington,Ellensburg,Issaquah,Kennewick,Longview,Mercer Island,Pasco,Port Townsend,Puyallup,Vashon Island,Wenatchee,Woodinville,Masontown,Shepherdstown,Snowshoe,Terra Alta,Baraboo,Beloit,Door County,East Troy,Fish Creek,Kenosha,Neenah,Racine,River Falls,Sheboygan,Twin Lakes,Waukesha,Whitewater,Jackson Hole,Teton Village,Lake Havasu City,Pine Bluff
"""
