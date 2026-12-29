[[English|Farm-Biosecurity]] · **Deutsch**

<img src="https://raw.githubusercontent.com/paulbuettner/FS25-AgriSystems/main/Documentation/images/logo_biosecurity.png" width="128" alt="Hof-Biosicherheit">

Jeder Stall hat seinen eigenen Zustand. Alle Zeiten auf dieser Seite sind Spielstunden.

## Schmutz

![Schmutztexturen](https://raw.githubusercontent.com/paulbuettner/FS25-AgriSystems/main/Documentation/images/dirt_textures.png)

- **Stall:** Die Verschmutzung steigt um etwa 0,3 Punkte je Stunde, ab 50 Tieren um 0,6. Mist, Schlamm, Stroh und Pfützen breiten sich auf dem Boden aus. Bei 50 % bekommst du eine Meldung.
- **Tiere:** Jedes Tier verdreckt unterschiedlich schnell, auf schmutzigem Boden schneller. Ob man es sieht, hängt vom Tiermodell ab.
- Schmutz hilft Krankheiten bei der Ausbreitung. Ein stark vernachlässigter Stall kann auch selbst eine auslösen.

## Reinigen

| Was | Womit | Kosten |
|---|---|---|
| Einzelnes Tier | Pferdebürste oder Hochdruckreiniger | Kostenlos |
| Stallboden | Hochdruckreiniger auf die Flecken, oder mit einer Schaufel darüberfahren | Kostenlos |
| Ganzer Stall | „Stall reinigen“ im Menü, entfernt 90 % des Schmutzes | 150 |
| Keime | „Desinfizieren“ im Menü, entfernt nach einer Stunde 85 % der Keimbelastung | 250 |

**Erst reinigen, dann desinfizieren.** Das Desinfektionsmittel wirkt nur, wenn der Stall höchstens 20 % verschmutzt ist.

## Krankheiten

| Krankheit | Angesteckt, unsichtbar | Krank und ansteckend | In Genesung |
|---|---|---|---|
| Atemwege | 24 Std. | 120 Std. | 72 Std. |
| Verdauung | 18 Std. | 96 Std. | 72 Std. |
| Allgemein | 24 Std. | 96 Std. | 72 Std. |

- Eine Tierart, die neu in einen Stall kommt, bringt in etwa 1 von 10 Fällen eine Krankheit mit.
- Kranke Tiere stecken andere an und hinterlassen Keime im Stall.
- Nach der Genesung ist ein Tier 360 Stunden (15 Tage) immun.
- **Je kränker ein Tier, desto weniger Milch, Eier und Wolle gibt es,** ab 50 % Schweregrad gar nichts. Mist und Gülle bleiben. Das Menü zeigt den Ausfall.
- **Schwer kranke Tiere bekommen keinen Nachwuchs** (ab 30 % Schweregrad).
- **Tiere können sterben**, und zwar in der zweiten Hälfte einer Krankheit, die niemand behandelt. Schmutzige Tiere sind stärker gefährdet.
- **Gruppe behandeln** kostet 25 je ansteckendem Tier. Die Tiere stecken dann keine anderen mehr an und genesen schneller.

## Tierarzt, tote Tiere und Stallprotokoll

- Bei kranken Tieren steht erst „Ursache unbekannt“. **Tierarzt holen** (80) nennt die Krankheit, erst dann kannst du behandeln.
- Gestorbene Tiere bleiben im Stall und erhöhen die Keimbelastung, bis du sie abholen lässt (60 je Tier).
- **Stallprotokoll:** letzter Eintrag in der Auswahl der Tiergruppen. Es zeigt die letzten 8 Ereignisse mit ihren Kosten.

## Stiefelhygiene

Warst du bei Tieren in einem verkeimten Stall, trägst du die Keime in den nächsten. In der Nähe eines Stalls kannst du mit der Aktivieren-Taste die Stiefel desinfizieren.

## Quarantäne

Tierarten, die neu in einen Stall kommen, starten für 48 Stunden in Quarantäne. Du kannst sie auch selbst starten. Zwischen einer Gruppe in Quarantäne und den anderen beträgt das Ansteckungsrisiko nur noch 30 %.

Die Quarantäne endet nicht von allein. Fordere die Freigabe im Menü an. Sie wird erteilt, wenn

1. die Zeit um ist,
2. kein Tier der Gruppe krank ist und
3. Verschmutzung und Keimbelastung jeweils höchstens 30 % betragen.

Ein Pferd, das innerhalb eines Tages von einem Ausritt zurückkommt, muss nicht neu in Quarantäne.

## Biosicherheitswert

Der Wert von 0 bis 100 setzt sich aus Gesundheit (40 %), Stallhygiene (30 %) und Quarantäne (30 %) zusammen.

## Gut zu wissen

- Tiere, die beim Einbau des Mods schon im Stall stehen, gelten als gesund.
- Die Gesundheitswerte des Grundspiels bleiben unverändert.
- In sehr großen Gruppen steht ein simuliertes Tier für mehrere echte. Die Grenze liegt bei 60 je Gruppe.
