[[English|Multiplayer-and-Debug]] · **Deutsch**

## Mehrspieler

Beide Mods sind für den Mehrspielermodus gebaut, das ist aber **noch nicht im Spiel getestet**. Rückmeldungen sind sehr willkommen.

- Alle brauchen dieselbe Version der Mods.
- Der Host bestimmt alle Werte. Alle Spieler sollen dieselben schmutzigen und kranken Tiere, dieselben Dreckflecken und dieselben ausgefallenen Düsen sehen.
- Jeder Spieler trägt die Keime an seinen eigenen Stiefeln.
- Reinigung, Behandlung und neue Düsen bezahlt der Hof, dem das Gerät oder der Stall gehört.
- Nur der Host kann Einstellungen und Debug-Werte ändern. Auf einem dedizierten Server kann sie bisher niemand im Menü ändern.
- Die Spritzenanzeige kann jeder Spieler für sich ein- oder ausschalten.

## Debug-Optionen

Die veröffentlichten Mods haben keine Debug-Optionen. Es gibt sie nur in einem Testbuild: `python3 tools/build_mods.py --debug`.

Auf beiden Menüseiten kann der Host einen Wert auswählen und direkt setzen. Das spart beim Testen stundenlanges Warten.

**Spritzen & Hygiene:** Zustand, Kalibrierung, Düsenverstopfung, Rückstände in Tank, Leitungen und Filtern, Rest eines anderen Mittels, Mittelreste außen, Schaden.

**Hof-Biosicherheit:** Verschmutzung und Keimbelastung des Stalls. Für die ausgewählte Tiergruppe: Schmutz, Anteil kranker Tiere, Gesundheit, Krankheit, Schweregrad, Stunden in der aktuellen Phase und restliche Quarantäne. Außerdem kannst du die Zeit im Stall vorspulen.

> [!WARNING]
> Debug-Werte ändern deinen echten Spielstand.

## Schnell ausprobieren

| Das willst du sehen | Das stellst du ein |
|---|---|
| Ungleichmäßige und ausgefallene Düsen | Düsenverstopfung auf 50 %, dann spritzen |
| Unbehandelte Streifen | Düsenverstopfung auf 60 %, spritzen, dann die Feldkarte prüfen |
| Dreckflecken im Stall | Verschmutzung auf 100 % |
| Einen einzelnen Ausbruch | Anteil kranker Tiere auf 20 %, dann vorspulen |
