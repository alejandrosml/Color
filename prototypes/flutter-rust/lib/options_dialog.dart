// SPDX-License-Identifier: MIT
// « Options » : what an adult chooses for the child who draws. Every change
// applies at once, behind the dialog, and is kept for the next launches.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'decor_motion.dart';
import 'error_journal_dialog.dart';
import 'fit_to_screen.dart';
import 'studio_colors.dart';
import 'studio_options.dart';
import 'platform_words.dart';
import 'touch_calibration.dart';
import 'language.dart';
import 'universe.dart';
import 'voice.dart';

/// How the options were left: closed, or towards one of the two dialogs
/// that the simplest interface no longer shows in its header.
enum OptionsExit { closed, help, about, scribble }

Future<OptionsExit> showOptionsDialog(
  BuildContext context, {
  required StudioOptionsStore store,
}) async =>
    await showDialog<OptionsExit>(
      context: context,
      builder: (_) => FitDialog(child: OptionsDialog(store: store)),
    ) ??
    OptionsExit.closed;

class OptionsDialog extends StatefulWidget {
  const OptionsDialog({super.key, required this.store});
  final StudioOptionsStore store;

  /// For this long after it opens the dialog hears neither the pointer nor
  /// the keyboard. It opens under the hand that has just pressed « Entrer »
  /// at the door: the second click of a double click would switch whatever
  /// lies there, and Entrée held a moment too long would close it at once.
  static const settling = Duration(milliseconds: 400);

  @override
  State<OptionsDialog> createState() => _OptionsDialogState();
}

class _OptionsDialogState extends State<OptionsDialog> {
  StudioOptionsStore get store => widget.store;
  bool _ready = false;

  // Fourteen languages would push the rest of the options out of sight: that
  // of the device and the chosen one first, and the others when asked for.
  // They stay until the dialog closes, so that nothing moves under a pointer.
  bool _allLanguages = false;
  late final _firstLanguage = store.value.language;

  /// « Color parle » was switched on, and the device has no voice for the
  /// language of the interface.
  bool _voiceless = false;
  Timer? _settling;

