/// Written by scripts/trust.py; don't edit. Percent right, by signals.
extension Trust {
    static let order: [Question.Topic: [String]] = [.band: ["odd", "nights", "known", "guess"], .venue: ["odd", "town", "known", "nights"], .date: ["clash", "nights", "prior", "known", "alone"], .songs: ["odd", "prior", "alike", "count"]]
    static let floors: [Question.Topic: Int] = [.band: 75, .venue: 80, .date: 90, .songs: 80]
    static let rates: [String: Int] = [
        "band": 89,  // 1914 of 2139
        "band odd=n": 94,  // 1879 of 2002
        "band odd=n nights=0": 96,  // 1585 of 1656
        "band odd=n nights=0 known=n": 88,  // 383 of 436
        "band odd=n nights=0 known=n guess=n": 91,  // 311 of 342
        "band odd=n nights=0 known=n guess=y": 77,  // 72 of 94
        "band odd=n nights=0 known=y": 99,  // 1202 of 1220
        "band odd=n nights=0 known=y guess=n": 99,  // 1202 of 1220
        "band odd=n nights=1": 90,  // 226 of 251
        "band odd=n nights=1 known=n": 65,  // 38 of 60
        "band odd=n nights=1 known=n guess=n": 84,  // 24 of 28
        "band odd=n nights=1 known=n guess=y": 46,  // 14 of 32
        "band odd=n nights=1 known=y": 98,  // 188 of 191
        "band odd=n nights=1 known=y guess=n": 98,  // 187 of 190
        "band odd=n nights=1 known=y guess=y": 99,  // 1 of 1
        "band odd=n nights=2": 72,  // 68 of 95
        "band odd=n nights=2 known=n": 45,  // 17 of 40
        "band odd=n nights=2 known=n guess=n": 38,  // 10 of 27
        "band odd=n nights=2 known=n guess=y": 52,  // 7 of 13
        "band odd=n nights=2 known=y": 92,  // 51 of 55
        "band odd=n nights=2 known=y guess=n": 93,  // 51 of 55
        "band odd=y": 27,  // 35 of 137
        "band odd=y nights=0": 31,  // 31 of 100
        "band odd=y nights=0 known=n": 30,  // 29 of 98
        "band odd=y nights=0 known=n guess=n": 38,  // 19 of 50
        "band odd=y nights=0 known=n guess=y": 21,  // 10 of 48
        "band odd=y nights=0 known=y": 59,  // 2 of 2
        "band odd=y nights=0 known=y guess=n": 75,  // 2 of 2
        "band odd=y nights=1": 18,  // 4 of 23
        "band odd=y nights=1 known=n": 18,  // 4 of 23
        "band odd=y nights=1 known=n guess=n": 45,  // 4 of 7
        "band odd=y nights=1 known=n guess=y": 3,  // 0 of 16
        "band odd=y nights=2": 5,  // 0 of 14
        "band odd=y nights=2 known=n": 1,  // 0 of 14
        "band odd=y nights=2 known=n guess=n": 0,  // 0 of 7
        "band odd=y nights=2 known=n guess=y": 0,  // 0 of 7
        "date": 96,  // 1875 of 1956
        "date clash=-": 97,  // 1851 of 1915
        "date clash=- nights=0": 98,  // 1595 of 1622
        "date clash=- nights=0 prior=0": 73,  // 11 of 16
        "date clash=- nights=0 prior=0 known=n": 69,  // 11 of 16
        "date clash=- nights=0 prior=0 known=n alone=n": 69,  // 9 of 13
        "date clash=- nights=0 prior=0 known=n alone=y": 68,  // 2 of 3
        "date clash=- nights=0 prior=1": 94,  // 99 of 106
        "date clash=- nights=0 prior=1 known=n": 95,  // 86 of 90
        "date clash=- nights=0 prior=1 known=n alone=n": 100,  // 56 of 56
        "date clash=- nights=0 prior=1 known=n alone=y": 89,  // 30 of 34
        "date clash=- nights=0 prior=1 known=y": 83,  // 13 of 16
        "date clash=- nights=0 prior=1 known=y alone=n": 91,  // 13 of 14
        "date clash=- nights=0 prior=1 known=y alone=y": 50,  // 0 of 2
        "date clash=- nights=0 prior=2": 99,  // 1485 of 1500
        "date clash=- nights=0 prior=2 known=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=n alone=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=y": 99,  // 1480 of 1495
        "date clash=- nights=0 prior=2 known=y alone=n": 99,  // 1132 of 1138
        "date clash=- nights=0 prior=2 known=y alone=y": 97,  // 348 of 357
        "date clash=- nights=1": 91,  // 203 of 223
        "date clash=- nights=1 prior=0": 58,  // 10 of 19
        "date clash=- nights=1 prior=0 known=n": 68,  // 1 of 1
        "date clash=- nights=1 prior=0 known=n alone=n": 76,  // 1 of 1
        "date clash=- nights=1 prior=0 known=y": 51,  // 9 of 18
        "date clash=- nights=1 prior=0 known=y alone=n": 32,  // 2 of 8
        "date clash=- nights=1 prior=0 known=y alone=y": 66,  // 7 of 10
        "date clash=- nights=1 prior=1": 99,  // 50 of 50
        "date clash=- nights=1 prior=1 known=n": 100,  // 24 of 24
        "date clash=- nights=1 prior=1 known=n alone=n": 100,  // 12 of 12
        "date clash=- nights=1 prior=1 known=n alone=y": 100,  // 12 of 12
        "date clash=- nights=1 prior=1 known=y": 100,  // 26 of 26
        "date clash=- nights=1 prior=1 known=y alone=n": 100,  // 20 of 20
        "date clash=- nights=1 prior=1 known=y alone=y": 100,  // 6 of 6
        "date clash=- nights=1 prior=2": 93,  // 143 of 154
        "date clash=- nights=1 prior=2 known=y": 93,  // 143 of 154
        "date clash=- nights=1 prior=2 known=y alone=n": 93,  // 91 of 98
        "date clash=- nights=1 prior=2 known=y alone=y": 93,  // 52 of 56
        "date clash=- nights=2": 77,  // 53 of 70
        "date clash=- nights=2 prior=0": 37,  // 1 of 6
        "date clash=- nights=2 prior=0 known=n": 22,  // 0 of 2
        "date clash=- nights=2 prior=0 known=n alone=n": 13,  // 0 of 2
        "date clash=- nights=2 prior=0 known=y": 30,  // 1 of 4
        "date clash=- nights=2 prior=0 known=y alone=y": 27,  // 1 of 4
        "date clash=- nights=2 prior=1": 77,  // 7 of 9
        "date clash=- nights=2 prior=1 known=n": 70,  // 4 of 6
        "date clash=- nights=2 prior=1 known=n alone=n": 68,  // 2 of 3
        "date clash=- nights=2 prior=1 known=n alone=y": 68,  // 2 of 3
        "date clash=- nights=2 prior=1 known=y": 89,  // 3 of 3
        "date clash=- nights=2 prior=1 known=y alone=n": 94,  // 3 of 3
        "date clash=- nights=2 prior=2": 82,  // 45 of 55
        "date clash=- nights=2 prior=2 known=n": 86,  // 1 of 1
        "date clash=- nights=2 prior=2 known=n alone=n": 90,  // 1 of 1
        "date clash=- nights=2 prior=2 known=y": 81,  // 44 of 54
        "date clash=- nights=2 prior=2 known=y alone=n": 94,  // 38 of 40
        "date clash=- nights=2 prior=2 known=y alone=y": 50,  // 6 of 14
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
        "date clash=p": 72,  // 13 of 19
        "date clash=p nights=0": 78,  // 8 of 10
        "date clash=p nights=0 prior=1": 87,  // 2 of 2
        "date clash=p nights=0 prior=1 known=n": 92,  // 2 of 2
        "date clash=p nights=0 prior=1 known=n alone=y": 95,  // 2 of 2
        "date clash=p nights=0 prior=2": 76,  // 6 of 8
        "date clash=p nights=0 prior=2 known=y": 75,  // 6 of 8
        "date clash=p nights=0 prior=2 known=y alone=y": 75,  // 6 of 8
        "date clash=p nights=1": 46,  // 2 of 6
        "date clash=p nights=1 prior=1": 48,  // 2 of 4
        "date clash=p nights=1 prior=1 known=n": 49,  // 2 of 4
        "date clash=p nights=1 prior=1 known=n alone=y": 50,  // 2 of 4
        "date clash=p nights=1 prior=2": 28,  // 0 of 2
        "date clash=p nights=1 prior=2 known=y": 17,  // 0 of 2
        "date clash=p nights=1 prior=2 known=y alone=y": 10,  // 0 of 2
        "date clash=p nights=2": 86,  // 3 of 3
        "date clash=p nights=2 prior=2": 93,  // 3 of 3
        "date clash=p nights=2 prior=2 known=y": 97,  // 3 of 3
        "date clash=p nights=2 prior=2 known=y alone=n": 97,  // 1 of 1
        "date clash=p nights=2 prior=2 known=y alone=y": 98,  // 2 of 2
        "songs": 87,  // 1665 of 1906
        "songs odd=0": 92,  // 1658 of 1801
        "songs odd=0 prior=0q": 32,  // 3 of 15
        "songs odd=0 prior=0q alike=n": 40,  // 3 of 7
        "songs odd=0 prior=0q alike=n count=-": 70,  // 3 of 3
        "songs odd=0 prior=0q alike=n count==": 17,  // 0 of 4
        "songs odd=0 prior=0q alike=y": 9,  // 0 of 8
        "songs odd=0 prior=0q alike=y count==": 2,  // 0 of 8
        "songs odd=0 prior=1": 90,  // 958 of 1059
        "songs odd=0 prior=1 alike=n": 94,  // 954 of 1012
        "songs odd=0 prior=1 alike=n count=-": 95,  // 725 of 760
        "songs odd=0 prior=1 alike=n count==": 94,  // 212 of 225
        "songs odd=0 prior=1 alike=n count=x": 66,  // 17 of 27
        "songs odd=0 prior=1 alike=y": 13,  // 4 of 47
        "songs odd=0 prior=1 alike=y count=-": 12,  // 4 of 33
        "songs odd=0 prior=1 alike=y count==": 4,  // 0 of 8
        "songs odd=0 prior=1 alike=y count=x": 4,  // 0 of 6
        "songs odd=0 prior=1q": 99,  // 16 of 16
        "songs odd=0 prior=1q alike=n": 100,  // 11 of 11
        "songs odd=0 prior=1q alike=n count=-": 100,  // 3 of 3
        "songs odd=0 prior=1q alike=n count==": 100,  // 2 of 2
        "songs odd=0 prior=1q alike=n count=x": 100,  // 6 of 6
        "songs odd=0 prior=1q alike=y": 100,  // 5 of 5
        "songs odd=0 prior=1q alike=y count=-": 100,  // 5 of 5
        "songs odd=0 prior=2": 96,  // 677 of 704
        "songs odd=0 prior=2 alike=n": 96,  // 677 of 704
        "songs odd=0 prior=2 alike=n count=-": 99,  // 14 of 14
        "songs odd=0 prior=2 alike=n count==": 96,  // 656 of 683
        "songs odd=0 prior=2 alike=n count=x": 99,  // 7 of 7
        "songs odd=0 prior=2q": 68,  // 4 of 7
        "songs odd=0 prior=2q alike=n": 60,  // 4 of 7
        "songs odd=0 prior=2q alike=n count==": 76,  // 2 of 2
        "songs odd=0 prior=2q alike=n count=x": 48,  // 2 of 5
        "songs odd=1": 18,  // 7 of 50
        "songs odd=1 prior=1": 14,  // 5 of 36
        "songs odd=1 prior=1 alike=n": 16,  // 5 of 30
        "songs odd=1 prior=1 alike=n count=-": 27,  // 5 of 17
        "songs odd=1 prior=1 alike=n count==": 3,  // 0 of 13
        "songs odd=1 prior=1 alike=y": 5,  // 0 of 6
        "songs odd=1 prior=1 alike=y count=-": 3,  // 0 of 2
        "songs odd=1 prior=1 alike=y count==": 3,  // 0 of 2
        "songs odd=1 prior=1 alike=y count=x": 3,  // 0 of 2
        "songs odd=1 prior=2": 15,  // 2 of 14
        "songs odd=1 prior=2 alike=n": 14,  // 2 of 14
        "songs odd=1 prior=2 alike=n count==": 16,  // 2 of 12
        "songs odd=1 prior=2 alike=n count=x": 9,  // 0 of 2
        "songs odd=2": 5,  // 0 of 55
        "songs odd=2 prior=1": 0,  // 0 of 37
        "songs odd=2 prior=1 alike=n": 0,  // 0 of 11
        "songs odd=2 prior=1 alike=n count==": 0,  // 0 of 4
        "songs odd=2 prior=1 alike=n count=x": 0,  // 0 of 7
        "songs odd=2 prior=1 alike=y": 0,  // 0 of 26
        "songs odd=2 prior=1 alike=y count=-": 0,  // 0 of 12
        "songs odd=2 prior=1 alike=y count==": 0,  // 0 of 12
        "songs odd=2 prior=1 alike=y count=x": 0,  // 0 of 2
        "songs odd=2 prior=1q": 3,  // 0 of 2
        "songs odd=2 prior=1q alike=y": 2,  // 0 of 2
        "songs odd=2 prior=1q alike=y count=-": 1,  // 0 of 2
        "songs odd=2 prior=2": 1,  // 0 of 15
        "songs odd=2 prior=2 alike=n": 0,  // 0 of 2
        "songs odd=2 prior=2 alike=n count==": 0,  // 0 of 2
        "songs odd=2 prior=2 alike=y": 0,  // 0 of 13
        "songs odd=2 prior=2 alike=y count==": 0,  // 0 of 2
        "songs odd=2 prior=2 alike=y count=x": 0,  // 0 of 11
        "songs odd=2 prior=2q": 3,  // 0 of 1
        "songs odd=2 prior=2q alike=y": 3,  // 0 of 1
        "songs odd=2 prior=2q alike=y count=x": 2,  // 0 of 1
        "venue": 84,  // 1591 of 1896
        "venue odd=n": 90,  // 1409 of 1564
        "venue odd=n town=k": 94,  // 1349 of 1429
        "venue odd=n town=k known=n": 90,  // 191 of 212
        "venue odd=n town=k known=n nights=0": 92,  // 167 of 182
        "venue odd=n town=k known=n nights=1": 89,  // 24 of 27
        "venue odd=n town=k known=n nights=2": 45,  // 0 of 3
        "venue odd=n town=k known=w": 95,  // 333 of 352
        "venue odd=n town=k known=w nights=0": 94,  // 275 of 292
        "venue odd=n town=k known=w nights=1": 100,  // 45 of 45
        "venue odd=n town=k known=w nights=2": 88,  // 13 of 15
        "venue odd=n town=k known=y": 95,  // 825 of 865
        "venue odd=n town=k known=y nights=0": 97,  // 692 of 712
        "venue odd=n town=k known=y nights=1": 87,  // 102 of 117
        "venue odd=n town=k known=y nights=2": 87,  // 31 of 36
        "venue odd=n town=n": 29,  // 25 of 94
        "venue odd=n town=n known=n": 14,  // 9 of 67
        "venue odd=n town=n known=n nights=0": 18,  // 9 of 48
        "venue odd=n town=n known=n nights=1": 5,  // 0 of 5
        "venue odd=n town=n known=n nights=2": 2,  // 0 of 14
        "venue odd=n town=n known=w": 56,  // 16 of 27
        "venue odd=n town=n known=w nights=0": 61,  // 16 of 26
        "venue odd=n town=n known=w nights=1": 42,  // 0 of 1
        "venue odd=n town=r": 99,  // 29 of 29
        "venue odd=n town=r known=n": 100,  // 4 of 4
        "venue odd=n town=r known=n nights=0": 100,  // 4 of 4
        "venue odd=n town=r known=w": 100,  // 21 of 21
        "venue odd=n town=r known=w nights=0": 100,  // 18 of 18
        "venue odd=n town=r known=w nights=1": 100,  // 3 of 3
        "venue odd=n town=r known=y": 100,  // 4 of 4
        "venue odd=n town=r known=y nights=0": 100,  // 2 of 2
        "venue odd=n town=r known=y nights=1": 100,  // 2 of 2
        "venue odd=n town=u": 58,  // 6 of 12
        "venue odd=n town=u known=n": 57,  // 4 of 7
        "venue odd=n town=u known=n nights=0": 57,  // 4 of 7
        "venue odd=n town=u known=w": 62,  // 2 of 3
        "venue odd=n town=u known=w nights=0": 65,  // 2 of 3
        "venue odd=n town=u known=y": 35,  // 0 of 2
        "venue odd=n town=u known=y nights=0": 21,  // 0 of 2
        "venue odd=x": 35,  // 61 of 180
        "venue odd=x town=k": 52,  // 55 of 104
        "venue odd=x town=k known=n": 43,  // 21 of 50
        "venue odd=x town=k known=n nights=0": 38,  // 14 of 37
        "venue odd=x town=k known=n nights=1": 69,  // 7 of 9
        "venue odd=x town=k known=n nights=2": 18,  // 0 of 4
        "venue odd=x town=k known=w": 62,  // 34 of 54
        "venue odd=x town=k known=w nights=0": 66,  // 26 of 39
        "venue odd=x town=k known=w nights=1": 68,  // 7 of 10
        "venue odd=x town=k known=w nights=2": 36,  // 1 of 5
        "venue odd=x town=n": 6,  // 3 of 68
        "venue odd=x town=n known=n": 4,  // 1 of 26
        "venue odd=x town=n known=n nights=0": 7,  // 1 of 14
        "venue odd=x town=n known=n nights=1": 2,  // 0 of 4
        "venue odd=x town=n known=n nights=2": 1,  // 0 of 8
        "venue odd=x town=n known=w": 5,  // 2 of 42
        "venue odd=x town=n known=w nights=0": 5,  // 2 of 36
        "venue odd=x town=n known=w nights=1": 2,  // 0 of 3
        "venue odd=x town=n known=w nights=2": 2,  // 0 of 3
        "venue odd=x town=r": 45,  // 3 of 6
        "venue odd=x town=r known=n": 34,  // 0 of 1
        "venue odd=x town=r known=n nights=1": 25,  // 0 of 1
        "venue odd=x town=r known=w": 54,  // 3 of 5
        "venue odd=x town=r known=w nights=0": 77,  // 3 of 3
        "venue odd=x town=r known=w nights=1": 33,  // 0 of 2
        "venue odd=x town=u": 21,  // 0 of 2
        "venue odd=x town=u known=n": 12,  // 0 of 2
        "venue odd=x town=u known=n nights=1": 7,  // 0 of 2
        "venue odd=y": 80,  // 121 of 152
        "venue odd=y town=k": 88,  // 105 of 119
        "venue odd=y town=k known=n": 67,  // 23 of 35
        "venue odd=y town=k known=n nights=0": 63,  // 17 of 27
        "venue odd=y town=k known=n nights=1": 88,  // 5 of 5
        "venue odd=y town=k known=n nights=2": 50,  // 1 of 3
        "venue odd=y town=k known=w": 97,  // 82 of 84
        "venue odd=y town=k known=w nights=0": 97,  // 63 of 65
        "venue odd=y town=k known=w nights=1": 100,  // 14 of 14
        "venue odd=y town=k known=w nights=2": 99,  // 5 of 5
        "venue odd=y town=n": 21,  // 2 of 18
        "venue odd=y town=n known=n": 5,  // 0 of 10
        "venue odd=y town=n known=n nights=0": 1,  // 0 of 9
        "venue odd=y town=n known=n nights=1": 4,  // 0 of 1
        "venue odd=y town=n known=w": 24,  // 2 of 8
        "venue odd=y town=n known=w nights=0": 27,  // 2 of 7
        "venue odd=y town=n known=w nights=1": 18,  // 0 of 1
        "venue odd=y town=r": 96,  // 14 of 14
        "venue odd=y town=r known=n": 99,  // 7 of 7
        "venue odd=y town=r known=n nights=0": 100,  // 5 of 5
        "venue odd=y town=r known=n nights=1": 99,  // 2 of 2
        "venue odd=y town=r known=w": 99,  // 7 of 7
        "venue odd=y town=r known=w nights=0": 100,  // 5 of 5
        "venue odd=y town=r known=w nights=1": 99,  // 2 of 2
        "venue odd=y town=u": 60,  // 0 of 1
        "venue odd=y town=u known=n": 45,  // 0 of 1
        "venue odd=y town=u known=n nights=0": 34,  // 0 of 1
    ]
}
