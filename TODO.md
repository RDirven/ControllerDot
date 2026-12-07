# TODO: hover-iconen (v1.2.0)

Doel: met een controller hetzelfde icoon zien als met de muis (kruid, pikhouweel, repair, mail, ...)
wanneer je iets aankijkt. Je zet het per soort aan of uit met een checkbox, los van of de dot zelf
aan of uit staat.

Spelregel: we bouwen dit zelf, vanuit de WoW-API. We openen de code van GQOF niet en nemen er niets
uit over (code, teksten, plaatjes). Een regel "geïnspireerd door GQOF" in de README mag, maar hoeft niet.

## Fase 0: uitzoeken wat de client kan (eerst doen, bepaalt de rest)

Alles hieronder is aanname tot het in WoW Forever 1.60.1 getest is.

- [ ] Testcommando `/dot probe` maken dat in de chat print wat je nu aankijkt:
  - [ ] Bestaat de unit `softinteract`? (`UnitExists`, `UnitGUID`, `UnitName`)
  - [ ] Komt het event `PLAYER_SOFT_INTERACT_CHANGED` binnen bij wisselen van object?
  - [ ] Bestaat `SetUnitCursorTexture`, en zet het een plaatje voor `softinteract`?
  - [ ] Welk plaatje (`GetTexture()` / `GetTextureFileID()`) hoort bij welk soort object?
  - [ ] Krijg je een grijze variant op afstand en een gekleurde dichtbij? Zo ja: via welke parameter?
  - [ ] Wat geeft de GUID (`Creature-...` / `GameObject-...`) en het object-ID?
- [ ] Testen bij: kruid, ertsader, mailbox, repair-NPC, verkoper, trainer, flight master,
      quest-object, questgever (! en ?), lootbaar lijk, kist, deur/hendel, gewone NPC.
- [ ] Nagaan of CVars als `SoftTargetIconGameObject` / `SoftTargetIconInteract` bestaan.
      Misschien laat het spel zelf al iconen zien en hoeven we alleen een schakelaar te maken.
- [ ] Bereik van soft interact: welke CVar (`SoftTargetInteractRange`?) en wat is de standaard?
- [ ] Uitkomst noteren in dit bestand en kiezen: plaatje van het spel gebruiken (voorkeur)
      of eigen herkenning.

## Fase 1: soort herkennen

- [ ] Voorkeur: het plaatje dat het spel kiest (via `SetUnitCursorTexture`) omzetten naar een soort
      met een tabel `textuur -> soort`. Werkt in elke taal en we tonen precies wat de muis zou tonen.
- [ ] Terugval als dat niet kan: GUID-type (NPC of object) plus tooltipregel
      ("Requires Herbalism/Mining"). Taalgevoelig, dus alleen als het moet.
- [ ] Soorten: kruid, erts, quest-object, questgever, loot, mail, repair, verkoper, trainer,
      flight master, praten (NPC), overige objecten (kist, deur, hendel, bank).
- [ ] Onbekend plaatje: geen icoon tonen, wel loggen in `/dot probe`.

## Fase 2: tonen

- [ ] Eigen frame onder `UIParent`, niet onder `GamepadReticle`, anders verdwijnt het icoon mee
      als de dot uit staat (die zetten we op alpha 0).
- [ ] Anker op het midden van `GamepadReticle`; alleen tonen als het spel de reticle toont
      (controller-modus), dus niet met de muis.
- [ ] Bijwerken op `PLAYER_SOFT_INTERACT_CHANGED`. Grijs/gekleurd hangt van afstand af, dus
      zolang er een doel is een OnUpdate met interval (~0,1 s), en die stoppen zonder doel.
- [ ] Optie "Verberg de dot zolang er een icoon is", standaard aan (net als de muiscursor).
- [ ] Optie "Alleen binnen bereik" (geen grijze iconen op afstand), standaard uit.
- [ ] Optie "Geen iconen in combat", standaard uit.
- [ ] Schuif voor icoongrootte (bijv. 16-64 px) en eventueel opacity.
- [ ] Werkt in combat: alleen `SetAlpha`/`SetTexture` op eigen frames, niets beschermds.

## Fase 3: instellingen

- [ ] Nieuwe db-sleutels met defaults: hoofdschakelaar `hoverIcons` (standaard uit, opt-in),
      `iconSize`, `iconHideDot`, `iconInRangeOnly`, `iconHideInCombat`, en per soort een boolean
      (standaard aan).
- [ ] `ResetSettings` blijft `hidden` sparen; checken dat de nieuwe sleutels mee resetten.
- [ ] Het `/dot`-venster is al 444 px hoog: tweede kolom of een tab "Hover icons".
- [ ] In het Blizzard-menu een subpagina (`Settings.RegisterCanvasLayoutSubcategory`) met
      terugval voor de oude `InterfaceOptions`-API.
- [ ] Slash: `/dot icons on|off`, `/dot probe`; `/dot help` en `/dot debug` bijwerken.

## Fase 4: randgevallen

- [ ] GQOF tegelijk aan: welke mapnaam heeft die addon? Zo ja, toevoegen aan `CONFLICTS`,
      maar alleen waarschuwen als onze hover-iconen aan staan.
- [ ] Op een taxi, in een voertuig, dood, in een cutscene: geen icoon.
- [ ] Wisselen tussen muis en controller (`GAME_PAD_ACTIVE_CHANGED`): icoon direct weg/terug.
- [ ] Doel verdwijnt (kruid geplukt, ader leeg): icoon moet meteen weg.
- [ ] Prestatie: geen OnUpdate zonder doel; tabellen niet per frame aanmaken.

## Fase 5: testen en uitbrengen

- [ ] Mock-test (zoals bij 1.1.0) uitbreiden met softinteract, event en textuurtabel.
- [ ] In-game checklist: alle soorten uit fase 0, binnen/buiten bereik, in combat,
      dot aan en uit, muismodus.
- [ ] README: functie, commando's, screenshots in `media/`.
- [ ] Commit, tag `v1.2.0`, controleren dat de release-workflow en CurseForge goed gaan.

## Later misschien

- [ ] Iconen op afstand ook voor objecten die soft interact niet oppakt (veel meer werk).
- [ ] Profielen per karakter, ring-vorm, aparte opacity in combat (over uit 1.1.0).
