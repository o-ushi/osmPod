# osmPod

Flutter 化の実装は `docs/flutter-port-instructions.md` に従う。

- ステップを飛ばさない。前のステップの合格条件を満たすまで次へ進まない。
- Swift 版のソースは参照専用。この作業では書き換えない。
- 見た目は Swift 版に合わせ、アイコンは既存の `AppIcon.appiconset/appstore.png` を流用する。
- ゾンビ機能は移植しない。同じ処理は共有関数にまとめる。
- 再生の正は1系統。Now Playing を Flutter の音声パッケージで作り直さない。
- 進捗は `docs/flutter-port-progress.md` に書く。
