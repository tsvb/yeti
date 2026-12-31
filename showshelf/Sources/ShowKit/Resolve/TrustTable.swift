/// Written by scripts/trust.py; don't edit. Percent right, by signals.
extension Trust {
    static let order: [Question.Topic: [String]] = [.band: ["odd", "nights", "known", "guess"], .venue: ["town", "nights", "odd", "known"], .date: ["nights", "alone", "loose"], .songs: ["agree", "odd", "prior", "alike", "count"]]
    static let floors: [Question.Topic: Int] = [.band: 75, .venue: 75, .date: 90, .songs: 75]
    static let rates: [String: Int] = [
        "band": 87,  // 1526 of 1746
        "band odd=n": 93,  // 1487 of 1594
        "band odd=n nights=0": 95,  // 1221 of 1279
        "band odd=n nights=0 known=n": 89,  // 377 of 424
        "band odd=n nights=0 known=n guess=n": 91,  // 299 of 327
        "band odd=n nights=0 known=n guess=y": 81,  // 78 of 97
        "band odd=n nights=0 known=y": 99,  // 844 of 855
        "band odd=n nights=0 known=y guess=n": 99,  // 844 of 855
        "band odd=n nights=1": 89,  // 206 of 231
        "band odd=n nights=1 known=n": 67,  // 47 of 71
        "band odd=n nights=1 known=n guess=n": 85,  // 26 of 30
        "band odd=n nights=1 known=n guess=y": 52,  // 21 of 41
        "band odd=n nights=1 known=y": 99,  // 159 of 160
        "band odd=n nights=1 known=y guess=n": 99,  // 159 of 160
        "band odd=n nights=2": 72,  // 60 of 84
        "band odd=n nights=2 known=n": 45,  // 15 of 35
        "band odd=n nights=2 known=n guess=n": 37,  // 8 of 22
        "band odd=n nights=2 known=n guess=y": 52,  // 7 of 13
        "band odd=n nights=2 known=y": 91,  // 45 of 49
        "band odd=n nights=2 known=y guess=n": 92,  // 45 of 49
        "band odd=y": 27,  // 39 of 152
        "band odd=y nights=0": 29,  // 31 of 105
        "band odd=y nights=0 known=n": 30,  // 31 of 105
        "band odd=y nights=0 known=n guess=n": 37,  // 18 of 48
        "band odd=y nights=0 known=n guess=y": 23,  // 13 of 57
        "band odd=y nights=1": 28,  // 8 of 28
        "band odd=y nights=1 known=n": 29,  // 8 of 28
        "band odd=y nights=1 known=n guess=n": 60,  // 7 of 10
        "band odd=y nights=1 known=n guess=y": 9,  // 1 of 18
        "band odd=y nights=2": 4,  // 0 of 19
        "band odd=y nights=2 known=n": 0,  // 0 of 19
        "band odd=y nights=2 known=n guess=n": 0,  // 0 of 7
        "band odd=y nights=2 known=n guess=y": 0,  // 0 of 12
        "date": 95,  // 1514 of 1597
        "date nights=0": 98,  // 1262 of 1294
        "date nights=0 alone=n": 99,  // 927 of 938
        "date nights=0 alone=n loose=n": 99,  // 877 of 884
        "date nights=0 alone=n loose=y": 93,  // 50 of 54
        "date nights=0 alone=y": 94,  // 335 of 356
        "date nights=0 alone=y loose=n": 94,  // 301 of 320
        "date nights=0 alone=y loose=y": 94,  // 34 of 36
        "date nights=1": 89,  // 196 of 221
        "date nights=1 alone=n": 90,  // 115 of 128
        "date nights=1 alone=n loose=n": 90,  // 110 of 122
        "date nights=1 alone=n loose=y": 85,  // 5 of 6
        "date nights=1 alone=y": 87,  // 81 of 93
        "date nights=1 alone=y loose=n": 88,  // 74 of 84
        "date nights=1 alone=y loose=y": 80,  // 7 of 9
        "date nights=2": 69,  // 56 of 82
        "date nights=2 alone=n": 90,  // 43 of 47
        "date nights=2 alone=n loose=n": 91,  // 41 of 45
        "date nights=2 alone=n loose=y": 94,  // 2 of 2
        "date nights=2 alone=y": 40,  // 13 of 35
        "date nights=2 alone=y loose=n": 37,  // 10 of 27
        "date nights=2 alone=y loose=y": 38,  // 3 of 8
        "songs": 85,  // 1308 of 1534
        "songs agree=0": 85,  // 1261 of 1485
        "songs agree=0 odd=0": 89,  // 1233 of 1386
        "songs agree=0 odd=0 prior=0q": 33,  // 3 of 14
        "songs agree=0 odd=0 prior=0q alike=n": 29,  // 3 of 11
        "songs agree=0 odd=0 prior=0q alike=n count=-": 64,  // 3 of 3
        "songs agree=0 odd=0 prior=0q alike=n count==": 8,  // 0 of 8
        "songs agree=0 odd=0 prior=0q alike=y": 17,  // 0 of 3
        "songs agree=0 odd=0 prior=0q alike=y count==": 8,  // 0 of 3
        "songs agree=0 odd=0 prior=1": 88,  // 774 of 879
        "songs agree=0 odd=0 prior=1 alike=n": 90,  // 770 of 859
        "songs agree=0 odd=0 prior=1 alike=n count=-": 92,  // 575 of 625
        "songs agree=0 odd=0 prior=1 alike=n count==": 91,  // 182 of 200
        "songs agree=0 odd=0 prior=1 alike=n count=x": 42,  // 13 of 34
        "songs agree=0 odd=0 prior=1 alike=y": 29,  // 4 of 20
        "songs agree=0 odd=0 prior=1 alike=y count=-": 32,  // 4 of 12
        "songs agree=0 odd=0 prior=1 alike=y count==": 10,  // 0 of 6
        "songs agree=0 odd=0 prior=1 alike=y count=x": 17,  // 0 of 2
        "songs agree=0 odd=0 prior=1q": 98,  // 17 of 17
        "songs agree=0 odd=0 prior=1q alike=n": 100,  // 7 of 7
        "songs agree=0 odd=0 prior=1q alike=n count=-": 100,  // 3 of 3
        "songs agree=0 odd=0 prior=1q alike=n count==": 100,  // 2 of 2
        "songs agree=0 odd=0 prior=1q alike=n count=x": 100,  // 2 of 2
        "songs agree=0 odd=0 prior=1q alike=y": 100,  // 10 of 10
        "songs agree=0 odd=0 prior=1q alike=y count=-": 100,  // 10 of 10
        "songs agree=0 odd=0 prior=2": 93,  // 435 of 469
        "songs agree=0 odd=0 prior=2 alike=n": 93,  // 435 of 469
        "songs agree=0 odd=0 prior=2 alike=n count=-": 98,  // 10 of 10
        "songs agree=0 odd=0 prior=2 alike=n count==": 92,  // 414 of 448
        "songs agree=0 odd=0 prior=2 alike=n count=x": 98,  // 11 of 11
        "songs agree=0 odd=0 prior=2q": 67,  // 4 of 7
        "songs agree=0 odd=0 prior=2q alike=n": 60,  // 4 of 7
        "songs agree=0 odd=0 prior=2q alike=n count==": 76,  // 2 of 2
        "songs agree=0 odd=0 prior=2q alike=n count=x": 48,  // 2 of 5
        "songs agree=0 odd=1": 61,  // 28 of 47
        "songs agree=0 odd=1 prior=1": 51,  // 15 of 30
        "songs agree=0 odd=1 prior=1 alike=n": 61,  // 15 of 24
        "songs agree=0 odd=1 prior=1 alike=n count=-": 87,  // 6 of 6
        "songs agree=0 odd=1 prior=1 alike=n count==": 47,  // 7 of 16
        "songs agree=0 odd=1 prior=1 alike=n count=x": 77,  // 2 of 2
        "songs agree=0 odd=1 prior=1 alike=y": 17,  // 0 of 6
        "songs agree=0 odd=1 prior=1 alike=y count=-": 10,  // 0 of 2
        "songs agree=0 odd=1 prior=1 alike=y count==": 10,  // 0 of 2
        "songs agree=0 odd=1 prior=1 alike=y count=x": 10,  // 0 of 2
        "songs agree=0 odd=1 prior=2": 74,  // 13 of 17
        "songs agree=0 odd=1 prior=2 alike=n": 76,  // 13 of 17
        "songs agree=0 odd=1 prior=2 alike=n count==": 76,  // 13 of 17
        "songs agree=0 odd=2": 5,  // 0 of 52
        "songs agree=0 odd=2 prior=1": 0,  // 0 of 36
        "songs agree=0 odd=2 prior=1 alike=n": 0,  // 0 of 12
        "songs agree=0 odd=2 prior=1 alike=n count==": 0,  // 0 of 2
        "songs agree=0 odd=2 prior=1 alike=n count=x": 0,  // 0 of 10
        "songs agree=0 odd=2 prior=1 alike=y": 0,  // 0 of 24
        "songs agree=0 odd=2 prior=1 alike=y count=-": 0,  // 0 of 12
        "songs agree=0 odd=2 prior=1 alike=y count==": 0,  // 0 of 10
        "songs agree=0 odd=2 prior=1 alike=y count=x": 0,  // 0 of 2
        "songs agree=0 odd=2 prior=1q": 3,  // 0 of 2
        "songs agree=0 odd=2 prior=1q alike=y": 2,  // 0 of 2
        "songs agree=0 odd=2 prior=1q alike=y count=-": 1,  // 0 of 2
        "songs agree=0 odd=2 prior=2": 1,  // 0 of 13
        "songs agree=0 odd=2 prior=2 alike=n": 1,  // 0 of 2
        "songs agree=0 odd=2 prior=2 alike=n count==": 0,  // 0 of 2
        "songs agree=0 odd=2 prior=2 alike=y": 0,  // 0 of 11
        "songs agree=0 odd=2 prior=2 alike=y count=x": 0,  // 0 of 11
        "songs agree=0 odd=2 prior=2q": 3,  // 0 of 1
        "songs agree=0 odd=2 prior=2q alike=y": 3,  // 0 of 1
        "songs agree=0 odd=2 prior=2q alike=y count=x": 2,  // 0 of 1
        "songs agree=2": 95,  // 47 of 49
        "songs agree=2 odd=0": 100,  // 45 of 45
        "songs agree=2 odd=0 prior=2": 100,  // 45 of 45
        "songs agree=2 odd=0 prior=2 alike=n": 100,  // 45 of 45
        "songs agree=2 odd=0 prior=2 alike=n count==": 100,  // 45 of 45
        "songs agree=2 odd=1": 69,  // 2 of 4
        "songs agree=2 odd=1 prior=2": 58,  // 2 of 4
        "songs agree=2 odd=1 prior=2 alike=n": 54,  // 2 of 4
        "songs agree=2 odd=1 prior=2 alike=n count==": 72,  // 2 of 2
        "songs agree=2 odd=1 prior=2 alike=n count=x": 32,  // 0 of 2
        "venue": 83,  // 1275 of 1542
        "venue town=k": 91,  // 1208 of 1333
        "venue town=k nights=0": 92,  // 969 of 1052
        "venue town=k nights=0 odd=n": 95,  // 870 of 915
        "venue town=k nights=0 odd=n known=n": 88,  // 148 of 168
        "venue town=k nights=0 odd=n known=w": 95,  // 225 of 238
        "venue town=k nights=0 odd=n known=y": 98,  // 497 of 509
        "venue town=k nights=0 odd=y": 73,  // 99 of 137
        "venue town=k nights=0 odd=y known=n": 50,  // 23 of 47
        "venue town=k nights=0 odd=y known=w": 84,  // 76 of 90
        "venue town=k nights=1": 89,  // 186 of 209
        "venue town=k nights=1 odd=n": 89,  // 156 of 175
        "venue town=k nights=1 odd=n known=n": 80,  // 18 of 23
        "venue town=k nights=1 odd=n known=w": 95,  // 42 of 44
        "venue town=k nights=1 odd=n known=y": 89,  // 96 of 108
        "venue town=k nights=1 odd=y": 88,  // 30 of 34
        "venue town=k nights=1 odd=y known=n": 98,  // 12 of 12
        "venue town=k nights=1 odd=y known=w": 83,  // 18 of 22
        "venue town=k nights=2": 74,  // 53 of 72
        "venue town=k nights=2 odd=n": 83,  // 44 of 53
        "venue town=k nights=2 odd=n known=w": 78,  // 17 of 22
        "venue town=k nights=2 odd=n known=y": 87,  // 27 of 31
        "venue town=k nights=2 odd=y": 51,  // 9 of 19
        "venue town=k nights=2 odd=y known=n": 25,  // 1 of 7
        "venue town=k nights=2 odd=y known=w": 64,  // 8 of 12
        "venue town=n": 17,  // 23 of 151
        "venue town=n nights=0": 21,  // 23 of 111
        "venue town=n nights=0 odd=n": 23,  // 19 of 84
        "venue town=n nights=0 odd=n known=n": 12,  // 6 of 52
        "venue town=n nights=0 odd=n known=w": 39,  // 13 of 32
        "venue town=n nights=0 odd=y": 15,  // 4 of 27
        "venue town=n nights=0 odd=y known=n": 22,  // 2 of 8
        "venue town=n nights=0 odd=y known=w": 11,  // 2 of 19
        "venue town=n nights=1": 3,  // 0 of 16
        "venue town=n nights=1 odd=n": 1,  // 0 of 7
        "venue town=n nights=1 odd=n known=n": 0,  // 0 of 5
        "venue town=n nights=1 odd=n known=w": 0,  // 0 of 2
        "venue town=n nights=1 odd=y": 1,  // 0 of 9
        "venue town=n nights=1 odd=y known=n": 0,  // 0 of 5
        "venue town=n nights=1 odd=y known=w": 0,  // 0 of 4
        "venue town=n nights=2": 2,  // 0 of 24
        "venue town=n nights=2 odd=n": 0,  // 0 of 22
        "venue town=n nights=2 odd=n known=n": 0,  // 0 of 17
        "venue town=n nights=2 odd=n known=w": 0,  // 0 of 5
        "venue town=n nights=2 odd=y": 1,  // 0 of 2
        "venue town=n nights=2 odd=y known=n": 1,  // 0 of 2
        "venue town=r": 90,  // 38 of 42
        "venue town=r nights=0": 96,  // 29 of 30
        "venue town=r nights=0 odd=n": 99,  // 18 of 18
        "venue town=r nights=0 odd=n known=n": 100,  // 4 of 4
        "venue town=r nights=0 odd=n known=w": 100,  // 12 of 12
        "venue town=r nights=0 odd=n known=y": 100,  // 2 of 2
        "venue town=r nights=0 odd=y": 93,  // 11 of 12
        "venue town=r nights=0 odd=y known=n": 96,  // 3 of 3
        "venue town=r nights=0 odd=y known=w": 90,  // 8 of 9
        "venue town=r nights=1": 78,  // 9 of 12
        "venue town=r nights=1 odd=n": 92,  // 5 of 5
        "venue town=r nights=1 odd=n known=w": 96,  // 3 of 3
        "venue town=r nights=1 odd=n known=y": 95,  // 2 of 2
        "venue town=r nights=1 odd=y": 63,  // 4 of 7
        "venue town=r nights=1 odd=y known=n": 65,  // 2 of 3
        "venue town=r nights=1 odd=y known=w": 56,  // 2 of 4
        "venue town=u": 45,  // 6 of 16
        "venue town=u nights=0": 43,  // 6 of 14
        "venue town=u nights=0 odd=n": 46,  // 6 of 13
        "venue town=u nights=0 odd=n known=n": 54,  // 4 of 7
        "venue town=u nights=0 odd=n known=w": 56,  // 2 of 3
        "venue town=u nights=0 odd=n known=y": 23,  // 0 of 3
        "venue town=u nights=0 odd=y": 32,  // 0 of 1
        "venue town=u nights=0 odd=y known=n": 24,  // 0 of 1
        "venue town=u nights=1": 27,  // 0 of 2
        "venue town=u nights=1 odd=n": 16,  // 0 of 2
        "venue town=u nights=1 odd=n known=n": 10,  // 0 of 2
    ]
}
