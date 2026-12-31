# The final check

This finds out whether the app keeps its promise: **at least 95% of shows sorted completely right (band, date, venue,
songs, order, second copies) without help, and no confident wrong answers.** You run it on folders the builders have
never seen. It never changes your recordings and never goes online.

## 1. Gather the folders
- Put copies of **at least 100 shows** in one folder, for example `Hidden` on your Desktop. More is better:

  | Shows | To be fairly sure the true figure is 95% or more, you need |
  |---|---|
  | 100 | 99 right |
  | 200 | 196 right |
  | 300 | 292 right |

  With 100 shows, 95 right meets the goal on paper, but the true figure could be as low as about 90%.
- Take them as they come, from many bands, years and people. Don't tidy names or leave out messy ones. Include a few
  second copies, two people's recordings of one night, and a studio album or two.
- Don't use anything a builder has seen or that you have described to one.

## 2. Freeze the build
Ask the builders for the **commit id** (40 letters and numbers) of the build to be judged. Write it down with the date.
On the Mac, with Xcode installed, open Terminal, go to the project folder with `cd`, and type:

    git fetch
    git checkout <commit id>
    git status --short
    cd showshelf
    swift build -c release --product showsort

`git status --short` should print nothing. Any later change to the app is a new build and needs a new check.

## 3. Write the answers
    .build/release/showsort answers ~/Desktop/Hidden -o ~/Desktop/answers.csv

Open `answers.csv` in Numbers or Excel. The command prints how to fill it in. In short:
- one row per recording, with its song; band, date, venue, city and state once per show, on its first row;
- write only what a careful stranger could learn from the folder, and `unknown` for the rest;
- write `none` in the Show column for anything that isn't a concert. Never delete a row.

Do this **before** looking at what the app says, and don't change an answer afterward because the app disagreed, unless
your answer was plainly a mistake. Keep a note of each such change. Save or export as CSV (in Excel, "CSV UTF-8").

## 4. Run it
    .build/release/showsort score ~/Desktop/Hidden ~/Desktop/answers.csv

**NO SCORE** means the sheet has a gap or a slip. It gives row numbers to fix. Nothing is skipped quietly.

## 5. Read the result
- **95% right without help: REACHED / NOT REACHED** is the promise. Only "Right without help" counts toward it.
- **Confident wrong answers** should be 0. Each is a show where the app stated something false as fact.
- **Rightly said it didn't know**: the folder doesn't say, and the app admitted it. Honest, but not sorted without help,
  so it doesn't count toward the 95%.
- **Asked for help**: the app wasn't sure and said so.
- **Left out as not concerts** and **not checked** lines show how much the test did not cover. Both should be small.

The check can't tell whether your answers are right, whether the app plays well, or whether your folders are like other
people's. Play five or ten shows yourself as well.

## 6. What you may tell the builders
- **Yes:** the printed result, and general kinds of trouble ("venues are the weak spot", "two shows in one folder").
- **No:** band, song, venue, file or folder names, dates, the answer sheet, screenshots, or what `showsort scan` prints.

If they fix things and you check again with the same folders, the result slowly stops meaning much. Use fresh folders for
the check that decides.
