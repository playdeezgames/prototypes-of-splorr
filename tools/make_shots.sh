#!/usr/bin/env bash
# Builds and remakes assets/screenshots/ (headless Chrome, scripted key presses).
set -euo pipefail
cd "$(dirname "$0")/.."
# SHOTS_WEB=docs takes the pictures from a build that is already there (55 onwards) and skips the rebuild.
[ -n "${SHOTS_WEB:-}" ] || tools/build.sh >/dev/null
python3 tools/make_shots.py "$@"
# End Zone in real time over the DevTools protocol (needs node): coin toss, kick, three plays.
if [ $# -eq 0 ] || [[ " $* " == *" 13-end-zone "* ]]; then
  python3 -m http.server 8790 -d build/web >/dev/null 2>&1 & srv=$!
  trap 'kill $srv' EXIT
  sleep 1
  node tools/rt_shot.mjs http://127.0.0.1:8790/end-zone/index.html 1024 640 assets/screenshots/13-end-zone.png 2500 \
    '[[0,"2"],[1200," "],[2400,"D"],[4400," "],[5600,"A"],[7600," "],[8800,"C"],[10800," "],[12000,"F"],[14000," "],[15200,"B"]]'
fi
# 'Round the Horn three weeks out, a Ten Pin Bowling ball just rolled and a Kiddy Slot spin, in real time.
if [ $# -eq 0 ] || [[ " $* " == *" 22-round-the-horn "* ]] || [[ " $* " == *" 23-ten-pin-bowling "* ]] || [[ " $* " == *" 24-kiddy-slot "* ]]; then
  python3 -m http.server 8791 -d build/web >/dev/null 2>&1 & srv2=$!
  trap 'kill $srv2' EXIT
  sleep 1
  node tools/rt_shot.mjs http://127.0.0.1:8791/round-the-horn/index.html 768 480 assets/screenshots/22-round-the-horn.png 1800 \
    '[[0,"Enter"],[800,"Enter"],[2300,"Enter"],[3800,"Enter"],[5300,"Enter"],[6800,"Enter"],[8300,"Enter"],[9800,"Enter"],[11300,"Enter"],[12800,"Enter"],[14300,"Enter"]]'
  node tools/rt_shot.mjs http://127.0.0.1:8791/ten-pin-bowling/index.html 768 480 assets/screenshots/23-ten-pin-bowling.png 2300 \
    '[[0,"Enter"],[1700,"ArrowUp"]]'
  node tools/rt_shot.mjs http://127.0.0.1:8791/kiddy-slot/index.html 768 480 assets/screenshots/24-kiddy-slot.png 2600 '[[0,"Enter"]]'
fi
# February and March 1979 in real time: a Prize Board pair turned up, an Elements Quiz question, a Dive Bomb
# pass, Jig Saw tries, a Tarot reading and the Fog Index editor with a sample in it.
if [ $# -eq 0 ] || [[ " $* " == *" 26-31 "* ]]; then
  python3 -m http.server 8792 -d build/web >/dev/null 2>&1 & srv3=$!
  trap 'kill $srv3' EXIT
  sleep 1
  U=http://127.0.0.1:8792
  node tools/rt_shot.mjs $U/prize-board/index.html 768 480 assets/screenshots/26-prize-board.png 700 \
    '[[0,"2"],[900,"5"],[1100,"Enter"],[2200,"1"],[2300,"2"],[2500,"Enter"]]'
  node tools/rt_shot.mjs $U/elements-quiz/index.html 768 480 assets/screenshots/27-elements-quiz.png 1500 '[[0,"1"]]'
  node tools/rt_shot.mjs $U/dive-bomb/index.html 768 480 assets/screenshots/28-dive-bomb.png 1200 '[[0,"1"],[2500,"z"]]'
  node tools/rt_shot.mjs $U/jig-saw/index.html 768 480 assets/screenshots/29-jig-saw.png 800 '[[0,"1"],[800,"6"],[1300,"7"],[1800,"3"]]'
  node tools/rt_shot.mjs $U/tarot/index.html 768 480 assets/screenshots/30-tarot.png 1800 \
    '[[0,"W"],[90,"I"],[180,"L"],[270,"L"],[360," "],[450,"I"],[540,"T"],[630," "],[720,"R"],[810,"A"],[900,"I"],[990,"N"],[1080," "],[1170,"T"],[1260,"O"],[1350,"D"],[1440,"A"],[1530,"Y"],[1620,"?"],[2000,"Enter"],[3000,"Enter"],[4100,"Enter"],[5200,"Enter"],[6300,"Enter"],[7400,"Enter"]]'
  node tools/rt_shot.mjs $U/fog-index/index.html 768 480 assets/screenshots/31-fog-index.png 800 '[[0,"2"],[500,"2"],[1300,"Enter"]]'
fi
# May 1979 in real time: a Super Sub ship overhead, an Awari move, a Letter Crunch turn, a Math Drill
# card half answered and Dog Star's first rooms; before them, April 1979: Safari's base camp and a
# Rabbits and Foxes run six seconds in.
if [ $# -eq 0 ] || [[ " $* " == *" 32-38 "* ]]; then
  python3 -m http.server 8793 -d build/web >/dev/null 2>&1 & srv4=$!
  trap 'kill $srv4' EXIT
  sleep 1
  U=http://127.0.0.1:8793
  node tools/rt_shot.mjs $U/safari/index.html 768 480 assets/screenshots/32-safari.png 800 '[[0,"Enter"],[800,"Enter"]]'
  node tools/rt_shot.mjs $U/rabbits-and-foxes/index.html 768 480 assets/screenshots/33-rabbits-and-foxes.png 6000 '[[0,"Enter"]]'
  node tools/rt_shot.mjs $U/super-sub/index.html 768 480 assets/screenshots/34-super-sub.png 1500 '[[0,"1"],[500,"C"],[1300,"ArrowUp"]]'
  node tools/rt_shot.mjs $U/awari/index.html 768 480 assets/screenshots/35-awari.png 2500 '[[0,"1"],[700,"3"],[2500,"5"]]'
  node tools/rt_shot.mjs $U/letter-crunch/index.html 768 480 assets/screenshots/36-letter-crunch.png 2500 '[[0,"1"],[700,"4"],[3000,"6"]]'
  node tools/rt_shot.mjs $U/math-drill/index.html 768 480 assets/screenshots/37-math-drill.png 1200 '[[0,"3"],[400,"Enter"],[1500,"1"]]'
  node tools/rt_shot.mjs $U/dog-star/index.html 1024 768 assets/screenshots/38-dog-star.png 1200 \
    '[[0,"Enter"],[800,"L"],[900,"O"],[1000,"O"],[1100,"K"],[1200,"Enter"],[1800,"S"],[1900,"Enter"]]'
fi
if [ $# -eq 0 ] || [[ " $* " == *" 39-42 "* ]]; then
  python3 -m http.server 8795 -d build/web >/dev/null 2>&1 & srv5=$!
  trap 'kill $srv5' EXIT
  sleep 1
  U=http://127.0.0.1:8795
  node tools/rt_shot.mjs $U/balloon-crossing/index.html 1024 768 assets/screenshots/39-balloon-crossing.png 7000 \
    '[[0,"Enter"],[300,"Enter"],[700,"Enter"],[2500,"b"],[2600,"b"],[2700,"b"]]'
  node tools/rt_shot.mjs $U/entrapment/index.html 768 480 assets/screenshots/40-entrapment.png 900 \
    '[[0,"3"],[300,"ArrowRight"],[1500,"ArrowDown"],[2600,"ArrowRight"],[3200,"ArrowUp"]]'
  node tools/rt_shot.mjs $U/nim/index.html 768 480 assets/screenshots/41-nim.png 800 '[[0,"Enter"],[400,"ArrowDown"],[500,"ArrowDown"]]'
  node tools/rt_shot.mjs $U/german-word-quiz/index.html 1024 640 assets/screenshots/42-german-word-quiz.png 1500 '[[0,"2"],[300,"Enter"]]'
fi
# July 1979: an All Star Baseball pitch on its way, a Five Alike roll with dice marked, a Tank duel with
# the Sergeant, and a Collision run.
if [ $# -eq 0 ] || [[ " $* " == *" 43-46 "* ]]; then
  python3 -m http.server 8796 -d build/web >/dev/null 2>&1 & srv6=$!
  trap 'kill $srv6' EXIT
  sleep 1
  U=http://127.0.0.1:8796
  node tools/rt_shot.mjs $U/all-star-baseball/index.html 768 480 assets/screenshots/43-all-star-baseball.png 900 '[[0,"2"]]'
  node tools/rt_shot.mjs $U/five-alike/index.html 768 480 assets/screenshots/44-five-alike.png 1200 \
    '[[0,"Enter"],[800,"R"],[1800,"1"],[2000,"3"]]'
  node tools/rt_shot.mjs $U/tank/index.html 768 480 assets/screenshots/45-tank.png 7000 '[[0,"3"],[600,"Enter"]]'
  node tools/rt_shot.mjs $U/collision/index.html 768 480 assets/screenshots/46-collision.png 2200 '[[0,"Enter"],[800,"Enter"]]'
fi
# September 1979: Treasure Dungeon's orcs behind the first door, a Hangman guess or two, a Pyramids hint,
# and an Engineer post with the inspector looking on.
if [ $# -eq 0 ] || [[ " $* " == *" 47-50 "* ]]; then
  python3 -m http.server 8798 -d build/web >/dev/null 2>&1 & srv7=$!
  trap 'kill $srv7' EXIT
  sleep 1
  U=http://127.0.0.1:8798
  node tools/rt_shot.mjs $U/treasure-dungeon/index.html 800 600 assets/screenshots/47-treasure-dungeon.png 800 \
    '[[0,"Enter"],[400,"N"],[700,"O"],[1000,"O"],[1300,"O"],[1600,"Y"],[2000,"W"],[2300,"O"],[2600,"O"],[2900,"O"],[3200,"Y"]]'
  node tools/rt_shot.mjs $U/hangman/index.html 768 600 assets/screenshots/48-hangman.png 800 \
    '[[0,"1"],[400,"E"],[600,"A"],[800,"Q"],[1000,"S"],[1200,"Z"]]'
  node tools/rt_shot.mjs $U/pyramids/index.html 768 640 assets/screenshots/49-pyramids.png 800 \
    '[[0,"Enter"],[300,"5"],[400,"Enter"],[700,"1"],[800,"2"],[900,"Enter"],[1100,"5"],[1200,"Enter"],[1400,"H"]]'
  node tools/rt_shot.mjs $U/engineer/index.html 768 640 assets/screenshots/50-engineer.png 2500 \
    '[[0,"Enter"],[300,"ArrowDown"],[350,"ArrowDown"],[400,"ArrowDown"],[450,"ArrowDown"],[500,"ArrowDown"],[550,"ArrowDown"],[600,"ArrowDown"],[650,"ArrowDown"],[700,"ArrowDown"],[750,"ArrowDown"],[800,"ArrowDown"],[850,"ArrowDown"],[900,"ArrowDown"],[950,"ArrowDown"],[1000,"1"]]'
fi
# October 1979: Westward 1847's first morning on the trail, Six Ships a few shots in, a Tug of War
# against the Hauler, and a Reaction time.
if [ $# -eq 0 ] || [[ " $* " == *" 51-54 "* ]]; then
  python3 -m http.server 8799 -d build/web >/dev/null 2>&1 & srv8=$!
  trap 'kill $srv8' EXIT
  sleep 1
  U=http://127.0.0.1:8799
  node tools/rt_shot.mjs $U/westward-1847/index.html 1024 1040 assets/screenshots/51-westward-1847.png 1200 \
    '[[0,"Enter"],[300,"3"],[500,"2"],[550,"5"],[600,"0"],[650,"Enter"],[700,"1"],[750,"5"],[800,"0"],[850,"Enter"],[900,"2"],[950,"0"],[1000,"Enter"],[1050,"8"],[1100,"0"],[1150,"Enter"],[1200,"1"],[1250,"0"],[1300,"0"],[1350,"Enter"],[1500,"y"]]'
  node tools/rt_shot.mjs $U/six-ships/index.html 1024 768 assets/screenshots/52-six-ships.png 1500 \
    '[[0,"Enter"],[300,"r"],[500,"Enter"],[800,"4"],[850,"4"],[2200,"5"],[2250,"5"],[3600,"3"],[3650,"6"],[5000,"6"],[5050,"2"],[6400,"2"],[6450,"7"]]'
  node tools/rt_shot.mjs $U/tug-of-war/index.html 1024 960 assets/screenshots/53-tug-of-war.png 4500 '[[0,"Enter"]]'
  node tools/rt_shot.mjs $U/reaction/index.html 1024 768 assets/screenshots/54-reaction.png 800 '[[0,"1"],[300,"Enter"],[6500,"A"]]'
fi
# November 1979: Everest's loads going up on the second day (random weather: run it again if a storm or an
# avalanche got in the way), an Isolate game against the TRS-80 on Hard, and the Milk Truck being put right.
if [ $# -eq 0 ] || [[ " $* " == *" 55-57 "* ]]; then
  python3 -m http.server 8800 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv9=$!
  trap 'kill $srv9' EXIT
  sleep 1
  U=http://127.0.0.1:8800
  node tools/rt_shot.mjs $U/everest/index.html 1024 1024 assets/screenshots/55-everest.png 900 \
    '[[0,"Enter"],[500,"Enter"],[1000,"Enter"],[1500,"2"],[1600,"ArrowLeft"],[1700,"ArrowLeft"],[1800,"ArrowLeft"],[1900,"ArrowLeft"],[2000,"ArrowLeft"],[2100,"Enter"],[2300,"1"],[2400,"ArrowLeft"],[2500,"ArrowLeft"],[2600,"ArrowLeft"],[2700,"Enter"],[2900,"6"],[3500,"Enter"],[4100,"Enter"],[4700,"ArrowUp"],[4900,"2"],[5000,"ArrowLeft"],[5100,"ArrowLeft"],[5200,"Enter"],[5400,"1"],[5500,"ArrowLeft"],[5600,"ArrowLeft"],[5700,"Enter"]]'
  node tools/rt_shot.mjs $U/isolate/index.html 1024 960 assets/screenshots/56-isolate.png 3800 \
    '[[0,"3"],[200,"Enter"],[700,"4"],[1000,"ArrowLeft"],[1100,"ArrowLeft"],[1300,"Enter"],[5200,"1"],[5250,"4"],[5300,"7"],[5350,"2"],[5400,"8"],[5700,"ArrowLeft"],[5900,"Enter"]]'
  node tools/rt_shot.mjs $U/picture-puzzles/index.html 1024 960 assets/screenshots/57-picture-puzzles.png 900 \
    '[[0,"4"],[1500,"C"],[1800,"K"],[3000,"F"]]'
fi
# December 1979: a forecast year at Oil Baron, a turn above a gate at Slalom, Drag Race in fourth gear, a six-disk
# tower half moved, and Show and Tell's pirates to memorize. Side by side, a debugging port each.
if [ $# -eq 0 ] || [[ " $* " == *" 58-62 "* ]]; then
  python3 -m http.server 8801 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv10=$!
  trap 'kill $srv10' EXIT
  sleep 1
  U=http://127.0.0.1:8801
  RT_PORT=9401 node tools/rt_shot.mjs $U/oil-baron/index.html 1280 960 assets/screenshots/58-oil-baron.png 600 \
    '[[0,"Enter"],[340,"Enter"],[550,"Enter"],[760,"ArrowDown"],[850,"m"],[940,"r"],[1030,"r"],[1120,"Enter"],[1330,"ArrowDown"],[1420,"4"],[1510,"ArrowDown"],[1600,"1"],[1690,"ArrowDown"],[1780,"2"],[1870,"ArrowDown"],[1960,"ArrowDown"],[2050,"1"],[2140,"6"],[2350,"Enter"],[2560,"Enter"],[2770,"Enter"],[2980,"Enter"],[3320,"Enter"],[3530,"Enter"],[3740,"ArrowDown"],[3830,"m"],[3920,"r"],[4010,"r"],[4100,"Enter"],[4310,"ArrowDown"],[4400,"5"],[4490,"ArrowDown"],[4580,"1"],[4670,"ArrowDown"],[4760,"1"],[4970,"Enter"],[5180,"Enter"],[5390,"Enter"],[5600,"Enter"],[5940,"Enter"],[6150,"Enter"],[6360,"ArrowDown"],[6450,"m"],[6540,"r"],[6630,"r"],[6720,"Enter"],[6930,"ArrowDown"],[7020,"5"],[7110,"ArrowDown"],[7200,"1"],[7290,"ArrowDown"],[7380,"1"],[7590,"Enter"],[7800,"Enter"],[8010,"Enter"],[8220,"Enter"],[8560,"Enter"],[8770,"Enter"],[8980,"ArrowDown"],[9070,"m"],[9160,"r"],[9250,"r"],[9340,"Enter"],[9550,"2"],[9640,"ArrowDown"],[9730,"4"],[9820,"ArrowDown"],[9910,"2"],[10000,"ArrowDown"],[10090,"1"]]' & a=$!
  RT_PORT=9402 node tools/rt_shot.mjs $U/slalom/index.html 1024 960 assets/screenshots/59-slalom.png 500 \
    '[[0,"3"],[200,"Enter"],[400," "],[21500,"ArrowRight"]]' & b=$!
  RT_PORT=9403 node tools/rt_shot.mjs $U/drag-race/index.html 1024 960 assets/screenshots/60-drag-race.png 1500 \
    '[[0,"3"],[200,"Enter"],[2900," ",1700],[4690,"2"],[4830," ",1850],[6770,"3"],[6910," ",2450],[9450,"4"],[9590," ",3000]]' & c=$!
  RT_PORT=9404 node tools/rt_shot.mjs $U/towers-of-hanoi/index.html 1024 960 assets/screenshots/61-towers-of-hanoi.png 9000 \
    '[[0,"6"],[200,"Enter"],[400,"s"]]' & d=$!
  RT_PORT=9405 node tools/rt_shot.mjs $U/show-and-tell/index.html 1024 960 assets/screenshots/62-show-and-tell.png 2400 \
    '[[0,"5"],[200,"Enter"]]' & e=$!
  wait $a $b $c $d $e
fi
# January 1980: five rays and two marks at Reflection, the top of the Moving Maze, a plane over the canyon at
# Bomber, a shot on its way up at Duck Hunter, and hell's portal with its ways noted. Hiding places, heights and
# guns are random: run it again if a shot comes out dull.
if [ $# -eq 0 ] || [[ " $* " == *" 63-67 "* ]]; then
  python3 -m http.server 8802 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv11=$!
  trap 'kill $srv11' EXIT
  sleep 1
  U=http://127.0.0.1:8802
  RT_PORT=9411 node tools/rt_shot.mjs $U/reflection/index.html 1024 960 assets/screenshots/63-reflection.png 600 \
    '[[0,"4"],[200,"Enter"],[400,"Enter"],[500,"ArrowDown"],[600,"Enter"],[700,"ArrowDown"],[800,"ArrowDown"],[900,"Enter"],[1000,"ArrowDown"],[1100,"ArrowDown"],[1200,"Enter"],[1300,"ArrowRight"],[1400,"ArrowRight"],[1500,"Enter"],[1600,"ArrowUp"],[1700,"ArrowUp"],[1800,"ArrowRight"],[1900,"ArrowRight"],[2000,"Enter"],[2100,"ArrowUp"],[2200,"ArrowRight"],[2300,"Enter"]]' & a=$!
  RT_PORT=9412 node tools/rt_shot.mjs $U/moving-maze/index.html 1024 960 assets/screenshots/64-moving-maze.png 250 \
    '[[0,"1"],[200,"Enter"],[900,"ArrowRight",700]]' & b=$!
  RT_PORT=9413 node tools/rt_shot.mjs $U/bomber/index.html 1024 960 assets/screenshots/65-bomber.png 200 \
    '[[0,"3"],[200,"Enter"],[1500," "],[4200," "],[6900," "],[9600," "],[12300," "]]' & c=$!
  RT_PORT=9414 node tools/rt_shot.mjs $U/duck-hunter/index.html 1024 960 assets/screenshots/66-duck-hunter.png 60 \
    '[[0,"1"],[200,"Enter"],[1600,"f"]]' & d=$!
  RT_PORT=9415 node tools/rt_shot.mjs $U/dantes-inferno/index.html 1024 960 assets/screenshots/67-dantes-inferno.png 500 \
    '[[0,"1"],[200,"Enter"],[400,"f"],[600,"b"],[800,"f"],[1000,"l"],[1200,"r"],[1400,"r"],[1600,"l"],[1800,"u"],[2000,"d"]]' & e=$!
  wait $a $b $c $d $e
fi
# February 1980: a Deadstick final approach in a turn, Backgammon between friends some moves in, a jumper under
# the canopy at Parachute, and Sam playing a note. Dice and winds are random: run it again if a shot is dull.
if [ $# -eq 0 ] || [[ " $* " == *" 68-71 "* ]]; then
  python3 -m http.server 8803 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv12=$!
  trap 'kill $srv12' EXIT
  sleep 1
  U=http://127.0.0.1:8803
  RT_PORT=9421 node tools/rt_shot.mjs $U/deadstick/index.html 1024 960 assets/screenshots/68-deadstick.png 5000 \
    '[[0,"1"],[200,"Enter"],[400,"ArrowRight"],[600,"ArrowRight"]]' & a=$!
  RT_PORT=9422 node tools/rt_shot.mjs $U/backgammon/index.html 1024 960 assets/screenshots/69-backgammon.png 400 \
    '[[0,"p"],[200,"Enter"],[2500,"Enter"],[2700,"Enter"],[2900,"Enter"],[3100,"Enter"],[3300,"Enter"],[3900,"ArrowRight"],[4100,"Enter"],[4300,"Enter"],[4500,"Enter"],[4700,"Enter"],[4900,"Enter"],[5500,"ArrowRight"],[5600,"ArrowRight"],[5700,"Enter"],[5900,"Enter"],[6100,"Enter"],[6300,"Enter"],[6500,"Enter"],[7100,"Enter"]]' & b=$!
  RT_PORT=9423 node tools/rt_shot.mjs $U/parachute/index.html 1024 960 assets/screenshots/70-parachute.png 1100 \
    '[[0,"3"],[200,"Enter"],[1700," "],[2400," "],[2600,"ArrowRight",1000]]' & c=$!
  RT_PORT=9424 node tools/rt_shot.mjs $U/play-it-again-sam/index.html 1024 960 assets/screenshots/71-play-it-again-sam.png 60 \
    '[[0,"w"],[100,"w"],[300,"Enter"],[700,"y"],[1200,"y"],[1500,"h"],[2000,"y"],[2300,"h"],[2600,"g"]]' & d=$!
  wait $a $b $c $d
fi
# March 1980: a Broadway show some weeks into its run, Line-Four between friends some moves in, and a torpedo on
# its way up at Sonic Torpedoes. Backers, reviews and ships are random: run it again if a shot is dull.
if [ $# -eq 0 ] || [[ " $* " == *" 72-74 "* ]]; then
  python3 -m http.server 8804 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv13=$!
  trap 'kill $srv13' EXIT
  sleep 1
  U=http://127.0.0.1:8804
  # ask eight times, hire (one key a row), rehearse (y: the director's extra weeks), then dials and weeks
  RT_PORT=9431 node tools/rt_shot.mjs $U/broadway/index.html 1024 960 assets/screenshots/72-broadway.png 500 "$(python3 - <<'P'
import json
k, t = [[0, "Enter"]], 200
def add(s, gap=60):
    global t
    for c in s:
        k.append([t, c]); t += gap
add("32323231"); add(["Enter"], 200)
add("112111111111222121"); add(["Enter"], 5000)
add("yyyyyy", 1100); add(["Enter"], 200)
add(["ArrowRight"] * 5 + ["ArrowDown"] * 2); add(["Enter"] * 6, 120)
print(json.dumps(k))
P
)" & a=$!
  RT_PORT=9432 node tools/rt_shot.mjs $U/line-four/index.html 1024 960 assets/screenshots/73-line-four.png 900 \
    '[[0,"p"],[200,"Enter"],[700,"5"],[1600,"5"],[2500,"6"],[3400,"4"],[4300,"4"],[5200,"6"],[6100,"6"],[7000,"5"],[7900,"7"],[8800,"3"],[9700,"3"],[10600,"4"],[11500,"8"]]' & b=$!
  RT_PORT=9433 node tools/rt_shot.mjs $U/sonic-torpedoes/index.html 1024 960 assets/screenshots/74-sonic-torpedoes.png 450 \
    '[[0,"2"],[200,"Enter"],[1500," "],[3600," "]]' & c=$!
  wait $a $b $c
fi
# April 1980: Solitaire's full board a dozen jumps in with a peg picked up, a missile and its answer at ICBM, and
# a hand shown at Stud Poker and at Draw Poker. Cards and missiles are random: run it again if a shot is dull.
if [ $# -eq 0 ] || [[ " $* " == *" 75-78 "* ]]; then
  python3 -m http.server 8805 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv14=$!
  trap 'kill $srv14' EXIT
  sleep 1
  U=http://127.0.0.1:8805
  # plays legal jumps picked by a fixed seed, walking the cursor through the middle rows, then picks up one more
  RT_PORT=9441 node tools/rt_shot.mjs $U/solitaire/index.html 1024 960 assets/screenshots/75-solitaire.png 300 "$(python3 - <<'P'
import json, random
R = random.Random(5)
on = {(r, c) for r in range(7) for c in range(7) if 2 <= r <= 4 or 2 <= c <= 4}
pegs, cur = on - {(3, 3)}, (3, 3)
k, t = [[0, "6"], [100, "Enter"]], 300
def press(c):
    global t
    k.append([t, c]); t += 40
def walk(to):
    global cur
    for axis, goal in ((0, 3), (1, to[1]), (0, to[0])):
        while cur[axis] != goal:
            d = 1 if goal > cur[axis] else -1
            press([["ArrowUp", "ArrowDown"], ["ArrowLeft", "ArrowRight"]][axis][d > 0])
            cur = (cur[0] + d, cur[1]) if axis == 0 else (cur[0], cur[1] + d)
for n in range(13):
    ways = [(p, d, key) for p in sorted(pegs) for d, key in (((-1, 0), "ArrowUp"), ((1, 0), "ArrowDown"), ((0, -1), "ArrowLeft"), ((0, 1), "ArrowRight"))
            if (p[0] + d[0], p[1] + d[1]) in pegs and (p[0] + 2 * d[0], p[1] + 2 * d[1]) in on - pegs]
    p, d, key = R.choice(ways)
    walk(p); press("Enter")
    if n < 12:
        press(key)
        cur = (p[0] + 2 * d[0], p[1] + 2 * d[1])
        pegs = pegs - {p, (p[0] + d[0], p[1] + d[1])} | {cur}
print(json.dumps(k))
P
)" & a=$!
  RT_PORT=9442 node tools/rt_shot.mjs $U/icbm/index.html 1024 960 assets/screenshots/76-icbm.png 6500 \
    '[[0,"2"],[200,"Enter"],[400,"w"],[600," "]]' & b=$!
  RT_PORT=9443 node tools/rt_shot.mjs $U/stud-poker/index.html 1024 960 assets/screenshots/77-stud-poker.png 500 \
    "$(python3 -c 'import json; print(json.dumps([[0, "1"], [200, "Enter"]] + [[400 + 300 * i, "c"] for i in range(90)]))')" & c=$!
  RT_PORT=9444 node tools/rt_shot.mjs $U/draw-poker/index.html 1024 960 assets/screenshots/78-draw-poker.png 500 \
    "$(python3 -c 'import json; print(json.dumps([[0, "1"], [200, "Enter"]] + [[400 + 300 * i, "Enter" if i == 24 else "c"] for i in range(50)]))')" & d=$!
  wait $a $b $c $d
fi
# May 1980: a full Far Survey a few jumps in, firing, and a duel at Picket Duty. Space and raiders are random: run
# it again if a shot is dull.
if [ $# -eq 0 ] || [[ " $* " == *" 79-80 "* ]]; then
  python3 -m http.server 8806 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv15=$!
  trap 'kill $srv15' EXIT
  sleep 1
  U=http://127.0.0.1:8806
  RT_PORT=9451 node tools/rt_shot.mjs $U/far-survey/index.html 1024 960 assets/screenshots/79-far-survey.png 100 \
    "$(python3 -c 'import json; print(json.dumps([[0, "js:" + open("tools/far_survey_shot.js").read()]]))')" & a=$!
  RT_PORT=9452 node tools/rt_shot.mjs $U/picket-duty/index.html 1024 960 assets/screenshots/80-picket-duty.png 200 \
    '[[0,"2"],[200,"Enter"],[1000,"4"],[3500,"4"],[6000,"1"]]' & b=$!
  wait $a $b
fi
# June 1980: a software house in its second year, and Numbagels some guesses in. The house may fail: run it again.
if [ $# -eq 0 ] || [[ " $* " == *" 81-82 "* ]]; then
  python3 -m http.server 8807 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv16=$!
  trap 'kill $srv16' EXIT
  sleep 1
  U=http://127.0.0.1:8807
  RT_PORT=9461 node tools/rt_shot.mjs $U/micro-millionaire/index.html 1024 960 assets/screenshots/81-micro-millionaire.png 300 \
    "$(python3 -c 'import json; print(json.dumps([[0, "js:" + open("tools/micro_millionaire_shot.js").read()]]))')" & a=$!
  RT_PORT=9462 node tools/rt_shot.mjs $U/numbagels/index.html 1024 960 assets/screenshots/82-numbagels.png 1200 \
    "$(python3 - <<'P'
import json
keys = ["3", "Enter"]
for g in ("12345", "67890", "13682", "41975", "28164", "50321", "73519"): keys += [*g, "Enter"]
keys += ["n", "4", "n", "7", "n", "7", "n", "0", "n", "0", "f", "3", "1", "9"]
print(json.dumps([[60 * i, k] for i, k in enumerate(keys)]))
P
)" & b=$!
  wait $a $b
fi
# July 1980: the lost mine, its rattlesnake just met, and Micro-80 Pinball's Wipeout some balls in. The pinball is random:
# run it again if a shot is dull.
if [ $# -eq 0 ] || [[ " $* " == *" 83-84 "* ]]; then
  python3 -m http.server 8808 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv17=$!
  trap 'kill $srv17' EXIT
  sleep 1
  U=http://127.0.0.1:8808
  RT_PORT=9471 node tools/rt_shot.mjs $U/lost-dutchmans-gold/index.html 1024 960 assets/screenshots/83-lost-dutchmans-gold.png 300 \
    "$(python3 - <<'P'
import json
story = """TAKE BAGS|TAKE CARROTS|LOOK BED|TAKE MAP|TAKE SHOVEL|DOOR|LEAD MULE|PUT BAGS|W|N|FOLLOW MAP|LOOK BONES|TAKE LANTERN
PUT LANTERN|N|W|DIG|TAKE COINS|E|S|S|S|S|E|DROP COINS|LOOK TABLES|TAKE KEYS|W|PUT KEYS|LEAD MULE|E|TAKE WHISKEY|W|LEAD MULE
N|N|FOLLOW|N|N|GIVE WHISKEY|FOLLOW|E|DROP MAP|DROP CARROTS|TAKE LANTERN|TAKE PISTOL|LOOK SACK|TAKE MATCHES|LIGHT|E|LOOK SNAKE|SHOOT SNAKE"""
keys = ["Enter"]
for order in story.replace("\n", "|").split("|"): keys += [*order, "Enter"]
print(json.dumps([[12 * i, k] for i, k in enumerate(keys)]))
P
)" & a=$!
  RT_PORT=9472 node tools/rt_shot.mjs $U/micro-80-pinball/index.html 1024 960 assets/screenshots/84-micro-80-pinball.png 100 \
    "$(python3 - <<'P'
import json
keys = [[0, "3"], [100, "Enter"]]
for t in range(300, 14000, 900): keys.append([t, " ", 700])
for t in range(1500, 14000, 330): keys += [[t, "z", 130], [t + 40, "/", 130]]
print(json.dumps(sorted(keys, key=lambda k: k[0])))
P
)" & b=$!
  wait $a $b
fi
# August 1980: a second shot at ProTour 80 with the meter coming back to the ball, and Sailplane Derby circling under strong thermals.
# The clock and the dice are fixed, so that the hole and the day are always the same.
if [ $# -eq 0 ] || [[ " $* " == *" 85-86 "* ]]; then
  python3 -m http.server 8809 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv18=$!
  trap 'kill $srv18' EXIT
  sleep 1
  U=http://127.0.0.1:8809
  RT_PORT=9481 node tools/rt_shot.mjs $U/protour-80/index.html 1024 960 assets/screenshots/85-protour-80.png 0 \
    "$(python3 - <<'P'
import json
keys = [[0, "js:Date.now=()=>1980081;Math.random=()=>0.1"], [100, "Enter"], [500, " "], [1680, " "], [2810, " "]]
keys += [[5400 + 90 * i, "ArrowDown"] for i in range(9)] + [[6300, " "], [7400, " "], [7850, "js:0"]]
print(json.dumps(keys))
P
)" & a=$!
  RT_PORT=9482 node tools/rt_shot.mjs $U/sailplane-derby/index.html 1024 960 assets/screenshots/86-sailplane-derby.png 0 \
    "$(python3 - <<'P'
import json
print(json.dumps([[0, "js:Date.now=()=>1980083;Math.random=()=>0.3"], [100, "t"], [200, "Enter"], [400, "Enter"], [600, "ArrowDown"],
    [800, "ArrowRight", 900], [7400, " "], [8600, "ArrowLeft", 350], [9600, "js:0"]]))
P
)" & b=$!
  wait $a; wait $b
fi
# September 1980: Super Barricade with blue slipping through red's diagonal (two players, slow, a turn every so many squares),
# Dr. Livingston at the leopard, and Foosball in the middle of a rally. The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 87-89 "* ]]; then
  python3 -m http.server 8810 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv19=$!
  trap 'kill $srv19' EXIT
  sleep 1
  U=http://127.0.0.1:8810
  RT_PORT=9501 node tools/rt_shot.mjs $U/super-barricade/index.html 1024 960 assets/screenshots/87-super-barricade.png 0 \
    "$(python3 - <<'P'
import json
turns = [(0, "d"), (19, "c"), (21, "o"), (43, "d"), (44, "j")]
keys = [[0, "p"], [80, "s"], [160, "s"], [300, "Enter"]] + [[600 + 125 * n + (60 if n else 0), k] for n, k in turns] + [[600 + 125 * 58, "js:0"]]
print(json.dumps(keys))
P
)" & a=$!
  RT_PORT=9502 node tools/rt_shot.mjs $U/dr-livingston/index.html 1024 960 assets/screenshots/88-dr-livingston.png 300 \
    "$(python3 - <<'P'
import json
keys = ["js:Date.now=()=>1980091;Math.random=()=>0.1", "Enter"]
for order in "CLOSET|TAKE KNAPSACK|WEAR BOOTS|TAKE BOOK|BED|READ BOOK|DRIFT|TAKE MOUSE|E|E|S|S|E|LOOK LEOPARD|FREE MOUSE".split("|"): keys += [*order, "Enter"]
print(json.dumps([[12 * i, k] for i, k in enumerate(keys)]))
P
)" & b=$!
  RT_PORT=9503 node tools/rt_shot.mjs $U/foosball/index.html 1024 960 assets/screenshots/89-foosball.png 0 \
    '[[0,"js:Date.now=()=>1980092;Math.random=()=>0.4"],[100,"l"],[200,"m"],[300,"Enter"],[500," "],[900,"ArrowDown",150],[2200,"ArrowUp",200],[3600,"ArrowDown",120],[5200,"ArrowUp",150],[7000,"ArrowDown",150],[8200,"js:0"]]' & c=$!
  wait $a; wait $b; wait $c
fi
# October 1980 in real time: a pyramid half built, a passage of the maze, and the Eagle coming down to its spot.
if [ $# -eq 0 ] || [[ " $* " == *" 90-92 "* ]]; then
  python3 -m http.server 8814 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv20=$!
  trap 'kill $srv20' EXIT
  sleep 1
  U=http://127.0.0.1:8814
  RT_PORT=9511 node tools/rt_shot.mjs $U/imhotep/index.html 1024 960 assets/screenshots/90-imhotep.png 3500 \
    "$(python3 - <<'P'
import json
keys = [[0, "js:Date.now=()=>1980203;Math.random=()=>0.3"], [100, "Enter"]]
for year in range(7): keys += [[300 + 300 * year, "p"], [400 + 300 * year, "Enter"], [500 + 300 * year, "Enter"]]
keys += [[2500, "p"]]
print(json.dumps(keys))
P
)" & a=$!
  RT_PORT=9512 node tools/rt_shot.mjs $U/escape/index.html 1024 960 assets/screenshots/91-escape.png 600 \
    '[[0,"js:Date.now=()=>1980402;Math.random=()=>0.4"],[100,"5"],[200,"v"],[300,"Enter"],[700,"ArrowUp"],[1100,"ArrowUp"],[1500,"ArrowUp"],[1900,"ArrowRight"]]' & b=$!
  RT_PORT=9513 node tools/rt_shot.mjs $U/moonlanding/index.html 1024 960 assets/screenshots/92-moonlanding.png 0 \
    '[[0,"js:Date.now=()=>1980102;Math.random=()=>0.2"],[100,"2"],[200,"Enter"],[2800,"5"],[2900,"ArrowLeft",900],[3500,"js:0"]]' & c=$!
  wait $a; wait $b; wait $c
fi
# November 1980: Kriegspiel with a piece picked in the third turn of its side (a small player taps the board, reading it by its colors),
# Mad Scientist where the daughter is, and Ring Road with a good part of the rack picked up. The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 93-95 "* ]]; then
  python3 -m http.server 8818 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv21=$!
  trap 'kill $srv21' EXIT
  sleep 1
  U=http://127.0.0.1:8818
  RT_PORT=9521 node tools/rt_shot.mjs $U/kriegspiel/index.html 1024 960 assets/screenshots/93-kriegspiel.png 300 \
    "$(python3 - <<'P'
import json
player = """js:(async()=>{
const P=CanvasRenderingContext2D.prototype,text=P.fillText;let words=[];P.fillText=function(s){words.push(s);if(words.length>200)words.splice(0,100);return text.apply(this,arguments)};
const wait=ms=>new Promise(r=>setTimeout(r,ms)),key=k=>dispatchEvent(new KeyboardEvent('keydown',{key:k}));
const cv=document.querySelector('#screen'),cx=cv.getContext('2d'),k=cv.width/512;
const near=(x,y,c)=>{const d=cx.getImageData(Math.round(x*k),Math.round(y*k),1,1).data;return [16,8,0].every((s,i)=>Math.abs(d[i]-(c>>s&255))<12)};
const tap=async c=>{const r=cv.getBoundingClientRect(),z=r.width/512;cv.dispatchEvent(new PointerEvent('pointerdown',{clientX:r.left+c[2]*z,clientY:r.top+c[3]*z,bubbles:true,pointerId:1,isPrimary:true}));await wait(60)};
const cells=[];for(let y=0;y<15;y++)for(let x=0;x<16;x++)if((x+y)%2)cells.push([x,y,23+x*31,38+y*18]);
const mine=()=>cells.filter(c=>near(c[2]-11,c[3]+8,0x4888f0)),free=()=>cells.filter(c=>near(c[2]+15,c[3]-5,0x6c9048)||near(c[2]+15,c[3]-5,0x8c5030));
const far=c=>{const a=Math.abs(c[0]-13);return a+Math.max(Math.abs(c[1]-12)-a,0)/2};
const turn=async()=>{for(let i=0;i<200;i++){words=[];await wait(60);if(words.some(w=>w.includes('YOUR MOVE')))return}};
for(let n=0;n<3;n++){await turn();const all=mine();
 for(const c of all){if(all.indexOf(c)%4==3)continue;await tap(c);const to=free().sort((a,b)=>far(a)-far(b));if(to.length)await tap(to[0]);else await tap(c);await wait(280);if(n==2&&all.indexOf(c)>=5)break}
 if(n<2){key('Enter');await wait(400)}}
for(const c of mine().reverse()){await tap(c);if(free().length>8)break;await tap(c)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1980111;Math.random=()=>0.3"], [100, "Enter"], [600, player]]))
P
)" & a=$!
  RT_PORT=9522 node tools/rt_shot.mjs $U/mad-scientist/index.html 1024 960 assets/screenshots/94-mad-scientist.png 500 \
    "$(python3 - <<'P'
import json
keys = ["js:Date.now=()=>1980112;Math.random=()=>0.6", "Enter"]
for order in "S|S|OPEN DOOR|S|W|W|S|E|GET LASER|E|E|MOVE TABLE|D|W|W|N|D|N".split("|"): keys += [*order, "Enter"]
print(json.dumps([[25 * i, k] for i, k in enumerate(keys)]))
P
)" & b=$!
  RT_PORT=9523 node tools/rt_shot.mjs $U/ring-road/index.html 1024 960 assets/screenshots/95-ring-road.png 0 \
    "$(python3 - <<'P'
import json
driver = """js:(async()=>{
const P=CanvasRenderingContext2D.prototype,fill=P.fillRect;let cars={};
 P.fillRect=function(x,y,w,h){if(x>30&&(w==18&&h==9||w==9&&h==18))cars[this.fillStyle]=[(x+w/2-14)/22,(y+h/2-43)/22];return fill.apply(this,arguments)};
const wait=ms=>new Promise(r=>setTimeout(r,ms)),key=(t,k)=>dispatchEvent(new KeyboardEvent(t,{key:k}));
const ring=c=>Math.round(Math.max(Math.abs(c[0]-11)-6,Math.abs(c[1]-6)-1));
for(let i=0;i<1500;i++){await wait(16);const a=cars['#58b8ff'],b=cars['#ff5040'];if(!a||!b||ring(a)!=ring(b))continue;
 const flat=Math.abs(a[0]-11)<5&&Math.abs(a[1]-6)>1;if(!flat&&Math.abs(a[1]-6)>=3)continue;
 const inn=ring(a)>1,k=flat?((a[1]>7)==inn?'ArrowUp':'ArrowDown'):((a[0]>12)==inn?'ArrowLeft':'ArrowRight');
 key('keydown',k);key('keyup',k);await wait(60)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1980113;Math.random=()=>0.3"], [100, "Enter"], [200, driver]]))
P
)" & c=$!
  wait $a; wait $b; wait $c
fi
# December 1980: Kidnapped! as the piranha meets the Doberman, Speedello in the middle of a game, and Connect-a-Dot with boxes
# for both of two players (small players tap the boards, reading them by their colors). The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 96-98 "* ]]; then
  python3 -m http.server 8821 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv22=$!
  trap 'kill $srv22' EXIT
  sleep 1
  U=http://127.0.0.1:8821
  RT_PORT=9541 node tools/rt_shot.mjs $U/kidnapped/index.html 1024 960 assets/screenshots/96-kidnapped.png 400 \
    "$(python3 - <<'P'
import json
keys = ["Enter"]
for order in ("N|N|GET BROOM|S|GET CHAIR|S|S|GET KEY|N|E|S|OPEN CABINET|GET FLASHLIGHT|GET TAPE|LIGHT FLASHLIGHT|N|N|DROP CHAIR|WAIT|CLIMB DOOR|TAPE WIRES|DOWN|PUSH BUTTON|"
    "S|GET PILL|N|W|DROP PILL|GET PIRANHA|W|GET ROPE|E|E|S|DROP PIRANHA").split("|"): keys += [*order, "Enter"]
print(json.dumps([[12 * i, k] for i, k in enumerate(keys)]))
P
)" & a=$!
  RT_PORT=9542 node tools/rt_shot.mjs $U/speedello/index.html 1024 960 assets/screenshots/97-speedello.png 700 \
    "$(python3 - <<'P'
import json
player = """js:(async()=>{
const wait=ms=>new Promise(r=>setTimeout(r,ms)),cv=document.querySelector('#screen'),cx=cv.getContext('2d'),k=cv.width/512;
const dot=(x,y)=>{const d=cx.getImageData(Math.round(x*k),Math.round(y*k),1,1).data;return d[0]==0x88&&d[1]==0xa8&&d[2]==0xd0};
const tap=(x,y)=>{const r=cv.getBoundingClientRect(),z=r.width/512;cv.dispatchEvent(new PointerEvent('pointerdown',{clientX:r.left+x*z,clientY:r.top+y*z,bubbles:true,pointerId:1,isPrimary:true}))};
const worth=(x,y)=>{const a=Math.min(x,7-x),b=Math.min(y,7-y);return a+b==0?9:a<2&&b<2?0:a==0||b==0?6:3};
for(let n=0,i=0;i<400;i++){await wait(50);let best=null;for(let y=0;y<8;y++)for(let x=0;x<8;x++)if(dot(122+x*44,66+y*44)&&(!best||worth(x,y)>worth(...best)))best=[x,y];
 if(!best)continue;if(n==15)break;n++;tap(122+best[0]*44,66+best[1]*44);await wait(200)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1980122;Math.random=()=>0.3"], [100, "Enter"], [300, player]]))
P
)" & b=$!
  RT_PORT=9543 node tools/rt_shot.mjs $U/connect-a-dot/index.html 1024 960 assets/screenshots/98-connect-a-dot.png 300 \
    "$(python3 - <<'P'
import json
player = """js:(async()=>{
const wait=ms=>new Promise(r=>setTimeout(r,ms)),cv=document.querySelector('#screen');
const at=(kind,x,y)=>{const r=cv.getBoundingClientRect(),z=r.width/512;cv.dispatchEvent(new PointerEvent(kind,{clientX:r.left+x*z,clientY:r.top+y*z,bubbles:true,pointerId:1,isPrimary:true}))};
const lines=[];for(let y=0;y<=12;y++)for(let x=1-y%2;x<=12;x+=2)lines.push([76+x*30,50+y*30]);
let seed=7;for(let i=lines.length-1;i>0;i--){seed=seed*48271%2147483647;const j=seed%(i+1);[lines[i],lines[j]]=[lines[j],lines[i]]}
for(const [x,y] of lines.slice(0,60)){at('pointerdown',x,y);at('pointerup',x,y);await wait(60)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1980123;Math.random=()=>0.3"], [50, "4"], [100, "Enter"], [300, player]]))
P
)" & c=$!
  wait $a; wait $b; wait $c
fi
# January 1981: Convoy's first air drill with a shell bursting on the plane, Pressups halfway (a small player taps the lit
# squares), Belcrest in a duel, and Angle Cannon with a shot on its way (the page is stopped, for the shot is quick). The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 99-102 "* ]]; then
  python3 -m http.server 8824 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv23=$!
  trap 'kill $srv23' EXIT
  sleep 1
  U=http://127.0.0.1:8824
  SMALL="const wait=ms=>new Promise(r=>setTimeout(r,ms)),cv=document.querySelector('#screen'),cx=cv.getContext('2d'),k=cv.width/512;
const px=(x,y)=>{const d=cx.getImageData(Math.round(x*k),Math.round(y*k),1,1).data;return d[0]<<16|d[1]<<8|d[2]};
const tap=(x,y)=>{const r=cv.getBoundingClientRect(),z=r.width/512;for(const t of ['pointerdown','pointerup'])cv.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*z,clientY:r.top+y*z,bubbles:true,pointerId:1,isPrimary:true}))};"
  export SMALL
  RT_PORT=9551 node tools/rt_shot.mjs $U/convoy/index.html 1024 960 assets/screenshots/99-convoy.png 20 \
    "$(python3 - <<'P'
import json, os
player = "js:(async()=>{" + os.environ["SMALL"] + """
await wait(1500);
for(let i=0;i<400;i++){await wait(20);const d=cx.getImageData(8*k,42*k,496*k,246*k),w=d.width;let n=0,X=0,Y=0;
 for(let j=0;j<d.data.length;j+=4)if(d.data[j]==0x20&&d.data[j+1]==0x24&&d.data[j+2]==0x28){n++;X+=j/4%w;Y+=Math.floor(j/4/w)}
 const x=8+X/n/k,y=42+Y/n/k;if(n<60*k*k||x<170||x>330)continue;
 await wait(100);const e=cx.getImageData(8*k,42*k,496*k,246*k).data;let m=0,Z=0;for(let j=0;j<e.length;j+=4)if(e[j]==0x20&&e[j+1]==0x24&&e[j+2]==0x28){m++;Z+=j/4%w}
 const v=(8+Z/m/k-x)/0.1;tap(x+v*0.55,y);await wait(520);return}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981011;Math.random=()=>0.3"], [100, "Enter"], [300, "f"], [500, "m"], [700, "8"], [800, "8"], [900, "8"], [1300, "1"], [1400, player]]))
P
)" & a=$!
  RT_PORT=9552 node tools/rt_shot.mjs $U/pressups/index.html 1024 960 assets/screenshots/100-pressups.png 500 \
    "$(python3 - <<'P'
import json, os
player = "js:(async()=>{" + os.environ["SMALL"] + """
const at=s=>[81+s%7*50,52+Math.floor(s/7)*50],worth=s=>{const x=s%7,y=Math.floor(s/7),e=x==0||x==6,t=y==0||y==6;return t&&!e?0:e&&!t?2:1};
tap(at(24)[0]+25,at(24)[1]+25);
for(let n=0,i=0;i<200&&n<8;i++){await wait(80);const l=[...Array(49).keys()].filter(s=>px(at(s)[0]+25,at(s)[1]+5)==0xffffff);if(!l.length)continue;
 await wait(150);l.sort((a,b)=>worth(a)-worth(b));tap(at(l[0])[0]+25,at(l[0])[1]+25);n++;await wait(250)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981012;Math.random=()=>0.3"], [50, "2"], [100, "Enter"], [300, player]]))
P
)" & b=$!
  RT_PORT=9553 node tools/rt_shot.mjs $U/belcrest/index.html 1024 960 assets/screenshots/101-belcrest.png 100 \
    '[[0,"js:Date.now=()=>1981013;Math.random=()=>0.3"],[50,"2"],[100,"Enter"],[300,"ArrowRight",500],[600,"ArrowUp",900],[1000," ",9000],[2500,"ArrowLeft",400],[3500,"ArrowUp",500],[4300,"ArrowUp",600]]' & c=$!
  RT_PORT=9554 node tools/rt_shot.mjs $U/angle-cannon/index.html 1024 960 assets/screenshots/102-angle-cannon.png 100 \
    "$(python3 - <<'P'
import json
print(json.dumps([[0, "js:Date.now=()=>1981014;Math.random=()=>0.3"], [100, "Enter"]] + [[900 + 1500 * i, " "] for i in range(9)]
    + [[14400, "js:(async()=>{dispatchEvent(new KeyboardEvent('keydown',{key:' '}));await new Promise(r=>setTimeout(r,120));window.requestAnimationFrame=()=>0})()"]]))
P
)" & d=$!
  wait $a; wait $b; wait $c; wait $d
fi
# February 1981: Miner with a few tunnels dug, Mini Golf on the fourth hole with the ball rolling (a small player gets it there),
# Changing Hearts partway with a hint, and Tanks-a-Lot with a shell in the air. The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 103-106 "* ]]; then
  python3 -m http.server 8827 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv24=$!
  trap 'kill $srv24' EXIT
  sleep 1
  U=http://127.0.0.1:8827
  RT_PORT=9561 node tools/rt_shot.mjs $U/miner/index.html 1024 960 assets/screenshots/103-miner.png 200 \
    '[[0,"js:Date.now=()=>1981021;Math.random=()=>0.3"],[50,"1"],[100,"Enter"],[300,"ArrowRight",900],[1300,"ArrowDown",400],[1900,"ArrowLeft",2200],[4300,"ArrowDown",500],[5000,"ArrowRight",900],[6100,"ArrowDown",500],[6800,"ArrowLeft",1500],[8500,"ArrowUp",300],[9000,"ArrowRight",2500],[11700,"ArrowDown",500],[12400,"ArrowLeft",1500]]' & a=$!
  RT_PORT=9562 node tools/rt_shot.mjs $U/mini-golf/index.html 1024 960 assets/screenshots/104-mini-golf.png 20 \
    "$(python3 - <<'P'
import json
player = """js:(async()=>{
const wait=ms=>new Promise(r=>setTimeout(r,ms)),cv=document.querySelector('#screen'),P=CanvasRenderingContext2D.prototype,f=P.fillText;
let said=[];P.fillText=function(s){said.push(s);return f.apply(this,arguments)};
const see=async()=>{said=[];await wait(60);return said.join('|')};
const key=k=>{dispatchEvent(new KeyboardEvent('keydown',{key:k}));dispatchEvent(new KeyboardEvent('keyup',{key:k}))};
const at=(x,y)=>{const r=cv.getBoundingClientRect(),z=r.width/512;for(const t of ['pointerdown','pointerup'])cv.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*z,clientY:r.top+y*z,bubbles:true,pointerId:1,isPrimary:true}))};
let s=5;const rn=()=>(s=s*48271%2147483647)/2147483647;
while(performance.now()<90000){const t=await see();
 if(t.includes('GO ON (ENTER)')){key('Enter');await wait(100);continue}
 if(!t.includes('AIM,'))continue;
 if(t.includes('HOLE 4,')){at(262,50);await wait(60);key('9');await wait(450);return}
 at(60+rn()*390,60+rn()*200);await wait(40);key(''+(3+Math.floor(rn()*7)));await wait(100)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981022;Math.random=()=>0.3"], [100, "Enter"], [300, player]]))
P
)" & b=$!
  RT_PORT=9563 node tools/rt_shot.mjs $U/changing-hearts/index.html 1024 960 assets/screenshots/105-changing-hearts.png 300 \
    '[[0,"js:Date.now=()=>1981023;Math.random=()=>0.3"],[100,"3"],[200,"Enter"],[900,"5"],[1500,"2"],[2100,"1"],[2700,"3"],[3300,"8"],[3900,"h"]]' & c=$!
  RT_PORT=9564 node tools/rt_shot.mjs $U/tanks-a-lot/index.html 1024 960 assets/screenshots/106-tanks-a-lot.png 90 \
    '[[0,"js:Date.now=()=>1981024;Math.random=()=>0.3"],[50,"2"],[100,"Enter"],[300,"ArrowUp",1300],[1800," "]]' & d=$!
  wait $a; wait $b; wait $c; wait $d
fi
# March 1981: Strategy Strike after some twenty turns, Number Battle a few steps in, Score 4 with half the grid kept, and
# Volcano's first choice. Small players read the words and colors on the page. The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 107-110 "* ]]; then
  python3 -m http.server 8830 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv25=$!
  trap 'kill $srv25' EXIT
  sleep 1
  U=http://127.0.0.1:8830
  READER="const wait=ms=>new Promise(r=>setTimeout(r,ms)),cv=document.querySelector('#screen'),cx=cv.getContext('2d'),k=cv.width/512,P=CanvasRenderingContext2D.prototype,f=P.fillText;
let said=[];P.fillText=function(s){said.push(s);return f.apply(this,arguments)};
const see=async()=>{said=[];await wait(60);return said.join('|')};
const px=(x,y)=>{const d=cx.getImageData(Math.round(x*k),Math.round(y*k),1,1).data;return d[0]<<16|d[1]<<8|d[2]};
const key=c=>{dispatchEvent(new KeyboardEvent('keydown',{key:c}));dispatchEvent(new KeyboardEvent('keyup',{key:c}))};
const tap=(x,y)=>{const r=cv.getBoundingClientRect(),z=r.width/512;for(const t of ['pointerdown','pointerup'])cv.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*z,clientY:r.top+y*z,bubbles:true,pointerId:1,isPrimary:true}))};
let s=9;const rn=n=>(s=s*48271%2147483647)%n;"
  export READER
  RT_PORT=9571 node tools/rt_shot.mjs $U/strategy-strike/index.html 1024 960 assets/screenshots/107-strategy-strike.png 100 \
    "$(python3 - <<'P'
import json, os
player = "js:(async()=>{" + os.environ["READER"] + """
const cell=c=>tap(4+c%10*40+20,24+Math.floor(c/10)*40+20);let n=0;
while(performance.now()<60000){const t=await see();
 if(t.includes('GO ON (ENTER)')){key('Enter');continue}
 if(t.includes('NOW TAP')){const red=[],up=[];for(let c=0;c<100;c++){const v=px(4+c%10*40+1.5,24+Math.floor(c/10)*40+20);if(v==0xff6050)red.push(c);if(v==0xa0e080)up.push(c)}
  const c=red.length?red[0]:up[0];if(c!==undefined){cell(c);n++;await wait(60)}continue}
 if(t.includes('YOUR TURN.')){if(n>=20)return;cell(40+rn(40))}}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981031;Math.random=()=>0.3"], [50, "2"], [100, "Enter"], [300, "r"], [500, player]]))
P
)" & a=$!
  RT_PORT=9572 node tools/rt_shot.mjs $U/number-battle/index.html 1024 960 assets/screenshots/108-number-battle.png 100 \
    "$(python3 - <<'P'
import json, os
player = "js:(async()=>{" + os.environ["READER"] + """
const K=['ArrowDown','ArrowRight','ArrowDown','ArrowRight','ArrowUp','ArrowUp','ArrowUp','ArrowLeft'];
for(let n=0;performance.now()<60000;){const t=await see();if(!t.includes('TAP A FRAMED'))continue;if(n==K.length)return;key(K[n++]);await wait(150)}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981032;Math.random=()=>0.3"], [50, "3"], [80, "c"], [120, "Enter"], [300, player]]))
P
)" & b=$!
  RT_PORT=9573 node tools/rt_shot.mjs $U/score-4/index.html 1024 960 assets/screenshots/109-score-4.png 20 \
    "$(python3 - <<'P'
import json, os
player = "js:(async()=>{" + os.environ["READER"] + """
while(performance.now()<60000){await wait(30);const all=[...Array(16).keys()],at=all.find(c=>px(24+c%4*72+18,84+Math.floor(c/4)*72+18)==0xffffff);
 const n=all.filter(c=>px(24+c%4*72+8,84+Math.floor(c/4)*72+8)==0x60d8c8).length;
 if(px(30,410)==0x38b0a0){key(' ');await wait(60);continue}
 if(at===undefined)continue;
 if(n<9)key(' ');else if(at>=4){await wait(60);return}}
})()"""
print(json.dumps([[0, "js:Date.now=()=>1981033;Math.random=()=>0.3"], [50, "7"], [100, "Enter"], [500, player]]))
P
)" & c=$!
  RT_PORT=9574 node tools/rt_shot.mjs $U/volcano/index.html 1024 960 assets/screenshots/110-volcano.png 1500 \
    '[[0,"js:Date.now=()=>1981034;Math.random=()=>0.3"],[100,"Enter"]]' & d=$!
  wait $a; wait $b; wait $c; wait $d
fi
# April 1981: Dominoes (Draw) with a grown chain, a Bridge Contractors turn against the computer, Assault IV (Veteran)
# after two battles and a move, and a Skunk turn worth stopping. Small players read the words on the page. The clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 111-114 "* ]]; then
  python3 -m http.server 8831 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv26=$!
  trap 'kill $srv26' EXIT
  sleep 1
  U=http://127.0.0.1:8831
  READER="const wait=ms=>new Promise(r=>setTimeout(r,ms)),P=CanvasRenderingContext2D.prototype,f=P.fillText;
let said=[];P.fillText=function(s){said.push(s);return f.apply(this,arguments)};
const see=async()=>{said=[];await wait(60);return said.join('|')};
const key=c=>{dispatchEvent(new KeyboardEvent('keydown',{key:c}));dispatchEvent(new KeyboardEvent('keyup',{key:c}))};
let n=0,was=false;"
  export READER
  shot() { # port, game, picture, clock, keys, player
    RT_PORT=$1 node tools/rt_shot.mjs "$U/$2/index.html" 1024 960 "assets/screenshots/$3.png" 100 "$(CLOCK=$4 KEYS=$5 PLAYER=$6 python3 - <<'P'
import json, os
e = os.environ
keys = [[0, "js:Date.now=()=>%s;Math.random=()=>0.3" % e["CLOCK"]]]
keys += [[100 + 100 * i, k] for i, k in enumerate(e["KEYS"].split())]
print(json.dumps(keys + [[900, "js:(async()=>{" + e["READER"] + "while(performance.now()<60000){const t=await see();" + e["PLAYER"] + "}})()"]]))
P
)"
  }
  shot 9581 dominoes 111-dominoes 1981041 "2 Enter" \
    "if(t.includes('NEXT HAND')){key('Enter');n=0;continue}
     if(t.includes('DRAW A BONE')){key('d');continue}
     const mine=t.includes('TAP A BONE');if(mine&&!was)n++;was=mine;
     if(!mine)continue;if(n>=7)return;key('ArrowRight');key('Enter');key('r')" & a=$!
  shot 9582 bridge-contractors 112-bridge-contractors 1981042 "Enter" \
    "if(t.includes('CARRY ON')){key('Enter');continue}
     if(!t.includes('BID (ENTER)'))continue;
     if(/TURN [5-9]/.test(t)&&t.includes('SUSPENSION'))return;
     key('n');key('ArrowDown');key('Enter')" & b=$!
  shot 9583 assault-iv 113-assault-iv 1981043 "2 Enter" \
    "if(/DAY 3/.test(t)&&t.includes('HOLD')){for(const k of 'x53')key(k);await wait(1500);return}
     key('Enter');await wait(300)" & c=$!
  shot 9584 skunk 114-skunk 1981044 "Enter" \
    "if(!t.includes('ROLL'))continue;const m=/KEEP (\\d+)/.exec(t);
     if(m&&+m[1]>=14){if(n>=1)return;n++;key('Enter')}else key(' ');await wait(700)" & d=$!
  wait $a; wait $b; wait $c; wait $d
fi
# May 1981: Orienteering with two markers found and the third measured, a Dairy Farming summer in its second year,
# an Invader from Ceres swoop and a Bombardment round with blasts up. Small players work the pages; the clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 115-118 "* ]]; then
  python3 -m http.server 8832 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv27=$!
  trap 'kill $srv27' EXIT
  sleep 1
  U=http://127.0.0.1:8832
  READER="const wait=ms=>new Promise(r=>setTimeout(r,ms)),P=CanvasRenderingContext2D.prototype,f=P.fillText,fr=P.fillRect;
let said=[],dots=[];P.fillText=function(s){said.push(s);return f.apply(this,arguments)};
P.fillRect=function(x,y,w,h){if(w==4&&h==4&&this.fillStyle!='#80e8b0')dots.push([x+2,y+2]);return fr.apply(this,arguments)};
const see=async(ms=60)=>{said=[];await wait(ms);return said.join('|')};
const ev=(t,c)=>dispatchEvent(new KeyboardEvent(t,{key:c}));
const key=c=>{ev('keydown',c);ev('keyup',c)};
const tap=(x,y)=>{const c=document.getElementById('screen'),r=c.getBoundingClientRect();for(const t of ['pointerdown','pointerup'])c.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*r.width/512,clientY:r.top+y*r.height/480,pointerId:1,bubbles:true}))};
let n=0;"
  export READER
  shot() { # port, game, picture, clock, keys, player
    RT_PORT=$1 node tools/rt_shot.mjs "$U/$2/index.html" 1024 960 "assets/screenshots/$3.png" 60 "$(CLOCK=$4 KEYS=$5 PLAYER=$6 python3 - <<'P'
import json, os
e = os.environ
keys = [[0, "js:Date.now=()=>%s;Math.random=()=>0.3" % e["CLOCK"]]]
keys += [[100 + 100 * i, k] for i, k in enumerate(e["KEYS"].split())]
print(json.dumps(keys + [[900, "js:(async()=>{" + e["READER"] + "while(performance.now()<50000){" + e["PLAYER"] + "}})()"]]))
P
)"
  }
  shot 9585 orienteering 115-orienteering 1981051 "1 Enter" \
    "const t=await see(700);if(t.includes('STOP'))continue;
     if(t.includes('FIND MARKER 3')){key('n');await wait(300);return}
     if(n++)key('p');key('n');key('Enter')" & a=$!
  shot 9586 dairy-farming 116-dairy-farming 1981052 "1 Enter" \
    "for(let m=0;m<14;m++){key('f');key('a');for(const b of '12345'){key(b);for(let i=0;i<3;i++)key('ArrowRight');key('Enter')}
     key('a');if(m%2==0)key('1');if(m%7==3)key('2');if(m%9==4)key('3');key('f');key('Enter')}
     await wait(1300);return" & b=$!
  shot 9587 invader-from-ceres 117-invader-from-ceres 1981053 "2 Enter" \
    "ev('keydown',' ');for(const [k,ms] of [['ArrowLeft',900],['ArrowRight',1700],['ArrowLeft',1300],['ArrowRight',800]]){ev('keydown',k);await wait(ms);ev('keyup',k)}return" & c=$!
  shot 9588 bombardment 118-bombardment 1981054 "Enter" \
    "dots=[];await see(40);const p=dots;dots=[];const t0=performance.now();const t=await see(110);const q=dots.slice(-12),dt=(performance.now()-t0)/1000;
     if(t.includes('IS OVER'))continue;let shots=0;
     for(const a of p.slice(-12)){const b=q.filter(b=>b[1]<a[1]&&Math.hypot(a[0]-b[0],a[1]-b[1])<14).pop();
       if(!b||b[1]>330||b[1]<110||shots>1)continue;tap(b[0]+(b[0]-a[0])/dt*0.5,Math.max(80,b[1]+(b[1]-a[1])/dt*0.5));shots++}
     if(shots){await wait(450);if(/ROUND [3-9]/.test(t)&&(shots>1||n++>6))return;await wait(450)}" & d=$!
  wait $a; wait $b; wait $c; wait $d
fi

# June 1981: a foe in the Catacombs with the map filling in, a cave of Bats with the first ones gone, a Math Decathlon magic square
# and a Divide and Conquer wave coming apart. Small players work the pages; the clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 119-122 "* ]]; then
  python3 -m http.server 8833 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv28=$!
  trap 'kill $srv28' EXIT
  sleep 1
  U=http://127.0.0.1:8833
  READER="const wait=ms=>new Promise(r=>setTimeout(r,ms)),P=CanvasRenderingContext2D.prototype,f=P.fillText,fr=P.fillRect;
let said=[],dots=[];P.fillText=function(s){said.push(s);return f.apply(this,arguments)};
P.fillRect=function(x,y,w,h){if(w==4&&h==4&&this.fillStyle!='#80e8b0')dots.push([x+2,y+2]);return fr.apply(this,arguments)};
const see=async(ms=60)=>{said=[];await wait(ms);return said.join('|')};
const ev=(t,c)=>dispatchEvent(new KeyboardEvent(t,{key:c}));
const key=c=>{ev('keydown',c);ev('keyup',c)};
const tap=(x,y)=>{const c=document.getElementById('screen'),r=c.getBoundingClientRect();for(const t of ['pointerdown','pointerup'])c.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*r.width/512,clientY:r.top+y*r.height/480,pointerId:1,bubbles:true}))};
let n=0;"
  export READER
  shot() { # port, game, picture, clock, keys, player
    RT_PORT=$1 node tools/rt_shot.mjs "$U/$2/index.html" 1024 960 "assets/screenshots/$3.png" 60 "$(CLOCK=$4 KEYS=$5 PLAYER=$6 python3 - <<'P'
import json, os
e = os.environ
keys = [[0, "js:Date.now=()=>%s;Math.random=()=>0.3" % e["CLOCK"]]]
keys += [[100 + 100 * i, k] for i, k in enumerate(e["KEYS"].split())]
print(json.dumps(keys + [[900, "js:(async()=>{" + e["READER"] + "while(performance.now()<50000){" + e["PLAYER"] + "}})()"]]))
P
)"
  }
  shot 9589 catacombs 119-catacombs 1981061 "Enter" \
    "const room=r=>{for(const c of String(r))key(c);key('Enter')};
     for(let i=0;i<60;i++){room((i*37+n*11)%60);for(const c of 'fffctd')key(c);
       const t=await see(40);if(/R\\. I\\. P|YOU ARE OUT/.test(t)){await wait(900);key('Enter');continue}
       if(i>25&&/LEVEL 2.*(TROLL|DEMON|GARGOYLE|OGRE): STR/.test(t)){await wait(400);return}}n++" & a=$!
  shot 9590 bats 120-bats 1981062 "1 Enter" \
    "key('S');await wait(220);if(/BATS LEFT [1-5]/.test(await see(50)))return" & b=$!
  shot 9591 math-decathlon 121-math-decathlon 1981063 "" \
    "tap(394,190);await wait(80);tap(394,190);await wait(80);key('o');await wait(80);tap(380,245);await wait(80);key('Enter');await wait(80);key('1');key('2');await wait(300);return" & c=$!
  shot 9592 divide-and-conquer 122-divide-and-conquer 1981064 "2 Enter" \
    "ev('keydown',' ');for(const [k,ms] of [['ArrowLeft',700],['ArrowRight',1500],['ArrowLeft',1400],['ArrowRight',1300],['ArrowLeft',900],['ArrowRight',1200],['ArrowLeft',1500]]){ev('keydown',k);await wait(ms);ev('keyup',k);await wait(900)}return" & d=$!
  wait $a; wait $b; wait $c; wait $d
fi

# July 1981: a Volleyball serve on its way, a Word Wars round with the columns filling up, Spacelander coming down on a pad and a
# sailing boat drawn with the Microdrafter. Small players work the pages; the clock and the dice are fixed.
if [ $# -eq 0 ] || [[ " $* " == *" 123-126 "* ]]; then
  python3 -m http.server 8834 -d "${SHOTS_WEB:-build/web}" >/dev/null 2>&1 & srv29=$!
  trap 'kill $srv29' EXIT
  sleep 1
  U=http://127.0.0.1:8834
  TOOLS='const wait=ms=>new Promise(r=>setTimeout(r,ms));
const ev=(t,k)=>dispatchEvent(new KeyboardEvent(t,{key:k})),key=k=>{ev("keydown",k);ev("keyup",k)};
const c=document.getElementById("screen"),pt=(t,x,y)=>{const r=c.getBoundingClientRect();c.dispatchEvent(new PointerEvent(t,{clientX:r.left+x*r.width/512,clientY:r.top+y*r.height/480,pointerId:1,bubbles:true}))};
const tap=(x,y)=>{pt("pointerdown",x,y);pt("pointerup",x,y)};'
  export TOOLS
  shot() { # port, game, picture, clock, player
    RT_PORT=$1 node tools/rt_shot.mjs "$U/$2/index.html" 1024 960 "assets/screenshots/$3.png" 40 "$(CLOCK=$4 PLAYER=$5 python3 - <<'P'
import json, os
e = os.environ
print(json.dumps([[0, "js:Date.now=()=>%s;Math.random=()=>0.3" % e["CLOCK"]], [100, "js:(async()=>{" + e["TOOLS"] + e["PLAYER"] + "})()"]]))
P
)"
  }
  shot 9593 volleyball 123-volleyball 1981071 \
    'key("Enter");await wait(900);ev("keydown"," ");await wait(450);ev("keyup"," ");await wait(750)' & a=$!
  shot 9594 word-wars 124-word-wars 1981072 \
    'let T=[];const F=CanvasRenderingContext2D.prototype.fillText;CanvasRenderingContext2D.prototype.fillText=function(s,x,y){T.push([s,x,y]);return F.apply(this,arguments)};
     key("Enter");await wait(200);key("Enter");await wait(300);T=[];await wait(80);
     const m=new Map();for(const [s,x,y] of T)if(s.length==1&&s>="A"&&s<="Z"&&y>=92&&y<186)m.set(x+","+y,s);
     const roll=[...m.values()].join("").toLowerCase();
     const b=new TextDecoder("latin1").decode(await(await fetch("game.wasm")).arrayBuffer());
     const list=b.slice(b.indexOf("aardvark"),b.indexOf("\nzoos")+5).split("\n");
     const fit=w=>{const a=[...roll];return [...w].every(q=>{const i=a.indexOf(q);if(i<0)return false;a.splice(i,1);return true})};
     const want={4:4,5:5,6:3,7:2,8:1};
     for(const n in want){const l=list.filter(w=>w.length==n&&fit(w));for(let i=0;i<want[n];i++){for(const q of l[Math.floor((i+.5)*l.length/want[n])])key(q);key("Enter");await wait(30)}}
     await wait(200)' & b=$!
  shot 9595 spacelander 125-spacelander 1981073 \
    'let fr=null,cur=null,T=[];const P=CanvasRenderingContext2D.prototype,R=P.fillRect,F=P.fillText;
     P.fillText=function(s){T.push(s);return F.apply(this,arguments)};
     P.fillRect=function(x,y,w,h){const s=this.fillStyle;if(s=="#080818"&&w==512){fr=cur;cur={pads:[]}}
       if(cur){if(s=="#50c8ff"&&y>40&&w>10||(s=="#70e090"||s=="#f6c040")&&y>40&&w>15&&cur.pads.length<5&&!cur.dome)cur.pads.push([x,y,w,h]);if(s=="#80d0f0")cur.dome=[x,y,w,h]}
       return R.apply(this,arguments)};
     const held={},set=(k,d)=>{if(held[k]!=d){held[k]=d;ev(d?"keydown":"keyup",k)}};
     const fly=async(i,ms,half)=>{const t0=performance.now();let px,py,at,vx=0,vy=0;T=[];
       while(performance.now()-t0<ms){await new Promise(r=>requestAnimationFrame(r));const f=fr;
         if(T.some(s=>/^(LANDED|FUEL:|CRASHED|\d+, AND)/.test(s)))break;
         if(!f||!f.dome||f.pads.length<5)continue;
         const u=f.dome[2]/1.4,p=f.pads[i];let dx=(p[0]+p[2]/2-f.dome[0]-f.dome[2]/2)/u;const dy=(p[1]-f.dome[1]-4.6*u)/u;if(dx>80)dx-=160;if(dx<-80)dx+=160;
         const now=performance.now();if(!at){px=dx;py=dy;at=now}else if(now-at>40){vx=-(dx-px)/(now-at)*62.5;vy=-(dy-py)/(now-at)*62.5;px=dx;py=dy;at=now}
         const over=Math.abs(dx)<1.2,wx=Math.max(-.8,Math.min(.8,dx*.05));set("ArrowRight",vx<wx-.06);set("ArrowLeft",vx>wx+.06);
         let fall=Math.max(-.4,Math.min(.8,(over?dy:dy-[69,56,74,50,73][i]+24)*.04));if(over)fall=Math.max(fall,.35);set("ArrowUp",vy>fall);
         if(half&&dy<half)return}
       for(const k in held)set(k,false)};
     key("Enter");await wait(300);await fly(2,16000);await wait(2600);await fly(4,16000,16)' & c=$!
  shot 9596 microdrafter 126-microdrafter 1981074 \
    'const X=x=>5+x*2,Y=y=>395-y*2;let E=[166,120];
     const dot=(x,y)=>tap(X(x),Y(y)),drag=(...p)=>{pt("pointerdown",X(p[0]),Y(p[1]));for(let i=2;i<p.length;i+=2)for(let k=1;k<=8;k++)pt("pointermove",X(p[i-2]+(p[i]-p[i-2])*k/8),Y(p[i-1]+(p[i+1]-p[i-1])*k/8));pt("pointerup",0,0)};
     const line=(a,b,c,d)=>{key("p");drag(...E,a,b);key("p");drag(a,b,c,d);E=[c,d];key("d")};
     const tool=async x=>{await wait(50);tap(x,12);await wait(50)},fill=async(k,x,y)=>{await tool(360);key(k);dot(x,y);await wait(50)};
     key("Enter");await wait(60);await tool(50);key("d");drag(126,92,190,140);key("8");drag(190+40*Math.cos(Math.PI/6),160,215,140);key("o");await fill("8",190,140);
     await tool(160);key("6");line(0,40,251,40);await fill("6",10,10);
     await tool(160);key("7");line(40,46,130,46);line(130,46,112,26);line(112,26,58,26);line(58,26,40,46);await fill("5",85,34);
     await tool(160);key("4");line(84,47,84,128);line(84,128,126,56);line(126,56,84,56);line(80,120,48,56);line(48,56,80,56);line(80,56,80,120);await fill("4",95,70);await fill("2",72,62);await tool(50);await wait(100)' & d=$!
  wait $a; wait $b; wait $c; wait $d
fi
