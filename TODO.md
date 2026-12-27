# TODO: hover-iconen (v1.2.0)

Doel: met een controller hetzelfde icoon zien als met de muis (kruid, pikhouweel, repair, mail, ...)
wanneer je iets aankijkt. Je zet het per soort aan of uit met een checkbox, los van of de dot zelf
aan of uit staat.

Spelregel: we bouwen dit zelf, vanuit de WoW-API. We openen de code van GQOF niet en nemen er niets
uit over (code, teksten, plaatjes). Een regel "geïnspireerd door GQOF" in de README mag, maar hoeft niet.

Stand 2026-12-10: de code is geschreven en getest tegen een nagebootste WoW-API (66 + 6 controles).
De functie staat standaard uit. Alles wat het echte spel nodig heeft, staat hieronder nog open.

## Eerst: in het spel testen

- [ ] Testlijst in [TESTLIST.md](TESTLIST.md) doorlopen en de uitvoer naar Claude sturen.
- [ ] Op basis daarvan `FILEID_CATEGORY` / `TEXTURE_PATTERNS` aanvullen en wat niet klopte fixen.
- [ ] GQOF-mapnaam toevoegen aan `CONFLICTS` als die samen problemen geven.
- [ ] Nieuw sinds 2026-12-23, staat nog niet in TESTLIST.md:
  - [ ] `/dot`-venster (nu 576 x 514 px): niets overlapt.
  - [ ] Vorm "Ring": rond en scherp, ook bij grootte 3 en 40, met dikke lijn en met outline.
  - [ ] "Other opacity in combat": verandert bij begin van combat en komt daarna terug.
  - [ ] "Icon opacity" maakt alleen het icoon doorzichtig.
  - [ ] "This character": eigen instellingen blijven na `/reload`; een ander karakter houdt de gedeelde.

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
- [x] Ring-vorm (`Textures/Ring1-7.tga`), icoon-opacity, aparte opacity in combat, en eigen
      instellingen per karakter (`ControllerDotCharDB`, `/dot char on|off`). Gedraaid tegen een
      nagebootste WoW-API.

## Later misschien

- [ ] Iconen op afstand ook voor objecten die soft interact niet oppakt (veel meer werk).
(Icoon-opacity, instellingen per karakter, ring-vorm en opacity in combat zijn op 2026-12-23 gebouwd.)
