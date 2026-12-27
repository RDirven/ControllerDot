# Testlijst hover-iconen (in het spel)

Doel: kijken of de hover-iconen en `/dot probe` werken in WoW Forever 1.60.1 voordat we `v1.2.0` uitbrengen.
Vink af wat klopt en schrijf bij wat niet klopt wat je zag. Plak de probe-uitvoer daarna in de chat met Claude.

## 0. Installeren op de andere pc

- [ ] Sluit WoW af (of doe straks `/reload` na het installeren).
- [ ] Haal de nieuwste code van GitHub (`main`, commit `d9fdeef` of nieuwer):
  - met git: `git clone https://github.com/RDirven/ControllerDot` in de map `Interface\AddOns`, of
  - zonder git: op GitHub "Code > Download ZIP", uitpakken, en de map hernoemen van
    `ControllerDot-main` naar `ControllerDot`.
- [ ] Controleer: `World of Warcraft\_<versie>_\Interface\AddOns\ControllerDot\ControllerDot.toc` bestaat.
- [ ] Staat de CurseForge-versie (1.1.0) er ook? Die map wordt hiermee overschreven; dat is goed.
- [ ] Start WoW, kijk in het AddOns-menu of "Controller Dot Customizer" aan staat.
      De versie kan als `@project-version@` getoond worden; dat is normaal bij een git-versie.
- [ ] Zet controller-modus aan.

## 1. Probe: wat ondersteunt de client? (belangrijkst)

- [ ] Typ `/dot probe` terwijl je nergens naar kijkt. Noteer:
  - `SetUnitCursorTexture:` available / MISSING → ____
  - `PLAYER_SOFT_INTERACT_CHANGED:` available / MISSING → ____
  - CVar-waarden → ____
- [ ] Ga voor een kruid of ertsader staan en typ nog eens `/dot probe`.
  - `softinteract: guid=...` gevuld? → ____
  - `cursor texture=` een pad (tekst) of een getal? → ____
- [ ] Typ `/dot probe watch` en kijk achter elkaar naar de dingen hieronder.
      Noteer per regel wat er achter `cursor=` en achter `->` staat.

| Object | `cursor=` | `->` (soort) | Klopt? |
| --- | --- | --- | --- |
| Kruid dichtbij | | | |
| Kruid ver weg (grijs?) | | | |
| Ertsader | | | |
| Mailbox | | | |
| Repair-NPC | | | |
| Verkoper | | | |
| Trainer | | | |
| Flight master | | | |
| Quest-object | | | |
| Questgever met ! | | | |
| Questgever met ? | | | |
| Lootbaar lijk | | | |
| Kist | | | |
| Deur of hendel | | | |
| Gewone NPC (praten) | | | |

- [ ] Typ `/dot probe watch` opnieuw om het uit te zetten.
- [ ] Doe `/reload`, zodat de uitvoer in `WTF\Account\<account>\SavedVariables\ControllerDot.lua`
      komt (`lastProbe`). Dat bestand kun je ook naar Claude sturen.

Als `SetUnitCursorTexture` MISSING is, of `cursor=` overal `nil` is, werken de iconen niet op deze
client. Stop dan hier en stuur de uitvoer: dan zoeken we een andere aanpak.

## 2. Iconen aan

- [ ] `/dot on` (dot zichtbaar) en `/dot icons on`.
- [ ] Kijk naar een kruid: icoon verschijnt in het midden en de dot verdwijnt.
- [ ] Kijk weg: icoon weg, dot terug.
- [ ] Loop alle objecten uit de tabel langs: komt het juiste icoon? (Bij "unknown" in de probe
      komt er bewust geen icoon.)
- [ ] Kruid plukken / ader leeghalen: icoon verdwijnt meteen.

## 3. Opties (in `/dot`, rechterkolom)

- [ ] Checkbox "Herbs" uit: geen icoon meer bij kruiden; andere soorten nog wel. Daarna weer aan.
- [ ] "Hide the dot while an icon shows" uit: dot en icoon tegelijk zichtbaar.
- [ ] "Only in range" aan: geen grijs icoon op afstand; dichterbij lopen laat het verschijnen.
- [ ] "No icons in combat" aan: in gevecht geen iconen, na het gevecht weer wel.
- [ ] Schuif "Icon size" naar 16 en naar 64: icoon blijft netjes in het midden.
- [ ] `/dot off` (dot helemaal uit): iconen werken nog steeds.

## 4. Situaties

- [ ] Wissel naar muis-modus: geen icoon. Terug naar controller: icoon komt terug.
- [ ] Op een flight path: geen icoon.
- [ ] Dood (voor je released): geen icoon.
- [ ] In een voertuig (als dat kan): geen icoon.
- [ ] Merkbare lag of haperingen? → ____

## 5. Uiterlijk

- [ ] `/dot`-venster: twee kolommen, niets overlapt, alles leesbaar.
- [ ] Options > AddOns > Controller Dot: de dot-pagina ziet er goed uit.
- [ ] Options > AddOns > Controller Dot > Hover icons: subpagina bestaat en ziet er goed uit.
- [ ] Defaults-knop: instellingen terug, maar "Turn reticle off" blijft zoals hij stond.

## 6. Samen met andere addons

- [ ] Is GQOF geïnstalleerd? Zo ja: werkt alles nog als beide aan staan? → ____
- [ ] Mapnaam van GQOF in de AddOns-map: ____ (voor de conflictwaarschuwing)

## 7. Klaar

- [ ] `/dot debug` uitvoeren en `/reload` (komt in `lastDebug`).
- [ ] Stuur Claude: de ingevulde tabel, de probe-uitvoer, en wat niet klopte.
- [ ] Screenshots maken van het icoon en het `/dot`-venster voor `media/`.