  @override
  void initState() {
    super.initState();
    _settling = Timer(OptionsDialog.settling, () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _settling?.cancel();
    super.dispose();
  }

  // Switched on, Color says so: the adult hears the voice, or reads why there
  // is none.
  Future<void> _speaks(bool on, StudioOptions options) async {
    unawaited(store.change(options.copyWith(speaks: on)));
    final voice = context.findAncestorWidgetOfExactType<VoiceGuide>()?.voice;
    if (!on || voice == null) return setState(() => _voiceless = false);
    final language = appLanguage.value;
    final ready = await voice.ready(language);
    if (!mounted || !store.value.speaks) return;
    setState(() => _voiceless = !ready);
    if (ready) {
      voice.say(
        tr('Bonjour ! Maintenant, je dis le nom des boutons.'),
        language,
      );
    }
  }

  static const _heading = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

  Widget _level(InterfaceLevel level, StudioOptions options) {
    final selected = options.level == level;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // One control for a screen reader: its name, its sentence, and
      // whether it is the one chosen among the three.
      child: MergeSemantics(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          child: Material(
            color: selected ? studioSelected : studioSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: selected ? studioGreen : studioLine,
                width: selected ? 2 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('level-${level.name}'),
              onTap: () => store.change(options.copyWith(level: level)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: selected ? studioGreen : studioInk,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              level.label,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              level.description,
                              style: const TextStyle(fontSize: 13, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _switch({
    required Key key,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => SwitchListTile(
    key: key,
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 13, height: 1.3)),
    value: value,
    onChanged: onChanged,
  );

  // « Univers et effets » (Color 1.2): who chooses the universe, how much
  // its decor moves, and whether it tells the names of its things.
  List<Widget> _universeOptions(StudioOptions options) {
    final universes = UniverseCatalog.instance.universes;
    final worn = UniverseCatalog.instance.named(options.universe);
    const small = TextStyle(fontSize: 13, height: 1.3);
    const title = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    return [
      if (universes.length > 1)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Qui choisit l’univers ?'), style: title),
              const SizedBox(height: 2),
              Text(
                tr('Le bouton « Univers » disparaît quand l’univers est fixé.'),
                style: small,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('universe-child'),
                    label: Text(tr('L’enfant')),
                    labelStyle: const TextStyle(fontSize: 15),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    selected: !options.universeFixed,
                    onSelected: (_) =>
                        store.change(options.copyWith(universeFixed: false)),
                  ),
                  for (final universe in universes)
                    ChoiceChip(
                      key: Key('universe-fixed-${universe.key}'),
                      label: Text(trf('Toujours : {0}', [universe.name])),
                      labelStyle: const TextStyle(fontSize: 15),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      selected:
                          options.universeFixed && worn.key == universe.key,
                      onSelected: (_) => store.change(
                        options.copyWith(
                          universeFixed: true,
                          universe: universe.key,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Mouvement du décor'), style: title),
            const SizedBox(height: 2),
            Text(
              // A tablet and a telephone show a decor on the whole screen
              // only, where it moves as much as it can: there the choice
              // is whether it moves.
              touchFirst
                  ? tr(
                      'Quand on regarde un décor en plein écran, il bouge beaucoup. Sur « Aucun », plus rien ne bouge ; Color suit aussi « Réduire les animations » de l’appareil.',
                    )
                  : tr(
                      'Les rideaux, les feuilles, le chat… Sur « Faible », le décor bouge à peine. Sur « Aucun », plus rien ne bouge ; Color suit aussi « Réduire les animations » de l’appareil. Regardé en plein écran, un décor bouge au maximum, sauf sur « Aucun ».',
                    ),
              style: small,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final motion
                    in touchFirst
                        ? const [DecorMotion.none, DecorMotion.low]
                        : DecorMotion.values)
                  ChoiceChip(
                    key: Key('motion-${motion.code}'),
                    label: Text(switch (motion) {
                      DecorMotion.none => tr('Aucun (mode calme)'),
                      DecorMotion.low =>
                        touchFirst ? tr('Le décor bouge') : tr('Faible'),
                      DecorMotion.medium => tr('Moyen'),
                      DecorMotion.high => tr('Maximum'),
                    }),
                    labelStyle: const TextStyle(fontSize: 15),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    selected: touchFirst
                        ? options.decorMotion.moves == motion.moves
                        : options.decorMotion == motion,
                    onSelected: (_) =>
                        store.change(options.copyWith(decorMotion: motion)),
                  ),
              ],
            ),
          ],
        ),
      ),
      _switch(
        key: const Key('optionDecorNames'),
        title: tr('Fiches du décor'),
        subtitle: touchFirst
            ? tr(
                'Quand on regarde un décor en plein écran, un appui sur un élément affiche son nom et une ou deux lignes.',
              )
            : tr(
                'Un double-clic sur un élément du décor affiche son nom et une ou deux lignes ; un seul clic quand on regarde le décor en plein écran.',
              ),
        value: options.decorNames,
        onChanged: (value) => store.change(options.copyWith(decorNames: value)),
      ),
      if (universes.any((universe) => universe.decor != null))
        _switch(
          key: const Key('optionDecorWatch'),
          title: tr('Bouton « Regarder »'),
          subtitle: tr(
            'Dans « Choisis ton univers », il montre un décor sur tout l’écran, pour le regarder et apprendre le nom des choses.',
          ),
          value: options.decorWatch,
          onChanged: (value) =>
              store.change(options.copyWith(decorWatch: value)),
        ),
    ];
  }

  /// One choice among a few, each a chip large enough for any hand.
  Widget _choice<T extends Enum>({
    required String title,
    required String subtitle,
    required List<T> values,
    required T chosen,
    required String name,
    required String Function(T value) label,
    required ValueChanged<T> onChosen,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 2),
        Text(subtitle, style: const TextStyle(fontSize: 13, height: 1.3)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              ChoiceChip(
                key: Key('$name-${value.name}'),
                label: Text(label(value)),
                labelStyle: const TextStyle(fontSize: 15),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                selected: value == chosen,
                onSelected: (_) => onChosen(value),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Focus(
    // Keys are swallowed while the dialog settles, wherever the focus is;
    // and a key held down presses nothing here, then or later: Entrée that
    // answered the door and is still held must not close what it opened.
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (_, event) => !_ready || event is KeyRepeatEvent
        ? KeyEventResult.handled
        : KeyEventResult.ignored,
    child: AbsorbPointer(absorbing: !_ready, child: _dialog(context)),
  );

  Widget _dialog(BuildContext context) => ValueListenableBuilder<StudioOptions>(
    valueListenable: store,
    builder: (context, options, _) => AlertDialog(
      key: const Key('optionsDialog'),
      scrollable: true,
      insetPadding: const EdgeInsets.all(16),
      title: Text(tr('Options')),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // First, with a globe that does not need to be read: the way to
            // a language that can be.
            Row(
              children: [
                Icon(Icons.language, color: studioGreen),
                const SizedBox(width: 8),
                Text(tr('Langue'), style: _heading),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in LanguageChoice.values)
                  if (_allLanguages ||
                      choice == LanguageChoice.device ||
                      choice == _firstLanguage ||
                      choice == options.language)
                    ChoiceChip(
                      key: Key('language-${choice.key}'),
                      // Each language named in itself.
                      label: Text(
                        choice.language?.ownName ?? tr('Celle de l’appareil'),
                        locale: choice.language?.locale,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 15,
                        fontFamilyFallback: choice.language?.pack.fonts,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      selected: options.language == choice,
                      onSelected: (_) =>
                          store.change(options.copyWith(language: choice)),
                    ),
                if (!_allLanguages)
                  ActionChip(
                    key: const Key('allLanguages'),
                    avatar: Icon(Icons.expand_more, color: studioGreen),
                    label: Text(tr('Toutes les langues')),
                    labelStyle: const TextStyle(fontSize: 15),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    onPressed: () => setState(() => _allLanguages = true),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(tr('L’interface'), style: _heading),
            const SizedBox(height: 8),
            for (final level in InterfaceLevel.values) _level(level, options),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Gribouille, dès 2 ans'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tr(
                            'Toute la surface dessine, avec tous les doigts, la souris ou le clavier, et aucun bouton à toucher par erreur. Pour en sortir, un adulte garde le doigt sur le cadenas.',
                          ),
                          style: const TextStyle(fontSize: 13, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    key: const Key('startScribble'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(88, 48),
                    ),
                    onPressed: () =>
                        Navigator.pop(context, OptionsExit.scribble),
                    child: Text(tr('Commencer')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(tr('Ce que Color propose'), style: _heading),
            _switch(
              key: const Key('optionPrinting'),
              title: tr('Imprimer'),
              subtitle: tr('Le bouton Imprimer, son menu et son raccourci.'),
              value: options.printing,
              onChanged: (value) =>
                  store.change(options.copyWith(printing: value)),
            ),
            _switch(
              key: const Key('optionSounds'),
              title: tr('Sons'),
              subtitle: tr('De petits sons répondent à ce que fait l’enfant.'),
              value: options.sounds,
              onChanged: (value) =>
                  store.change(options.copyWith(sounds: value)),
            ),
            _switch(
              key: const Key('optionSpeaks'),
              title: tr('Color parle'),
              subtitle: _voiceless
                  ? tr(
                      'Cet appareil n’a pas de voix pour cette langue. On en ajoute une dans ses réglages, puis on rallume cette option.',
                    )
                  : tr(
                      'Pour qui ne lit pas encore : la voix de l’appareil dit le nom des boutons et des couleurs, le conseil de l’outil, les questions et les fiches du décor. Rien ne sort de l’appareil.',
                    ),
              value: options.speaks,
              onChanged: (value) => _speaks(value, options),
            ),
            _switch(
              key: const Key('optionCompanion'),
              title: tr('Le personnage réagit'),
              subtitle: tr(
                'Il fait un petit saut quand l’enfant enregistre un dessin ou prend une nouvelle feuille.',
              ),
              value: options.companionReacts,
              onChanged: (value) =>
                  store.change(options.copyWith(companionReacts: value)),
            ),
            // The simplest interface never has it: ten colours, no more.
            if (options.level != InterfaceLevel.toddler)
              _switch(
                key: const Key('optionGrownUpColours'),
                title: tr('Toutes les couleurs, pour les grands'),
                subtitle: tr(
                  'Un bouton au bout des couleurs ouvre un dégradé, la pipette, le mélange et les dernières couleurs choisies. Sans lui, l’enfant a dix couleurs, et leurs nuances d’un appui long.',
                ),
                value: options.grownUpColours,
                onChanged: (value) =>
                    store.change(options.copyWith(grownUpColours: value)),
              ),
            const SizedBox(height: 8),
            Text(tr('Univers et effets'), style: _heading),
            ..._universeOptions(options),
            const SizedBox(height: 8),
            Text(tr('Accessibilité'), style: _heading),
            _switch(
              key: const Key('optionHoldFree'),
              title: tr('Dessiner sans tenir le bouton'),
              subtitle: forTouch(
                tr(
                  'Un clic commence, un autre clic arrête : pour tracer au pinceau, pour déplacer un élément ou la feuille.',
                ),
              ),
              value: options.holdFree,
              onChanged: (value) =>
                  store.change(options.copyWith(holdFree: value)),
            ),
            _switch(
              key: const Key('optionSteadyHand'),
              title: tr('Trait tranquille'),
              subtitle: forTouch(
                tr(
                  'Le pinceau suit le pointeur au bout d’une petite ficelle : une main qui tremble trace un trait calme.',
                ),
              ),
              value: options.steadyHand,
              onChanged: (value) =>
                  store.change(options.copyWith(steadyHand: value)),
            ),
            _choice(
              title: tr('Cliquer en s’arrêtant'),
              subtitle: tr(
                'Le pointeur clique tout seul quand il reste sur un bouton ou sur la feuille : pour une commande oculaire, une souris de tête, une main qui ne peut pas appuyer. À côté, il se repose. Il faut une souris, ou ce qui en tient lieu.',
              ),
              values: DwellTime.values,
              chosen: options.dwell,
              name: 'dwell',
              label: (time) => time.label,
              onChosen: (time) => store.change(options.copyWith(dwell: time)),
            ),
            _choice(
              title: tr('Contacteurs'),
              subtitle: switch (options.switches) {
                SwitchMode.two => tr(
                  'Espace passe au bouton suivant, Entrée le choisit. Sur la feuille, une rose des vents mène le pinceau.',
                ),
                _ => tr(
                  'Les boutons s’éclairent l’un après l’autre ; Espace ou Entrée choisit celui qui est éclairé. Sur la feuille, une rose des vents mène le pinceau.',
                ),
              },
              values: SwitchMode.values,
              chosen: options.switches,
              name: 'switches',
              label: (mode) => mode.label,
              onChosen: (mode) =>
                  store.change(options.copyWith(switches: mode)),
            ),
            if (options.switches != SwitchMode.off)
              _choice(
                title: tr('Allure des contacteurs'),
                subtitle: tr(
                  'Le temps passé sur chaque bouton, et la vitesse du pinceau.',
                ),
                values: SwitchPace.values,
                chosen: options.switchPace,
                name: 'switchPace',
                label: (pace) => pace.label,
                onChosen: (pace) =>
                    store.change(options.copyWith(switchPace: pace)),
              ),
            ListTile(
              key: const Key('optionTouchShift'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                tr('Régler le toucher'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                options.touchShiftX == 0 && options.touchShiftY == 0
                    ? tr(
                        'Trois cibles à toucher du doigt : si le doigt tombe toujours un peu à côté, ses traits sont décalés d’autant.',
                      )
                    : trf(
                        'Les traits du doigt sont décalés de {0} et {1} points.',
                        [
                          options.touchShiftX.round(),
                          options.touchShiftY.round(),
                        ],
                      ),
                style: const TextStyle(fontSize: 13, height: 1.3),
              ),
              trailing: OutlinedButton(
                key: const Key('calibrateTouch'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () async {
                  final shift = await showTouchCalibration(context);
                  if (shift == null) return;
                  unawaited(
                    store.change(
                      store.value.copyWith(
                        touchShiftX: shift.dx,
                        touchShiftY: shift.dy,
                      ),
                    ),
                  );
                },
                child: Text(tr('Régler')),
              ),
            ),
            _switch(
              key: const Key('optionKeyboardPointer'),
              title: tr('Pointeur au clavier ou à la manette'),
              subtitle: tr(
                'Les flèches déplacent un pointeur sur la feuille ; Entrée, ou le bouton A d’une manette, appuie puis relâche : pour dessiner, poser, choisir.',
              ),
              value: options.keyboardPointer,
              onChanged: (value) =>
                  store.change(options.copyWith(keyboardPointer: value)),
            ),
            _switch(
              key: const Key('optionScreenKeyboard'),
              title: tr('Clavier à l’écran'),
              subtitle: forTouch(
                tr('Des touches à l’écran, pour écrire un texte en cliquant.'),
              ),
              value: options.screenKeyboard,
              onChanged: (value) =>
                  store.change(options.copyWith(screenKeyboard: value)),
            ),
            const SizedBox(height: 8),
            Text(tr('Pour l’adulte'), style: _heading),
            _switch(
              key: const Key('optionGuarded'),
              title: tr('Protéger les options par un calcul'),
              subtitle: tr(
                'Une multiplication à résoudre avant d’ouvrir les options : les plus petits n’y entrent pas par hasard.',
              ),
              value: options.guarded,
              onChanged: (value) =>
                  store.change(options.copyWith(guarded: value)),
            ),
            ListTile(
              key: const Key('optionErrorJournal'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                tr('Journal des erreurs'),
                style: const TextStyle(fontSize: 15),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showErrorJournal(context),
            ),
            if (store.unsaved)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  tr(
                    'Ces choix n’ont pas pu être gardés sur cet ordinateur : ils valent jusqu’à la fermeture de Color.',
                  ),
                  key: Key('optionsUnsaved'),
                  style: TextStyle(fontSize: 13, color: studioWarning),
                ),
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(16),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(
          key: const Key('optionsHelp'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(context, OptionsExit.help),
          child: Text(tr('Comment faire ?')),
        ),
        TextButton(
          key: const Key('optionsAbout'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(context, OptionsExit.about),
          child: Text(tr('À propos')),
        ),
        FilledButton(
          key: const Key('closeOptions'),
          autofocus: true,
          style: FilledButton.styleFrom(minimumSize: const Size(88, 48)),
          onPressed: () => Navigator.pop(context, OptionsExit.closed),
          child: Text(tr('Fermer')),
        ),
      ],
    ),
  );
}
