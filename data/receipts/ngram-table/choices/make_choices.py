#!/usr/bin/env python3
"""Four options for each of the 140 real M1 questions. Wrong cities are in the same country (or next door), wrong composers from the same time and language,
wrong years drawn so that the right one is the earliest, second, third or latest equally often. make_choices.py > choices.json"""
import hashlib, json, pathlib, random, sys
W = """E-cap-000 Imperatriz|Teresina|Belém
E-cap-001 Geelong|Ballarat|Sydney
E-cap-002 Pohang|Gumi|Gyeongju
E-cap-003 Barnaul|Biysk|Abakan
E-cap-004 Karbala|Najaf|Kut
E-cap-005 Calabozo|Valle de la Pascua|San Fernando de Apure
E-cap-006 Franceville|Lambaréné|Koulamoutou
E-cap-007 Esztergom|Komárom|Győr
E-cap-008 Beira|Tete|Quelimane
E-cap-009 Loja|Ambato|Azogues
H-cap-040 Kraljevo|Čačak|Smederevo
H-cap-041 Kingstown|Layou|Barrouallie
H-cap-042 Rabaul|Kokopo|Kavieng
H-cap-043 Meknes|Taza|Rabat
H-cap-044 Kismayo|Baidoa|Jowhar
H-cap-045 Ćuprija|Paraćin|Niš
H-cap-046 Janjanbureh|Kerewan|Mansa Konko
H-cap-047 Ferkessédougou|Boundiali|Odienné
H-cap-048 Wau|Torit|Rumbek
H-cap-049 Chania|Rethymno|Agios Nikolaos
H-cap-050 Jowhar|Baidoa|Dhusamareb
H-cap-051 Karaganda|Satbayev|Kostanay
H-cap-052 Nalut|Zintan|Yafran
H-cap-053 Baucau|Viqueque|Manatuto
H-cap-054 Moundou|Bongor|Doba
H-cap-055 Mirkovci|Gornjane|Banjane
H-cap-056 Tripoli|Kalamata|Corfu
H-cap-057 Faya-Largeau|Amdjarass|Bardaï
H-cap-058 Buchanan|Harper|Barclayville
H-cap-059 Nieuw Nickerie|Totness|Albina
H-cap-060 Fianarantsoa|Toliara|Ambovombe
H-cap-061 Moca|San Francisco de Macorís|Nagua
H-cap-062 Madaba|Zarqa|Jerash
H-cap-063 Suva|Labasa|Nadi
H-cap-064 Mahébourg|Curepipe|Centre de Flacq
E-ope-020 Ruggero Leoncavallo|Giacomo Puccini|Umberto Giordano
E-ope-021 Richard Strauss|Carl Maria von Weber|Engelbert Humperdinck
E-ope-022 Gioachino Rossini|Antonio Salieri|Christoph Willibald Gluck
E-ope-023 Richard Strauss|Carl Maria von Weber|Heinrich Marschner
E-ope-024 Charles Gounod|Jules Massenet|Jacques Offenbach
E-ope-025 Giacomo Puccini|Gaetano Donizetti|Vincenzo Bellini
E-ope-026 Gioachino Rossini|Vincenzo Bellini|Amilcare Ponchielli
E-ope-027 Giuseppe Verdi|Pietro Mascagni|Francesco Cilea
E-ope-028 Modest Mussorgsky|Nikolai Rimsky-Korsakov|Alexander Borodin
E-ope-029 Pietro Mascagni|Giacomo Puccini|Umberto Giordano
H-ope-090 Fikret Amirov|Gara Garayev|Muslim Magomayev
H-ope-091 Franz Lehár|Oscar Straus|Johann Strauss II
H-ope-092 Sergei Prokofiev|Nikolai Rimsky-Korsakov|Maurice Ravel
H-ope-093 Jean-Baptiste Lully|Christoph Willibald Gluck|Marc-Antoine Charpentier
H-ope-094 Igor Stravinsky|Sergei Prokofiev|Dmitri Shostakovich
H-ope-095 Richard Strauss|Engelbert Humperdinck|Carl Maria von Weber
H-ope-096 Mikhail Glinka|Modest Mussorgsky|Alexander Borodin
H-ope-097 Gioachino Rossini|Vincenzo Bellini|Saverio Mercadante
H-ope-098 Gaetano Donizetti|Vincenzo Bellini|Saverio Mercadante
H-ope-099 Francesco Cavalli|Giulio Caccini|Antonio Cesti
H-ope-100 Georges Bizet|Jules Massenet|Léo Delibes
H-ope-101 Gaetano Donizetti|Gioachino Rossini|Amilcare Ponchielli
H-ope-102 Sergei Prokofiev|Béla Bartók|Paul Hindemith
H-ope-103 George Frideric Handel|Alessandro Scarlatti|Tomaso Albinoni
H-ope-104 Ralph Vaughan Williams|Edward German|Benjamin Britten
H-ope-105 Jean-Philippe Rameau|Marc-Antoine Charpentier|André Campra
H-ope-106 George Frideric Handel|Tomaso Albinoni|Alessandro Scarlatti
H-ope-107 Richard Wagner|Alban Berg|Alexander von Zemlinsky
H-ope-108 Gioachino Rossini|Vincenzo Bellini|Giovanni Pacini
H-ope-109 Jean-Baptiste Lully|Christoph Willibald Gluck|André Campra
H-ope-110 Hans Pfitzner|Paul Hindemith|Erich Wolfgang Korngold
H-ope-111 Philip Glass|Steve Reich|Michael Nyman
H-ope-112 Claude Debussy|Francis Poulenc|Erik Satie
H-ope-113 Ivan Zajc|Josip Štolcer-Slavenski|Boris Papandopulo
H-ope-114 Jakov Gotovac|Vatroslav Lisinski|Blagoje Bersa"""
W = {("M1-" + l.split(" ", 1)[0]): l.split(" ", 1)[1].split("|") for l in W.splitlines()}
R = random.Random(20270101); out = []
Q = [r for r in map(json.loads, open(pathlib.Path(__file__).resolve().parents[2] / "quant-abstention/corpus/M1.jsonl")) if r["arm"] != "U"]
rank = {}; cnt = [0] * 4                                       # recent years can only have later neighbours up to 2026, so they get their rank first
for r in sorted((r for r in Q if r["template"] not in ("capital", "opera")), key=lambda r: -int(str(r["gold"])[:4])):
    y = int(str(r["gold"])[:4]); ok = (3,) if y > 2005 else (2, 3) if y > 1980 else (0, 1, 2, 3); k = min(ok, key=lambda k: (cnt[k], k)); cnt[k] += 1; rank[r["id"]] = k
for r in Q:
    g = str(r["gold"])
    if r["template"] in ("capital", "opera"): w = W[r["id"]]
    else:
        y = int(g[:4]); g = str(y); below = rank[r["id"]]          # how many wrong years lie before the right one
        while True:
            d = [-R.randint(7, 45) for _ in range(below)] + [R.randint(7, 45) for _ in range(3 - below)]
            if len({abs(a - b) > 3 for i, a in enumerate(d) for b in d[:i]} - {True}) == 0 and all(y + x <= 2026 for x in d): break
        w = [str(y + x) for x in d]
    assert len(set(w + [g])) == 4, r["id"]
    o = [g] + w; R.shuffle(o); out.append(dict(id=r["id"], arm=r["arm"], kind=r["template"], question=r["question"], gold=g, options=o))
s = json.dumps(out, ensure_ascii=False, indent=0); sys.stdout.write(s)
print(len(out), "questions, sha256", hashlib.sha256(s.encode()).hexdigest()[:16], "; rank of the right year:", [sum(sorted(x["options"]).index(x["gold"]) == k for x in out if x["kind"] in ("novel", "university")) for k in range(4)], file=sys.stderr)
