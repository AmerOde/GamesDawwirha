import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/release/content_bundle.dart';
import '../content/release/content_control.dart';
import '../main.dart' show DawwerhaApp;
import 'look.dart';
import 'workbench.dart';

/// The game itself, playing with the draft. It keeps nothing: main() of the
/// page sees to that.
class TryTab extends ConsumerStatefulWidget {
  const TryTab({super.key});

  @override
  ConsumerState<TryTab> createState() => _TryTabState();
}

class _TryTabState extends ConsumerState<TryTab> {
  static const _phones = {'جوال عادي': Size(390, 844), 'جوال صغير': Size(360, 640)};

  var _phone = _phones.keys.first;
  late ProviderContainer _game;
  late OpenBundle _plays;

  @override
  void initState() {
    super.initState();
    _open();
  }

  void _open() {
    _plays = ref.read(draftBundleProvider)!;
    _game = ProviderContainer(overrides: [contentProvider.overrideWith(() => _Fixed(_plays))]);
  }

  void _again() {
    final old = _game;
    setState(_open);
    // Its screens are gone after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = _phones[_phone]!;
    final old = ref.watch(draftBundleProvider)?.content != _plays.content;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 320,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('هاي اللعبة نفسها، بمسودتك', style: Look.title),
              const SizedBox(height: 8),
              const Text('العب فيها متل ما بدك: ما بتغيّر شي عند حدا، وما بتحفظ شي. تقدّمك باللعبة العادية ما بيتأثر.', style: Look.body),
              const SizedBox(height: 16),
              if (old) ...[
                Note(const ['المسودة تغيّرت من لما فتحت هاللعبة'], action: FilledButton(onPressed: _again, child: const Text('افتحها من جديد'))),
                const SizedBox(height: 16),
              ] else
                OutlinedButton(onPressed: _again, child: const Text('ابدأ من أول وجديد')),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: [for (final name in _phones.keys) ButtonSegment(value: name, label: Text(name))],
                selected: {_phone},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _phone = s.first),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: FittedBox(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(46)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(36),
                  child: SizedBox.fromSize(
                    size: size,
                    // Its screens hide what is under them from screen readers.
                    // That must not be the page.
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(size: size, padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero, viewInsets: EdgeInsets.zero),
                        child: UncontrolledProviderScope(key: ObjectKey(_game), container: _game, child: const DawwerhaApp()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Plays with one content, whatever the console says.
class _Fixed extends ContentController {
  _Fixed(this._content);
  final ContentBundle _content;

  @override
  ContentBundle build() => _content;
}
