/// Written by scripts/trust.py from every practice set; don't edit. Percent right, by signals.
extension Trust {
    static let order: [Question.Topic: [String]] = [.band: ["known", "odd", "guess"], .venue: ["town", "known", "odd", "prior"], .date: ["prior", "agree"], .songs: ["count", "odd"]]
    static let floors: [Question.Topic: Int] = [.band: 80, .venue: 70, .date: 80, .songs: 70]
    static let rates: [String: Int] = [
        "band": 94,  // 572 of 608
        "band known=n": 88,  // 238 of 271
        "band known=n odd=n": 94,  // 221 of 235
        "band known=n odd=n guess=n": 96,  // 173 of 181
        "band known=n odd=n guess=y": 89,  // 48 of 54
        "band known=n odd=y": 50,  // 17 of 36
        "band known=n odd=y guess=n": 56,  // 12 of 21
        "band known=n odd=y guess=y": 36,  // 5 of 15
        "band known=y": 99,  // 334 of 337
        "band known=y odd=n": 99,  // 334 of 337
        "band known=y odd=n guess=n": 99,  // 334 of 337
        "date": 99,  // 583 of 586
        "date prior=0": 66,  // 3 of 6
        "date prior=0 agree=1": 55,  // 3 of 6
        "date prior=1": 100,  // 51 of 51
        "date prior=1 agree=1": 100,  // 36 of 36
        "date prior=1 agree=2": 100,  // 15 of 15
        "date prior=2": 100,  // 529 of 529
        "date prior=2 agree=1": 100,  // 221 of 221
        "date prior=2 agree=2": 100,  // 308 of 308
        "songs": 95,  // 546 of 573
        "songs count=-": 100,  // 232 of 233
        "songs count=- odd=0": 100,  // 209 of 210
        "songs count=- odd=1": 100,  // 20 of 20
        "songs count=- odd=2": 100,  // 3 of 3
        "songs count==": 94,  // 306 of 324
        "songs count== odd=0": 96,  // 276 of 287
        "songs count== odd=1": 81,  // 28 of 35
        "songs count== odd=2": 97,  // 2 of 2
        "songs count=x": 57,  // 8 of 16
        "songs count=x odd=0": 79,  // 7 of 8
        "songs count=x odd=1": 68,  // 1 of 1
        "songs count=x odd=2": 17,  // 0 of 7
        "venue": 92,  // 511 of 556
        "venue town=k": 96,  // 489 of 508
        "venue town=k known=n": 91,  // 77 of 85
        "venue town=k known=n odd=n": 96,  // 68 of 71
        "venue town=k known=n odd=n prior=0": 98,  // 4 of 4
        "venue town=k known=n odd=n prior=1": 99,  // 9 of 9
        "venue town=k known=n odd=n prior=2": 95,  // 55 of 58
        "venue town=k known=n odd=y": 69,  // 9 of 14
        "venue town=k known=n odd=y prior=0": 26,  // 0 of 5
        "venue town=k known=n odd=y prior=2": 92,  // 9 of 9
        "venue town=k known=w": 96,  // 150 of 156
        "venue town=k known=w odd=n": 96,  // 115 of 120
        "venue town=k known=w odd=n prior=1": 91,  // 19 of 21
        "venue town=k known=w odd=n prior=2": 97,  // 96 of 99
        "venue town=k known=w odd=y": 97,  // 35 of 36
        "venue town=k known=w odd=y prior=0": 82,  // 2 of 3
        "venue town=k known=w odd=y prior=1": 99,  // 11 of 11
        "venue town=k known=w odd=y prior=2": 100,  // 22 of 22
        "venue town=k known=y": 98,  // 262 of 267
        "venue town=k known=y odd=n": 98,  // 262 of 267
        "venue town=k known=y odd=n prior=0": 99,  // 1 of 1
        "venue town=k known=y odd=n prior=1": 100,  // 35 of 35
        "venue town=k known=y odd=n prior=2": 98,  // 226 of 231
        "venue town=n": 28,  // 5 of 25
        "venue town=n known=n": 9,  // 1 of 17
        "venue town=n known=n odd=n": 2,  // 0 of 11
        "venue town=n known=n odd=n prior=0": 0,  // 0 of 10
        "venue town=n known=n odd=n prior=2": 1,  // 0 of 1
        "venue town=n known=n odd=y": 14,  // 1 of 6
        "venue town=n known=n odd=y prior=0": 16,  // 1 of 6
        "venue town=n known=w": 44,  // 4 of 8
        "venue town=n known=w odd=n": 53,  // 4 of 7
        "venue town=n known=w odd=n prior=0": 56,  // 4 of 7
        "venue town=n known=w odd=y": 33,  // 0 of 1
        "venue town=n known=w odd=y prior=0": 25,  // 0 of 1
        "venue town=r": 89,  // 16 of 18
        "venue town=r known=n": 95,  // 4 of 4
        "venue town=r known=n odd=n": 97,  // 2 of 2
        "venue town=r known=n odd=n prior=1": 98,  // 1 of 1
        "venue town=r known=n odd=n prior=2": 98,  // 1 of 1
        "venue town=r known=n odd=y": 97,  // 2 of 2
        "venue town=r known=n odd=y prior=2": 98,  // 2 of 2
        "venue town=r known=w": 85,  // 10 of 12
        "venue town=r known=w odd=n": 95,  // 7 of 7
        "venue town=r known=w odd=n prior=2": 99,  // 7 of 7
        "venue town=r known=w odd=y": 69,  // 3 of 5
        "venue town=r known=w odd=y prior=0": 77,  // 1 of 1
        "venue town=r known=w odd=y prior=2": 58,  // 2 of 4
        "venue town=r known=y": 94,  // 2 of 2
        "venue town=r known=y odd=n": 96,  // 2 of 2
        "venue town=r known=y odd=n prior=2": 98,  // 2 of 2
        "venue town=u": 47,  // 1 of 5
        "venue town=u known=n": 40,  // 1 of 3
        "venue town=u known=n odd=n": 44,  // 1 of 2
        "venue town=u known=n odd=n prior=1": 58,  // 1 of 1
        "venue town=u known=n odd=n prior=2": 33,  // 0 of 1
        "venue town=u known=n odd=y": 30,  // 0 of 1
        "venue town=u known=n odd=y prior=1": 23,  // 0 of 1
        "venue town=u known=w": 35,  // 0 of 1
        "venue town=u known=w odd=n": 26,  // 0 of 1
        "venue town=u known=w odd=n prior=2": 20,  // 0 of 1
        "venue town=u known=y": 35,  // 0 of 1
        "venue town=u known=y odd=n": 26,  // 0 of 1
        "venue town=u known=y odd=n prior=2": 20,  // 0 of 1
    ]
}
