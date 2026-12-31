// Made-up folders by made-up bands, so the shelf has something to sort before you add your own.
window.SAMPLES = (() => {
  const out = [], song = (path, seconds, extra) => out.push({ path, seconds, ...extra });
  const len = i => 214 + (i * 97) % 380;
  const a = 'lt1994-10-22.sbd.renner.shnf';
  for (let d = 1; d <= 2; d++) for (let t = 1; t <= 5; t++) song(`Tapes/${a}/lt94-10-22d${d}t0${t}.flac`, len(d * 5 + t), { hash: d * 10 + t });
  out.push({ path: `Tapes/${a}/lt94-10-22.txt`, text: `The Lantern Thieves
October 22, 1994
Orpheum Theatre
Boston, MA

Source: SBD > DAT > CDR > FLAC
Transferred by R. Renner

Set 1:
d1t01 Harbor Lights >
d1t02 Copper Kettle
d1t03 Slow Freight
d1t04 Marigold ->
d1t05 Ninety Miles

Set 2:
d2t01 Tumbledown
d2t02 Paper Moon Waltz >
d2t03 Drums >
d2t04 Tumbledown
Encore:
d2t05 Goodnight, Ohio *

* with Ellen Pruitt on fiddle
` });
  ['Harbor Lights', 'Copper Kettle', 'Slow Freight', 'Marigold', 'Ninety Miles', 'Tumbledown', 'Paper Moon Waltz', 'Drums', 'Tumbledown', 'Goodnight, Ohio']
    .forEach((s, i) => song(`Old iTunes/Lantern Thieves 10-22-94/${String(i + 1).padStart(2, '0')} ${s}.mp3`, len((i < 5 ? 5 : 10) + i % 5 + 1), {}));
  const b = 'Cold Harbor Revue - 2006-07-15 - Pine Knob Music Theatre, Clarkston, MI [FLAC]';
  ['Intro', 'Sawmill Road', 'The Long Way Down', 'Bell Jar', 'Sawmill Road Reprise', 'Kerosene'].forEach((s, i) => song(`${b}/0${i + 1} - ${s}.flac`, len(i + 30), { hash: 300 + i }));
  const c = 'New Folder (3)/MM 5-6-99';
  for (let t = 1; t <= 7; t++) song(`${c}/Track 0${t}.flac`, len(t + 50), { hash: 500 + t });
  out.push({ path: `${c}/info.txt`, text: 'Midnight Mercury 5-6-99\r\n\r\nsounds great after the first song, some chatter\r\n\r\n1. Glass Elevator\r\n2. Undertow\r\n3. Undertow Jam\r\n4. Red Letter Day\r\n5. Static\r\n6. Winterbourne\r\n7. Glass Elevator (reprise)\r\n' });
  ['A Room Upstairs', 'Telegraph', 'Wren'].forEach((s, i) => song(`Studio/Hollis Vane/A Room Upstairs/0${i + 1} ${s}.flac`, len(i + 70), { hash: 700 + i, album: 'A Room Upstairs' }));
  return out;
})();
