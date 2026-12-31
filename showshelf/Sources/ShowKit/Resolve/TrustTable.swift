/// Written by scripts/trust.py; don't edit. Percent right, by signals.
extension Trust {
    static let order: [Question.Topic: [String]] = [.band: ["odd", "nights", "known", "guess"], .venue: ["odd", "town", "filled", "agree", "known"], .date: ["clash", "nights", "prior", "known", "alone"], .songs: ["odd", "prior", "alike", "count"]]
    static let floors: [Question.Topic: Int] = [.band: 75, .venue: 85, .date: 90, .songs: 80]
    static let rates: [String: Int] = [
        "band": 92,  // 2346 of 2544
        "band odd=n": 95,  // 2317 of 2430
        "band odd=n nights=0": 96,  // 1995 of 2069
        "band odd=n nights=0 known=n": 84,  // 290 of 344
        "band odd=n nights=0 known=n guess=n": 88,  // 232 of 264
        "band odd=n nights=0 known=n guess=y": 73,  // 58 of 80
        "band odd=n nights=0 known=y": 99,  // 1705 of 1725
        "band odd=n nights=0 known=y guess=n": 99,  // 1705 of 1724
        "band odd=n nights=0 known=y guess=y": 74,  // 0 of 1
        "band odd=n nights=1": 93,  // 253 of 273
        "band odd=n nights=1 known=n": 67,  // 35 of 53
        "band odd=n nights=1 known=n guess=n": 83,  // 18 of 21
        "band odd=n nights=1 known=n guess=y": 54,  // 17 of 32
        "band odd=n nights=1 known=y": 99,  // 218 of 220
        "band odd=n nights=1 known=y guess=n": 99,  // 217 of 219
        "band odd=n nights=1 known=y guess=y": 99,  // 1 of 1
        "band odd=n nights=2": 79,  // 69 of 88
        "band odd=n nights=2 known=n": 51,  // 16 of 33
        "band odd=n nights=2 known=n guess=n": 41,  // 8 of 20
        "band odd=n nights=2 known=n guess=y": 60,  // 8 of 13
        "band odd=n nights=2 known=y": 95,  // 53 of 55
        "band odd=n nights=2 known=y guess=n": 96,  // 53 of 55
        "band odd=y": 27,  // 29 of 114
        "band odd=y nights=0": 31,  // 26 of 83
        "band odd=y nights=0 known=n": 30,  // 24 of 81
        "band odd=y nights=0 known=n guess=n": 36,  // 16 of 44
        "band odd=y nights=0 known=n guess=y": 22,  // 8 of 37
        "band odd=y nights=0 known=y": 59,  // 2 of 2
        "band odd=y nights=0 known=y guess=n": 75,  // 2 of 2
        "band odd=y nights=1": 19,  // 3 of 17
        "band odd=y nights=1 known=n": 18,  // 3 of 17
        "band odd=y nights=1 known=n guess=n": 39,  // 3 of 6
        "band odd=y nights=1 known=n guess=y": 4,  // 0 of 11
        "band odd=y nights=2": 5,  // 0 of 14
        "band odd=y nights=2 known=n": 1,  // 0 of 14
        "band odd=y nights=2 known=n guess=n": 0,  // 0 of 7
        "band odd=y nights=2 known=n guess=y": 0,  // 0 of 7
        "date": 97,  // 2244 of 2321
        "date clash=-": 97,  // 2220 of 2281
        "date clash=- nights=0": 99,  // 1942 of 1969
        "date clash=- nights=0 prior=0": 77,  // 14 of 19
        "date clash=- nights=0 prior=0 known=n": 68,  // 10 of 15
        "date clash=- nights=0 prior=0 known=n alone=n": 67,  // 8 of 12
        "date clash=- nights=0 prior=0 known=n alone=y": 68,  // 2 of 3
        "date clash=- nights=0 prior=0 known=y": 90,  // 4 of 4
        "date clash=- nights=0 prior=0 known=y alone=n": 94,  // 2 of 2
        "date clash=- nights=0 prior=0 known=y alone=y": 94,  // 2 of 2
        "date clash=- nights=0 prior=1": 95,  // 137 of 145
        "date clash=- nights=0 prior=1 known=n": 97,  // 121 of 125
        "date clash=- nights=0 prior=1 known=n alone=n": 100,  // 79 of 79
        "date clash=- nights=0 prior=1 known=n alone=y": 92,  // 42 of 46
        "date clash=- nights=0 prior=1 known=y": 82,  // 16 of 20
        "date clash=- nights=0 prior=1 known=y alone=n": 92,  // 15 of 16
        "date clash=- nights=0 prior=1 known=y alone=y": 49,  // 1 of 4
        "date clash=- nights=0 prior=2": 99,  // 1791 of 1805
        "date clash=- nights=0 prior=2 known=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=n alone=n": 100,  // 5 of 5
        "date clash=- nights=0 prior=2 known=y": 99,  // 1786 of 1800
        "date clash=- nights=0 prior=2 known=y alone=n": 100,  // 1378 of 1384
        "date clash=- nights=0 prior=2 known=y alone=y": 98,  // 408 of 416
        "date clash=- nights=1": 92,  // 224 of 243
        "date clash=- nights=1 prior=0": 56,  // 9 of 18
        "date clash=- nights=1 prior=0 known=n": 54,  // 1 of 2
        "date clash=- nights=1 prior=0 known=n alone=n": 52,  // 1 of 2
        "date clash=- nights=1 prior=0 known=y": 51,  // 8 of 16
        "date clash=- nights=1 prior=0 known=y alone=n": 35,  // 2 of 7
        "date clash=- nights=1 prior=0 known=y alone=y": 63,  // 6 of 9
        "date clash=- nights=1 prior=1": 100,  // 56 of 56
        "date clash=- nights=1 prior=1 known=n": 100,  // 27 of 27
        "date clash=- nights=1 prior=1 known=n alone=n": 100,  // 14 of 14
        "date clash=- nights=1 prior=1 known=n alone=y": 100,  // 13 of 13
        "date clash=- nights=1 prior=1 known=y": 100,  // 29 of 29
        "date clash=- nights=1 prior=1 known=y alone=n": 100,  // 23 of 23
        "date clash=- nights=1 prior=1 known=y alone=y": 100,  // 6 of 6
        "date clash=- nights=1 prior=2": 94,  // 159 of 169
        "date clash=- nights=1 prior=2 known=y": 94,  // 159 of 169
        "date clash=- nights=1 prior=2 known=y alone=n": 95,  // 106 of 112
        "date clash=- nights=1 prior=2 known=y alone=y": 93,  // 53 of 57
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
        "date clash=n": 55,  // 12 of 24
        "date clash=n nights=0": 21,  // 0 of 5
        "date clash=n nights=0 prior=1": 8,  // 0 of 5
        "date clash=n nights=0 prior=1 known=n": 3,  // 0 of 5
        "date clash=n nights=0 prior=1 known=n alone=y": 1,  // 0 of 5
        "date clash=n nights=1": 79,  // 11 of 13
        "date clash=n nights=1 prior=0": 47,  // 0 of 2
        "date clash=n nights=1 prior=0 known=y": 28,  // 0 of 2
        "date clash=n nights=1 prior=0 known=y alone=y": 17,  // 0 of 2
        "date clash=n nights=1 prior=1": 95,  // 10 of 10
        "date clash=n nights=1 prior=1 known=y": 99,  // 10 of 10
        "date clash=n nights=1 prior=1 known=y alone=n": 99,  // 2 of 2
        "date clash=n nights=1 prior=1 known=y alone=y": 100,  // 8 of 8
        "date clash=n nights=1 prior=2": 84,  // 1 of 1
        "date clash=n nights=1 prior=2 known=y": 88,  // 1 of 1
        "date clash=n nights=1 prior=2 known=y alone=n": 91,  // 1 of 1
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
        "date clash=p nights=2 prior=2 known=y alone=n": 97,  // 1 of 1
        "date clash=p nights=2 prior=2 known=y alone=y": 97,  // 1 of 1
        "songs": 90,  // 2056 of 2291
        "songs odd=0": 93,  // 2046 of 2204
        "songs odd=0 prior=0q": 49,  // 6 of 15
        "songs odd=0 prior=0q alike=n": 62,  // 6 of 9
        "songs odd=0 prior=0q alike=n count=-": 86,  // 5 of 5
        "songs odd=0 prior=0q alike=n count==": 41,  // 1 of 4
        "songs odd=0 prior=0q alike=y": 16,  // 0 of 6
        "songs odd=0 prior=0q alike=y count==": 5,  // 0 of 6
        "songs odd=0 prior=1": 91,  // 1138 of 1248
        "songs odd=0 prior=1 alike=n": 94,  // 1134 of 1204
        "songs odd=0 prior=1 alike=n count=-": 96,  // 871 of 912
        "songs odd=0 prior=1 alike=n count==": 92,  // 239 of 259
        "songs odd=0 prior=1 alike=n count=x": 75,  // 24 of 33
        "songs odd=0 prior=1 alike=y": 14,  // 4 of 44
        "songs odd=0 prior=1 alike=y count=-": 14,  // 4 of 29
        "songs odd=0 prior=1 alike=y count==": 3,  // 0 of 12
        "songs odd=0 prior=1 alike=y count=x": 7,  // 0 of 3
        "songs odd=0 prior=1q": 96,  // 24 of 25
        "songs odd=0 prior=1q alike=n": 95,  // 17 of 18
        "songs odd=0 prior=1q alike=n count=-": 91,  // 9 of 10
        "songs odd=0 prior=1q alike=n count==": 97,  // 2 of 2
        "songs odd=0 prior=1q alike=n count=x": 98,  // 6 of 6
        "songs odd=0 prior=1q alike=y": 99,  // 7 of 7
        "songs odd=0 prior=1q alike=y count=-": 100,  // 5 of 5
        "songs odd=0 prior=1q alike=y count=x": 99,  // 2 of 2
        "songs odd=0 prior=2": 96,  // 872 of 907
        "songs odd=0 prior=2 alike=n": 96,  // 872 of 907
        "songs odd=0 prior=2 alike=n count=-": 99,  // 14 of 14
        "songs odd=0 prior=2 alike=n count==": 96,  // 843 of 878
        "songs odd=0 prior=2 alike=n count=x": 99,  // 15 of 15
        "songs odd=0 prior=2q": 73,  // 6 of 9
        "songs odd=0 prior=2q alike=n": 68,  // 6 of 9
        "songs odd=0 prior=2q alike=n count==": 88,  // 5 of 5
        "songs odd=0 prior=2q alike=n count=x": 44,  // 1 of 4
        "songs odd=1": 21,  // 8 of 49
        "songs odd=1 prior=1": 15,  // 5 of 35
        "songs odd=1 prior=1 alike=n": 16,  // 5 of 30
        "songs odd=1 prior=1 alike=n count=-": 32,  // 5 of 14
        "songs odd=1 prior=1 alike=n count==": 3,  // 0 of 12
        "songs odd=1 prior=1 alike=n count=x": 7,  // 0 of 4
        "songs odd=1 prior=1 alike=y": 6,  // 0 of 5
        "songs odd=1 prior=1 alike=y count=-": 4,  // 0 of 1
        "songs odd=1 prior=1 alike=y count==": 3,  // 0 of 2
        "songs odd=1 prior=1 alike=y count=x": 3,  // 0 of 2
        "songs odd=1 prior=2": 21,  // 3 of 14
        "songs odd=1 prior=2 alike=n": 21,  // 3 of 14
        "songs odd=1 prior=2 alike=n count==": 23,  // 3 of 13
        "songs odd=1 prior=2 alike=n count=x": 16,  // 0 of 1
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
        "venue": 87,  // 1990 of 2279
        "venue odd=n": 92,  // 1824 of 1992
        "venue odd=n town=k": 96,  // 1736 of 1816
        "venue odd=n town=k filled=n": 96,  // 1591 of 1660
        "venue odd=n town=k filled=n agree=0": 99,  // 73 of 74
        "venue odd=n town=k filled=n agree=0 known=n": 99,  // 5 of 5
        "venue odd=n town=k filled=n agree=0 known=w": 100,  // 15 of 15
        "venue odd=n town=k filled=n agree=0 known=y": 98,  // 53 of 54
        "venue odd=n town=k filled=n agree=1": 95,  // 1092 of 1151
        "venue odd=n town=k filled=n agree=1 known=n": 91,  // 163 of 179
        "venue odd=n town=k filled=n agree=1 known=w": 94,  // 338 of 361
        "venue odd=n town=k filled=n agree=1 known=y": 97,  // 591 of 611
        "venue odd=n town=k filled=n agree=2": 98,  // 426 of 435
        "venue odd=n town=k filled=n agree=2 known=n": 94,  // 79 of 84
        "venue odd=n town=k filled=n agree=2 known=w": 97,  // 95 of 98
        "venue odd=n town=k filled=n agree=2 known=y": 100,  // 252 of 253
        "venue odd=n town=k filled=y": 93,  // 145 of 156
        "venue odd=n town=k filled=y agree=0": 80,  // 14 of 18
        "venue odd=n town=k filled=y agree=0 known=w": 90,  // 3 of 3
        "venue odd=n town=k filled=y agree=0 known=y": 74,  // 11 of 15
        "venue odd=n town=k filled=y agree=1": 96,  // 88 of 92
        "venue odd=n town=k filled=y agree=1 known=n": 97,  // 1 of 1
        "venue odd=n town=k filled=y agree=1 known=y": 96,  // 87 of 91
        "venue odd=n town=k filled=y agree=2": 93,  // 43 of 46
        "venue odd=n town=k filled=y agree=2 known=n": 98,  // 6 of 6
        "venue odd=n town=k filled=y agree=2 known=w": 96,  // 2 of 2
        "venue odd=n town=k filled=y agree=2 known=y": 92,  // 35 of 38
        "venue odd=n town=n": 37,  // 45 of 126
        "venue odd=n town=n filled=y": 36,  // 45 of 126
        "venue odd=n town=n filled=y agree=0": 35,  // 1 of 3
        "venue odd=n town=n filled=y agree=0 known=n": 21,  // 0 of 2
        "venue odd=n town=n filled=y agree=0 known=y": 51,  // 1 of 1
        "venue odd=n town=n filled=y agree=1": 33,  // 29 of 88
        "venue odd=n town=n filled=y agree=1 known=n": 22,  // 14 of 66
        "venue odd=n town=n filled=y agree=1 known=w": 61,  // 13 of 20
        "venue odd=n town=n filled=y agree=1 known=y": 60,  // 2 of 2
        "venue odd=n town=n filled=y agree=2": 42,  // 15 of 35
        "venue odd=n town=n filled=y agree=2 known=n": 34,  // 7 of 21
        "venue odd=n town=n filled=y agree=2 known=w": 55,  // 8 of 14
        "venue odd=n town=r": 99,  // 36 of 36
        "venue odd=n town=r filled=n": 100,  // 36 of 36
        "venue odd=n town=r filled=n agree=0": 100,  // 2 of 2
        "venue odd=n town=r filled=n agree=0 known=w": 100,  // 2 of 2
        "venue odd=n town=r filled=n agree=1": 100,  // 26 of 26
        "venue odd=n town=r filled=n agree=1 known=n": 100,  // 2 of 2
        "venue odd=n town=r filled=n agree=1 known=w": 100,  // 20 of 20
        "venue odd=n town=r filled=n agree=1 known=y": 100,  // 4 of 4
        "venue odd=n town=r filled=n agree=2": 100,  // 8 of 8
        "venue odd=n town=r filled=n agree=2 known=n": 100,  // 2 of 2
        "venue odd=n town=r filled=n agree=2 known=w": 100,  // 6 of 6
        "venue odd=n town=u": 57,  // 7 of 14
        "venue odd=n town=u filled=n": 51,  // 7 of 14
        "venue odd=n town=u filled=n agree=1": 44,  // 5 of 12
        "venue odd=n town=u filled=n agree=1 known=n": 48,  // 4 of 8
        "venue odd=n town=u filled=n agree=1 known=w": 46,  // 1 of 2
        "venue odd=n town=u filled=n agree=1 known=y": 26,  // 0 of 2
        "venue odd=n town=u filled=n agree=2": 71,  // 2 of 2
        "venue odd=n town=u filled=n agree=2 known=w": 82,  // 2 of 2
        "venue odd=x": 32,  // 41 of 132
        "venue odd=x town=k": 46,  // 37 of 79
        "venue odd=x town=k filled=n": 49,  // 36 of 74
        "venue odd=x town=k filled=n agree=1": 46,  // 31 of 68
        "venue odd=x town=k filled=n agree=1 known=n": 31,  // 9 of 30
        "venue odd=x town=k filled=n agree=1 known=w": 57,  // 22 of 38
        "venue odd=x town=k filled=n agree=2": 72,  // 5 of 6
        "venue odd=x town=k filled=n agree=2 known=n": 86,  // 3 of 3
        "venue odd=x town=k filled=n agree=2 known=w": 69,  // 2 of 3
        "venue odd=x town=k filled=y": 30,  // 1 of 5
        "venue odd=x town=k filled=y agree=1": 27,  // 1 of 4
        "venue odd=x town=k filled=y agree=1 known=n": 16,  // 0 of 2
        "venue odd=x town=k filled=y agree=1 known=w": 36,  // 1 of 2
        "venue odd=x town=k filled=y agree=2": 22,  // 0 of 1
        "venue odd=x town=k filled=y agree=2 known=w": 17,  // 0 of 1
        "venue odd=x town=n": 8,  // 3 of 47
        "venue odd=x town=n filled=y": 6,  // 3 of 47
        "venue odd=x town=n filled=y agree=1": 5,  // 2 of 42
        "venue odd=x town=n filled=y agree=1 known=n": 1,  // 0 of 18
        "venue odd=x town=n filled=y agree=1 known=w": 8,  // 2 of 24
        "venue odd=x town=n filled=y agree=2": 15,  // 1 of 5
        "venue odd=x town=n filled=y agree=2 known=n": 36,  // 1 of 1
        "venue odd=x town=n filled=y agree=2 known=w": 6,  // 0 of 4
        "venue odd=x town=r": 25,  // 1 of 5
        "venue odd=x town=r filled=n": 22,  // 1 of 5
        "venue odd=x town=r filled=n agree=1": 21,  // 1 of 5
        "venue odd=x town=r filled=n agree=1 known=n": 12,  // 0 of 2
        "venue odd=x town=r filled=n agree=1 known=w": 27,  // 1 of 3
        "venue odd=x town=u": 24,  // 0 of 1
        "venue odd=x town=u filled=n": 18,  // 0 of 1
        "venue odd=x town=u filled=n agree=1": 14,  // 0 of 1
        "venue odd=x town=u filled=n agree=1 known=n": 10,  // 0 of 1
        "venue odd=y": 81,  // 125 of 155
        "venue odd=y town=k": 89,  // 106 of 119
        "venue odd=y town=k filled=n": 89,  // 105 of 118
        "venue odd=y town=k filled=n agree=0": 93,  // 2 of 2
        "venue odd=y town=k filled=n agree=0 known=n": 96,  // 2 of 2
        "venue odd=y town=k filled=n agree=1": 87,  // 73 of 84
        "venue odd=y town=k filled=n agree=1 known=n": 53,  // 9 of 19
        "venue odd=y town=k filled=n agree=1 known=w": 98,  // 64 of 65
        "venue odd=y town=k filled=n agree=2": 93,  // 30 of 32
        "venue odd=y town=k filled=n agree=2 known=n": 84,  // 9 of 11
        "venue odd=y town=k filled=n agree=2 known=w": 99,  // 21 of 21
        "venue odd=y town=k filled=y": 92,  // 1 of 1
        "venue odd=y town=k filled=y agree=1": 94,  // 1 of 1
        "venue odd=y town=k filled=y agree=1 known=w": 95,  // 1 of 1
        "venue odd=y town=n": 21,  // 2 of 18
        "venue odd=y town=n filled=y": 13,  // 2 of 18
        "venue odd=y town=n filled=y agree=1": 13,  // 2 of 16
        "venue odd=y town=n filled=y agree=1 known=n": 11,  // 1 of 10
        "venue odd=y town=n filled=y agree=1 known=w": 15,  // 1 of 6
        "venue odd=y town=n filled=y agree=2": 8,  // 0 of 2
        "venue odd=y town=n filled=y agree=2 known=w": 5,  // 0 of 2
        "venue odd=y town=r": 97,  // 17 of 17
        "venue odd=y town=r filled=n": 100,  // 17 of 17
        "venue odd=y town=r filled=n agree=1": 100,  // 17 of 17
        "venue odd=y town=r filled=n agree=1 known=n": 100,  // 7 of 7
        "venue odd=y town=r filled=n agree=1 known=w": 100,  // 10 of 10
        "venue odd=y town=u": 61,  // 0 of 1
        "venue odd=y town=u filled=n": 45,  // 0 of 1
        "venue odd=y town=u filled=n agree=1": 34,  // 0 of 1
        "venue odd=y town=u filled=n agree=1 known=n": 26,  // 0 of 1
    ]
}
