# TODO: hover-iconen (v1.2.0)

Doel: met een controller hetzelfde icoon zien als met de muis (kruid, pikhouweel, repair, mail, ...)
wanneer je iets aankijkt. Je zet het per soort aan of uit met een checkbox, los van of de dot zelf
aan of uit staat.

Spelregel: we bouwen dit zelf, vanuit de WoW-API. We openen de code van GQOF niet en nemen er niets
uit over (code, teksten, plaatjes). Een regel "geïnspireerd door GQOF" in de README mag, maar hoeft niet.

Stand 2026-12-10: de code is geschreven en getest tegen een nagebootste WoW-API (66 + 6 controles).
De functie staat standaard uit. Alles wat het echte spel nodig heeft, staat hieronder nog open.

## Eerst: in het spel testen (WoW Forever 1.60.1)

- [ ] `/reload`, dan `/dot probe` en de uitvoer bewaren (staat ook in `ControllerDotDB.lastProbe`):
  - [ ] `SetUnitCursorTexture: available`?
  - [ ] `PLAYER_SOFT_INTERACT_CHANGED: available`? (zo niet: de addon pollt, werkt ook)
  - [ ] `softinteract: guid=...` als je iets aankijkt?
  - [ ] Waarden van de CVars `SoftTargetInteract*` / `SoftTargetIcon*`
- [ ] `/dot probe watch` aan, en kijk achter elkaar naar: kruid, ertsader, mailbox, repair-NPC,
      verkoper, trainer, flight master, quest-object, questgever (! en ?), lootbaar lijk, kist,
      deur/hendel, gewone NPC. Noteer per regel de `cursor=`-waarde en het herkende soort.
  - [ ] Is `cursor=` een pad (tekst) of een getal (file ID)?
  - [ ] Getal: vul `FILEID_CATEGORY` in `ControllerDot.lua` met die getallen.
  - [ ] Pad met "unknown": voeg een patroon toe aan `TEXTURE_PATTERNS`.
  - [ ] Krijg je op afstand een grijze variant ("Unable..." / ander getal)?
- [ ] `/dot icons on` en de checklist hieronder doorlopen.

## In-game checklist

- [ ] Elk soort uit de lijst hierboven toont het juiste icoon, en verdwijnt als je wegkijkt.
- [ ] Checkbox per soort uit: dat icoon komt niet meer.
- [ ] "Hide the dot while an icon shows" aan/uit doet wat het zegt.
- [ ] "Only in range": geen grijze iconen; dichterbij lopen laat het icoon verschijnen.
- [ ] "No icons in combat" werkt, en na combat komen ze terug.
- [ ] Dot helemaal uit (`/dot off`): iconen werken nog.
- [ ] Muis-modus: geen icoon. Terug naar controller: icoon komt terug.
- [ ] Kruid plukken / ader leeghalen: icoon verdwijnt meteen.
- [ ] Taxi, voertuig, dood: geen icoon.
- [ ] Icoon staat netjes in het midden van de reticle, ook bij grootte 16 en 64.
- [ ] `/dot`-venster (nu twee kolommen, 576 px breed) en Options > AddOns > Controller Dot >
      Hover icons zien er goed uit; niets overlapt.
- [ ] Geen merkbare lag (`/dot debug` laat de staat zien).
- [ ] Werkt het samen met GQOF? Zo nee: mapnaam van GQOF opzoeken in de AddOns-lijst en
      toevoegen aan `CONFLICTS` (alleen waarschuwen als onze hover-iconen aan staan).

## Daarna: uitbrengen

- [ ] Screenshots maken voor `media/` en de README.
- [ ] Commit, tag `v1.2.0`, controleren dat de release-workflow en CurseForge goed gaan.

## Gedaan (code, nog niet in het spel getest)

- [x] `/dot probe` en `/dot probe watch` om uit te zoeken wat de client kan.
- [x] Herkenning via het cursorplaatje van het spel (`SetUnitCursorTexture`), met
      `TEXTURE_PATTERNS` voor paden en `FILEID_CATEGORY` voor file IDs.
- [x] 12 soorten: kruid, erts, quest-object, questgever, loot, mail, repair, verkoper, trainer,
      flight master, praten (NPC), overige objecten. Onbekend plaatje: geen icoon.
- [x] Eigen icoonframe onder `UIParent`, verankerd op het midden van de reticle; alleen als het
      spel de reticle toont (controller-modus).
- [x] Bijwerken op `PLAYER_SOFT_INTERACT_CHANGED`, plus polling (0,1 s) alleen zolang er iets
      onder de reticle is. Zonder het event: polling zolang de functie aan staat.
      Zonder `SetUnitCursorTexture`: helemaal geen polling, wel een waarschuwing.
- [x] Opties: hoofdschakelaar (standaard uit), dot verbergen tijdens icoon (standaard aan),
      alleen binnen bereik, geen iconen in combat, icoongrootte 16-64 px, checkbox per soort.
- [x] Geen icoon als je dood bent, op een taxi zit of in een voertuig.
- [x] Reset spaart nog steeds `hidden` en zet de icoon-instellingen terug.
- [x] Tweede kolom in het `/dot`-venster en een subpagina "Hover icons" in het Blizzard-menu.
- [x] Slash: `/dot icons on|off`, `/dot probe [watch]`; `/dot help` en `/dot debug` bijgewerkt.
- [x] README bijgewerkt.

## Later misschien

- [ ] Iconen op afstand ook voor objecten die soft interact niet oppakt (veel meer werk).
- [ ] Opacity voor het icoon.
- [ ] Profielen per karakter, ring-vorm, aparte opacity in combat (over uit 1.1.0).
