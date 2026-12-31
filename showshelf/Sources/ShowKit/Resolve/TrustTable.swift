/// Written by scripts/trust.py; don't edit. Percent right, by signals.
extension Trust {
    static let order: [Question.Topic: [String]] = [.band: ["odd", "nights", "known", "guess"], .venue: ["odd", "town", "known", "nights"], .date: ["clash", "nights", "prior", "known", "alone"], .songs: ["odd", "prior", "alike", "count"]]
    static let floors: [Question.Topic: Int] = [.band: 75, .venue: 80, .date: 90, .songs: 80]
    static let rates: [String: Int] = [
        "band": 91,  // 2319 of 2541
        "band odd=n": 94,  // 2290 of 2425
        "band odd=n nights=0": 95,  // 1961 of 2056
        "band odd=n nights=0 known=n": 81,  // 292 of 360
        "band odd=n nights=0 known=n guess=n": 85,  // 232 of 274
        "band odd=n nights=0 known=n guess=y": 70,  // 60 of 86
        "band odd=n nights=0 known=y": 98,  // 1669 of 1696
        "band odd=n nights=0 known=y guess=n": 98,  // 1668 of 1694
        "band odd=n nights=0 known=y guess=y": 79,  // 1 of 2
        "band odd=n nights=1": 93,  // 260 of 281
        "band odd=n nights=1 known=n": 68,  // 36 of 54
        "band odd=n nights=1 known=n guess=n": 84,  // 19 of 22
        "band odd=n nights=1 known=n guess=y": 54,  // 17 of 32
        "band odd=n nights=1 known=y": 99,  // 224 of 227
        "band odd=n nights=1 known=y guess=n": 99,  // 223 of 226
        "band odd=n nights=1 known=y guess=y": 99,  // 1 of 1
        "band odd=n nights=2": 79,  // 69 of 88
        "band odd=n nights=2 known=n": 51,  // 16 of 33
        "band odd=n nights=2 known=n guess=n": 44,  // 9 of 21
        "band odd=n nights=2 known=n guess=y": 57,  // 7 of 12
        "band odd=n nights=2 known=y": 95,  // 53 of 55
        "band odd=n nights=2 known=y guess=n": 96,  // 53 of 55
        "band odd=y": 27,  // 29 of 116
        "band odd=y nights=0": 30,  // 26 of 85
        "band odd=y nights=0 known=n": 29,  // 24 of 83
        "band odd=y nights=0 known=n guess=n": 36,  // 16 of 44
        "band odd=y nights=0 known=n guess=y": 21,  // 8 of 39
        "band odd=y nights=0 known=y": 58,  // 2 of 2
        "band odd=y nights=0 known=y guess=n": 75,  // 2 of 2
        "band odd=y nights=1": 19,  // 3 of 17
        "band odd=y nights=1 known=n": 18,  // 3 of 17
        "band odd=y nights=1 known=n guess=n": 39,  // 3 of 6
        "band odd=y nights=1 known=n guess=y": 4,  // 0 of 11
        "band odd=y nights=2": 5,  // 0 of 14
        "band odd=y nights=2 known=n": 1,  // 0 of 14
        "band odd=y nights=2 known=n guess=n": 0,  // 0 of 7
        "band odd=y nights=2 known=n guess=y": 0,  // 0 of 7
        "date": 96,  // 2228 of 2313
        "date clash=-": 97,  // 2205 of 2275
        "date clash=- nights=0": 98,  // 1927 of 1959
        "date clash=- nights=0 prior=0": 77,  // 14 of 19
        "date clash=- nights=0 prior=0 known=n": 68,  // 10 of 15
        "date clash=- nights=0 prior=0 known=n alone=n": 67,  // 8 of 12
        "date clash=- nights=0 prior=0 known=n alone=y": 68,  // 2 of 3
        "date clash=- nights=0 prior=0 known=y": 90,  // 4 of 4
        "date clash=- nights=0 prior=0 known=y alone=n": 94,  // 2 of 2
        "date clash=- nights=0 prior=0 known=y alone=y": 94,  // 2 of 2
        "date clash=- nights=0 prior=1": 94,  // 138 of 147
        "date clash=- nights=0 prior=1 known=n": 97,  // 119 of 123
        "date clash=- nights=0 prior=1 known=n alone=n": 100,  // 77 of 77
        "date clash=- nights=0 prior=1 known=n alone=y": 92,  // 42 of 46
        "date clash=- nights=0 prior=1 known=y": 81,  // 19 of 24
        "date clash=- nights=0 prior=1 known=y alone=n": 92,  // 17 of 18
        "date clash=- nights=0 prior=1 known=y alone=y": 49,  // 2 of 6
        "date clash=- nights=0 prior=2": 99,  // 1775 of 1793
        "date clash=- nights=0 prior=2 known=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=n alone=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=y": 99,  // 1770 of 1788
        "date clash=- nights=0 prior=2 known=y alone=n": 99,  // 1371 of 1379
        "date clash=- nights=0 prior=2 known=y alone=y": 98,  // 399 of 409
        "date clash=- nights=1": 91,  // 224 of 247
        "date clash=- nights=1 prior=0": 53,  // 9 of 19
        "date clash=- nights=1 prior=0 known=n": 52,  // 1 of 2
        "date clash=- nights=1 prior=0 known=n alone=n": 51,  // 1 of 2
        "date clash=- nights=1 prior=0 known=y": 48,  // 8 of 17
        "date clash=- nights=1 prior=0 known=y alone=n": 31,  // 2 of 8
        "date clash=- nights=1 prior=0 known=y alone=y": 62,  // 6 of 9
        "date clash=- nights=1 prior=1": 100,  // 56 of 56
        "date clash=- nights=1 prior=1 known=n": 100,  // 27 of 27
        "date clash=- nights=1 prior=1 known=n alone=n": 100,  // 14 of 14
        "date clash=- nights=1 prior=1 known=n alone=y": 100,  // 13 of 13
        "date clash=- nights=1 prior=1 known=y": 100,  // 29 of 29
        "date clash=- nights=1 prior=1 known=y alone=n": 100,  // 23 of 23
        "date clash=- nights=1 prior=1 known=y alone=y": 100,  // 6 of 6
        "date clash=- nights=1 prior=2": 92,  // 159 of 172
        "date clash=- nights=1 prior=2 known=y": 92,  // 159 of 172
        "date clash=- nights=1 prior=2 known=y alone=n": 94,  // 107 of 114
        "date clash=- nights=1 prior=2 known=y alone=y": 90,  // 52 of 58
        "date clash=- nights=2": 79,  // 54 of 69
        "date clash=- nights=2 prior=0": 48,  // 1 of 4
        "date clash=- nights=2 prior=0 known=n": 36,  // 0 of 1
        "date clash=- nights=2 prior=0 known=n alone=n": 27,  // 0 of 1
        "date clash=- nights=2 prior=0 known=y": 41,  // 1 of 3
        "date clash=- nights=2 prior=0 known=y alone=y": 37,  // 1 of 3
        "date clash=- nights=2 prior=1": 78,  // 7 of 9
        "date clash=- nights=2 prior=1 known=n": 70,  // 4 of 6
        "date clash=- nights=2 prior=1 known=n alone=n": 69,  // 2 of 3
        "date clash=- nights=2 prior=1 known=n alone=y": 69,  // 2 of 3
        "date clash=- nights=2 prior=1 known=y": 89,  // 3 of 3
        "date clash=- nights=2 prior=1 known=y alone=n": 95,  // 3 of 3
        "date clash=- nights=2 prior=2": 82,  // 46 of 56
        "date clash=- nights=2 prior=2 known=n": 86,  // 1 of 1
        "date clash=- nights=2 prior=2 known=n alone=n": 90,  // 1 of 1
        "date clash=- nights=2 prior=2 known=y": 82,  // 45 of 55
        "date clash=- nights=2 prior=2 known=y alone=n": 94,  // 38 of 40
        "date clash=- nights=2 prior=2 known=y alone=y": 53,  // 7 of 15
        "date clash=n": 56,  // 11 of 22
        "date clash=n nights=0": 24,  // 0 of 4
        "date clash=n nights=0 prior=1": 10,  // 0 of 4
        "date clash=n nights=0 prior=1 known=n": 4,  // 0 of 4
        "date clash=n nights=0 prior=1 known=n alone=y": 2,  // 0 of 4
        "date clash=n nights=1": 78,  // 10 of 12
        "date clash=n nights=1 prior=0": 47,  // 0 of 2
        "date clash=n nights=1 prior=0 known=y": 28,  // 0 of 2
        "date clash=n nights=1 prior=0 known=y alone=y": 17,  // 0 of 2
        "date clash=n nights=1 prior=1": 95,  // 10 of 10
        "date clash=n nights=1 prior=1 known=y": 99,  // 10 of 10
        "date clash=n nights=1 prior=1 known=y alone=n": 99,  // 2 of 2
        "date clash=n nights=1 prior=1 known=y alone=y": 100,  // 8 of 8
        "date clash=n nights=2": 30,  // 1 of 6
        "date clash=n nights=2 prior=2": 21,  // 1 of 6
        "date clash=n nights=2 prior=2 known=y": 18,  // 1 of 6
        "date clash=n nights=2 prior=2 known=y alone=n": 39,  // 1 of 1
        "date clash=n nights=2 prior=2 known=y alone=y": 7,  // 0 of 5
        "date clash=p": 78,  // 12 of 16
        "date clash=p nights=0": 87,  // 9 of 10
        "date clash=p nights=0 prior=1": 92,  // 2 of 2
        "date clash=p nights=0 prior=1 known=n": 95,  // 2 of 2
        "date clash=p nights=0 prior=1 known=n alone=y": 97,  // 2 of 2
        "date clash=p nights=0 prior=2": 87,  // 7 of 8
        "date clash=p nights=0 prior=2 known=y": 87,  // 7 of 8
        "date clash=p nights=0 prior=2 known=y alone=y": 87,  // 7 of 8
        "date clash=p nights=1": 48,  // 1 of 4
        "date clash=p nights=1 prior=1": 49,  // 1 of 2
        "date clash=p nights=1 prior=1 known=n": 49,  // 1 of 2
        "date clash=p nights=1 prior=1 known=n alone=y": 50,  // 1 of 2
        "date clash=p nights=1 prior=2": 29,  // 0 of 2
        "date clash=p nights=1 prior=2 known=y": 17,  // 0 of 2
        "date clash=p nights=1 prior=2 known=y alone=y": 10,  // 0 of 2
        "date clash=p nights=2": 87,  // 2 of 2
        "date clash=p nights=2 prior=2": 92,  // 2 of 2
        "date clash=p nights=2 prior=2 known=y": 95,  // 2 of 2
        "date clash=p nights=2 prior=2 known=y alone=n": 96,  // 1 of 1
        "date clash=p nights=2 prior=2 known=y alone=y": 96,  // 1 of 1
        "songs": 89,  // 2049 of 2290
        "songs odd=0": 93,  // 2040 of 2204
        "songs odd=0 prior=0q": 46,  // 6 of 16
        "songs odd=0 prior=0q alike=n": 57,  // 6 of 10
        "songs odd=0 prior=0q alike=n count=-": 84,  // 5 of 5
        "songs odd=0 prior=0q alike=n count==": 34,  // 1 of 5
        "songs odd=0 prior=0q alike=y": 15,  // 0 of 6
        "songs odd=0 prior=0q alike=y count==": 5,  // 0 of 6
        "songs odd=0 prior=1": 91,  // 1129 of 1243
        "songs odd=0 prior=1 alike=n": 94,  // 1125 of 1199
        "songs odd=0 prior=1 alike=n count=-": 95,  // 864 of 906
        "songs odd=0 prior=1 alike=n count==": 91,  // 237 of 260
        "songs odd=0 prior=1 alike=n count=x": 74,  // 24 of 33
        "songs odd=0 prior=1 alike=y": 14,  // 4 of 44
        "songs odd=0 prior=1 alike=y count=-": 14,  // 4 of 29
        "songs odd=0 prior=1 alike=y count==": 3,  // 0 of 12
        "songs odd=0 prior=1 alike=y count=x": 7,  // 0 of 3
        "songs odd=0 prior=1q": 94,  // 31 of 33
        "songs odd=0 prior=1q alike=n": 92,  // 22 of 24
        "songs odd=0 prior=1q alike=n count=-": 85,  // 10 of 12
        "songs odd=0 prior=1q alike=n count==": 95,  // 2 of 2
        "songs odd=0 prior=1q alike=n count=x": 98,  // 10 of 10
        "songs odd=0 prior=1q alike=y": 98,  // 9 of 9
        "songs odd=0 prior=1q alike=y count=-": 99,  // 5 of 5
        "songs odd=0 prior=1q alike=y count=x": 99,  // 4 of 4
        "songs odd=0 prior=2": 96,  // 868 of 903
        "songs odd=0 prior=2 alike=n": 96,  // 868 of 903
        "songs odd=0 prior=2 alike=n count=-": 99,  // 14 of 14
        "songs odd=0 prior=2 alike=n count==": 96,  // 839 of 874
        "songs odd=0 prior=2 alike=n count=x": 99,  // 15 of 15
        "songs odd=0 prior=2q": 73,  // 6 of 9
        "songs odd=0 prior=2q alike=n": 68,  // 6 of 9
        "songs odd=0 prior=2q alike=n count==": 88,  // 5 of 5
        "songs odd=0 prior=2q alike=n count=x": 44,  // 1 of 4
        "songs odd=1": 19,  // 7 of 48
        "songs odd=1 prior=1": 15,  // 5 of 35
        "songs odd=1 prior=1 alike=n": 16,  // 5 of 30
        "songs odd=1 prior=1 alike=n count=-": 32,  // 5 of 14
        "songs odd=1 prior=1 alike=n count==": 3,  // 0 of 12
        "songs odd=1 prior=1 alike=n count=x": 7,  // 0 of 4
        "songs odd=1 prior=1 alike=y": 5,  // 0 of 5
        "songs odd=1 prior=1 alike=y count=-": 4,  // 0 of 1
        "songs odd=1 prior=1 alike=y count==": 3,  // 0 of 2
        "songs odd=1 prior=1 alike=y count=x": 3,  // 0 of 2
        "songs odd=1 prior=2": 16,  // 2 of 13
        "songs odd=1 prior=2 alike=n": 16,  // 2 of 13
        "songs odd=1 prior=2 alike=n count==": 16,  // 2 of 12
        "songs odd=1 prior=2 alike=n count=x": 12,  // 0 of 1
        "songs odd=2": 11,  // 2 of 38
        "songs odd=2 prior=1": 1,  // 0 of 26
        "songs odd=2 prior=1 alike=n": 0,  // 0 of 10
        "songs odd=2 prior=1 alike=n count==": 0,  // 0 of 3
        "songs odd=2 prior=1 alike=n count=x": 0,  // 0 of 7
        "songs odd=2 prior=1 alike=y": 0,  // 0 of 16
        "songs odd=2 prior=1 alike=y count=-": 0,  // 0 of 6
        "songs odd=2 prior=1 alike=y count==": 0,  // 0 of 9
        "songs odd=2 prior=1 alike=y count=x": 0,  // 0 of 1
        "songs odd=2 prior=1q": 9,  // 0 of 1
        "songs odd=2 prior=1q alike=y": 6,  // 0 of 1
        "songs odd=2 prior=1q alike=y count=-": 5,  // 0 of 1
        "songs odd=2 prior=2": 18,  // 2 of 10
        "songs odd=2 prior=2 alike=n": 36,  // 2 of 4
        "songs odd=2 prior=2 alike=n count==": 44,  // 2 of 4
        "songs odd=2 prior=2 alike=y": 6,  // 0 of 6
        "songs odd=2 prior=2 alike=y count==": 5,  // 0 of 1
        "songs odd=2 prior=2 alike=y count=x": 2,  // 0 of 5
        "songs odd=2 prior=2q": 9,  // 0 of 1
        "songs odd=2 prior=2q alike=y": 6,  // 0 of 1
        "songs odd=2 prior=2q alike=y count=x": 5,  // 0 of 1
        "venue": 85,  // 1923 of 2252
        "venue odd=n": 90,  // 1718 of 1901
        "venue odd=n town=k": 94,  // 1644 of 1748
        "venue odd=n town=k known=n": 89,  // 230 of 258
        "venue odd=n town=k known=n nights=0": 92,  // 204 of 222
        "venue odd=n town=k known=n nights=1": 84,  // 26 of 31
        "venue odd=n town=k known=n nights=2": 33,  // 0 of 5
        "venue odd=n town=k known=w": 93,  // 426 of 458
        "venue odd=n town=k known=w nights=0": 92,  // 365 of 395
        "venue odd=n town=k known=w nights=1": 100,  // 49 of 49
        "venue odd=n town=k known=w nights=2": 87,  // 12 of 14
        "venue odd=n town=k known=y": 96,  // 988 of 1032
        "venue odd=n town=k known=y nights=0": 97,  // 839 of 864
        "venue odd=n town=k known=y nights=1": 90,  // 118 of 132
        "venue odd=n town=k known=y nights=2": 87,  // 31 of 36
        "venue odd=n town=n": 32,  // 31 of 103
        "venue odd=n town=n known=n": 16,  // 11 of 72
        "venue odd=n town=n known=n nights=0": 20,  // 11 of 54
        "venue odd=n town=n known=n nights=1": 6,  // 0 of 5
        "venue odd=n town=n known=n nights=2": 3,  // 0 of 13
        "venue odd=n town=n known=w": 62,  // 20 of 31
        "venue odd=n town=n known=w nights=0": 66,  // 20 of 30
        "venue odd=n town=n known=w nights=1": 46,  // 0 of 1
        "venue odd=n town=r": 99,  // 33 of 33
        "venue odd=n town=r known=n": 100,  // 4 of 4
        "venue odd=n town=r known=n nights=0": 100,  // 4 of 4
        "venue odd=n town=r known=w": 100,  // 25 of 25
        "venue odd=n town=r known=w nights=0": 100,  // 22 of 22
        "venue odd=n town=r known=w nights=1": 100,  // 3 of 3
        "venue odd=n town=r known=y": 100,  // 4 of 4
        "venue odd=n town=r known=y nights=0": 100,  // 2 of 2
        "venue odd=n town=r known=y nights=1": 100,  // 2 of 2
        "venue odd=n town=u": 64,  // 10 of 17
        "venue odd=n town=u known=n": 61,  // 6 of 10
        "venue odd=n town=u known=n nights=0": 60,  // 6 of 10
        "venue odd=n town=u known=w": 74,  // 4 of 5
        "venue odd=n town=u known=w nights=0": 78,  // 4 of 5
        "venue odd=n town=u known=y": 38,  // 0 of 2
        "venue odd=n town=u known=y nights=0": 23,  // 0 of 2
        "venue odd=x": 36,  // 62 of 176
        "venue odd=x town=k": 53,  // 56 of 104
        "venue odd=x town=k known=n": 46,  // 20 of 44
        "venue odd=x town=k known=n nights=0": 42,  // 14 of 34
        "venue odd=x town=k known=n nights=1": 74,  // 6 of 7
        "venue odd=x town=k known=n nights=2": 23,  // 0 of 3
        "venue odd=x town=k known=w": 60,  // 36 of 60
        "venue odd=x town=k known=w nights=0": 62,  // 28 of 45
        "venue odd=x town=k known=w nights=1": 68,  // 7 of 10
        "venue odd=x town=k known=w nights=2": 35,  // 1 of 5
        "venue odd=x town=n": 6,  // 3 of 63
        "venue odd=x town=n known=n": 4,  // 1 of 25
        "venue odd=x town=n known=n nights=0": 7,  // 1 of 13
        "venue odd=x town=n known=n nights=1": 2,  // 0 of 4
        "venue odd=x town=n known=n nights=2": 1,  // 0 of 8
        "venue odd=x town=n known=w": 5,  // 2 of 38
        "venue odd=x town=n known=w nights=0": 6,  // 2 of 33
        "venue odd=x town=n known=w nights=1": 3,  // 0 of 2
        "venue odd=x town=n known=w nights=2": 3,  // 0 of 3
        "venue odd=x town=r": 41,  // 3 of 7
        "venue odd=x town=r known=n": 24,  // 0 of 2
        "venue odd=x town=r known=n nights=0": 18,  // 0 of 1
        "venue odd=x town=r known=n nights=1": 18,  // 0 of 1
        "venue odd=x town=r known=w": 53,  // 3 of 5
        "venue odd=x town=r known=w nights=0": 76,  // 3 of 3
        "venue odd=x town=r known=w nights=1": 32,  // 0 of 2
        "venue odd=x town=u": 22,  // 0 of 2
        "venue odd=x town=u known=n": 13,  // 0 of 2
        "venue odd=x town=u known=n nights=1": 8,  // 0 of 2
        "venue odd=y": 82,  // 143 of 175
        "venue odd=y town=k": 89,  // 124 of 139
        "venue odd=y town=k known=n": 72,  // 32 of 45
        "venue odd=y town=k known=n nights=0": 70,  // 25 of 36
        "venue odd=y town=k known=n nights=1": 91,  // 6 of 6
        "venue odd=y town=k known=n nights=2": 53,  // 1 of 3
        "venue odd=y town=k known=w": 98,  // 92 of 94
        "venue odd=y town=k known=w nights=0": 97,  // 71 of 73
        "venue odd=y town=k known=w nights=1": 100,  // 16 of 16
        "venue odd=y town=k known=w nights=2": 99,  // 5 of 5
        "venue odd=y town=n": 17,  // 1 of 17
        "venue odd=y town=n known=n": 4,  // 0 of 9
        "venue odd=y town=n known=n nights=0": 1,  // 0 of 8
        "venue odd=y town=n known=n nights=1": 3,  // 0 of 1
        "venue odd=y town=n known=w": 14,  // 1 of 8
        "venue odd=y town=n known=w nights=0": 14,  // 1 of 7
        "venue odd=y town=n known=w nights=1": 10,  // 0 of 1
        "venue odd=y town=r": 97,  // 18 of 18
        "venue odd=y town=r known=n": 99,  // 7 of 7
        "venue odd=y town=r known=n nights=0": 100,  // 5 of 5
        "venue odd=y town=r known=n nights=1": 100,  // 2 of 2
        "venue odd=y town=r known=w": 99,  // 11 of 11
        "venue odd=y town=r known=w nights=0": 100,  // 9 of 9
        "venue odd=y town=r known=w nights=1": 100,  // 2 of 2
        "venue odd=y town=u": 61,  // 0 of 1
        "venue odd=y town=u known=n": 46,  // 0 of 1
        "venue odd=y town=u known=n nights=0": 34,  // 0 of 1
    ]
}
