#!/bin/bash
# App Store 用のスクリーンショットを撮る。
#   tool/store_screenshots.sh <シミュレータの UDID> <出力フォルダ>
# integration_test/store_screenshots_test.dart が場面ごとに出す `SHOT|<名前>` を見て、
# そのときの画面を `xcrun simctl io` で撮る。iPad の横向きは SHOT_LANDSCAPE=true。画面が2つある端末は SHOT_DISPLAYS で画面を選ぶ。時計は 9:41、電池は満タンに見せる。
set -u
udid="$1"
out="$2"
mkdir -p "$out"
cd "$(dirname "$0")/.."

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" >/dev/null
xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged \
  --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3
# iPad はステータスバーにアプリの名前が出るので、撮るあいだだけ開発用の名前を本番の「osmPod」にする。
proj=ios/Runner.xcodeproj/project.pbxproj
backup="$(mktemp)"
cp "$proj" "$backup"
trap 'cp "$backup" "$proj"; rm -f "$backup"; xcrun simctl status_bar "$udid" clear' EXIT
sed -i '' 's/OSM_DISPLAY_NAME = "osmPod Dev";/OSM_DISPLAY_NAME = osmPod;/' "$proj"

log="$out/run.log"
: > "$log"
flutter test integration_test/store_screenshots_test.dart -d "$udid" \
  --dart-define=SHOT_LANDSCAPE="${SHOT_LANDSCAPE:-false}" > "$log" 2>&1 &
test_pid=$!

# テストが終わるまで、新しく出た合図を撮る（テストが落ちても抜ける）。
taken=""
while :; do
  alive=1
  kill -0 "$test_pid" 2>/dev/null || alive=0
  for name in $(grep -o 'SHOT|[A-Za-z0-9_-]*' "$log" | cut -d'|' -f2); do
    case " $taken " in *" $name "*) continue ;; esac
    sleep 1
    if [ -n "${SHOT_DISPLAYS:-}" ]; then
      # 画面が2つある端末（iPhone Duo）は、画面ごとに撮る。例: SHOT_DISPLAYS="1 3"
      for d in $SHOT_DISPLAYS; do
        xcrun simctl io "$udid" screenshot --display="$d" "$out/$name-d$d.png" \
          >/dev/null 2>&1 && echo "shot $name (display $d)"
      done
    else
      xcrun simctl io "$udid" screenshot "$out/$name.png" >/dev/null 2>&1 &&
        echo "shot $name"
    fi
    taken="$taken $name"
  done
  [ "$alive" = 0 ] && break
  sleep 0.5
done
wait "$test_pid"
status=$?
# 横向きでも simctl は縦の向きのまま撮るので、横長に回す（画面の上が左に来ている）。
if [ "${SHOT_LANDSCAPE:-false}" = true ]; then
  for f in "$out"/*.png; do
    w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}')
    h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/{print $2}')
    [ "$w" -lt "$h" ] && sips -r 90 "$f" >/dev/null
  done
fi
tail -2 "$log"
exit $status
