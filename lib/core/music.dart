import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'saves.dart';
import 'sfx.dart';
import 'telemetry.dart';

/// How loud the music is. Screens say it with a `MusicSpot`.
enum MusicLevel {
  /// Somebody thinks or listens, or a show has sounds of its own.
  none(0),

  /// Between two turns, under the talk around the phone.
  low(.45),

  /// In the menus.
  full(1);

  const MusicLevel(this.volume);
  final double volume;
}

/// What the music comes out of.
abstract interface class MusicPlayer {
  /// Goes on from where it was paused. Fails while a browser does not allow it.
  Future<void> play();
  Future<void> pause();
  Future<void> setVolume(double volume);
}

/// The soft music of the evening. It fills the menus and the quiet between two
/// turns, and is gone wherever there is something to hear or to think about.
///
/// The mute button silences it with everything else, and it has a switch of its
/// own in the settings. Whoever has music on already keeps theirs.
class Music {
  Music({this._open = _Speaker.open, this._othersPlay = _askThePhone, this._needsTouch = kIsWeb});

  static final instance = Music();

  final Future<MusicPlayer> Function() _open;
  final Future<bool> Function() _othersPlay;

  /// A page in a browser may not make a sound before someone touched it.
  final bool _needsTouch;

  /// Its own switch, kept between launches.
  final enabled = ValueNotifier<bool>(true);

  /// Who wants it how loud, in the order they came.
  final _wants = <Object, MusicLevel>{};

  late final AppLifecycleListener _life;
  bool _ready = false, _begun = false, _inFront = true, _touched = false;
  bool _starting = false, _playing = false, _told = false;

  /// Opened when it is needed for the first time, so whoever plays without
  /// music does not load it.
  MusicPlayer? _player;
  double _volume = 0;
  Timer? _fade;

  static const _step = Duration(milliseconds: 50);

  /// In within 0.8 s, out within 0.5 s.
  static const _up = 1 / 16, _down = 1 / 10;

  Future<void> init() async {
    try {
      enabled.value = (await Saves.open()).flag(Save.music) ?? true;
    } catch (_) {}
    enabled.addListener(_follow);
    Sfx.instance.mutedNotifier.addListener(_follow);
    _life = AppLifecycleListener(onHide: _hide, onShow: _show);
    if (_needsTouch) GestureBinding.instance.pointerRouter.addGlobalRoute(_touch);
    _ready = true;
    _follow();
  }

  @visibleForTesting
  void dispose() {
    _ready = false;
    _still();
    enabled.dispose();
    Sfx.instance.mutedNotifier.removeListener(_follow);
    _life.dispose();
    if (_needsTouch) GestureBinding.instance.pointerRouter.removeGlobalRoute(_touch);
  }

  /// From now on it may play: the entrance of the first screen is over.
  void begin() {
    _begun = true;
    _follow();
  }

  Future<void> enable(bool yes) async {
    enabled.value = yes;
    try {
      await (await Saves.open()).keepFlag(Save.music, yes);
    } catch (_) {}
  }

  /// [who] wants it this loud until they [leave]. Of several, the one who came
  /// last decides.
  void want(Object who, MusicLevel level) {
    _wants[who] = level;
    _follow();
  }

  void leave(Object who) {
    _wants.remove(who);
    _follow();
  }

  /// What the screens ask for right now.
  @visibleForTesting
  MusicLevel get level => _wants.values.lastOrNull ?? MusicLevel.full;

  /// How loud it should be, with everything that speaks against it.
  double get _goal => _begun && _inFront && (_touched || !_needsTouch) && enabled.value && !Sfx.instance.muted ? level.volume : 0;

  void _follow() {
    if (!_ready) return;
    if (_goal > 0 && !_playing) {
      _start();
    } else if (_goal != _volume) {
      _fade ??= Timer.periodic(_step, (_) => _move());
    } else if (_goal == 0 && _playing) {
      _rest();
    }
  }

  /// Out of the silence. When it does not work, the next screen tries again.
  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (await _othersPlay()) return;
      final player = _player ??= await _open();
      await player.setVolume(0);
      await player.play().timeout(const Duration(seconds: 3));
      _playing = true;
    } catch (e, st) {
      if (!_told && !_needsTouch) Telemetry.error(e, st, where: 'music');
      _told = true;
    } finally {
      _starting = false;
    }
    if (_playing) _follow();
  }

  void _move() {
    final goal = _goal;
    _volume = goal > _volume ? min(goal, _volume + _up) : max(goal, _volume - _down);
    _send(_player!.setVolume(_volume));
    if (_volume != goal) return;
    _still();
    if (goal == 0) _rest();
  }

  void _still() {
    _fade?.cancel();
    _fade = null;
  }

  void _rest() {
    _playing = false;
    _send(_player!.pause());
  }

  /// Nothing in the game waits for the music, or fails with it.
  void _send(Future<void> message) => message.catchError((Object e) => debugPrint('music: $e'));

  /// A call, another app, the phone locked: at once, there is no time to fade.
  void _hide() {
    _inFront = false;
    _still();
    _volume = 0;
    if (_playing) _rest();
  }

  void _show() {
    _inFront = true;
    _follow();
  }

  void _touch(PointerEvent e) {
    if (e is! PointerUpEvent) return;
    _touched = true;
    if (!_playing) _follow();
  }

  /// Whether another app has music on. Only Android tells; see MainActivity.kt.
  static Future<bool> _askThePhone() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await const MethodChannel('dawwirha/sound').invokeMethod<bool>('othersPlay') ?? false;
    } catch (_) {
      return false;
    }
  }
}

class _Speaker implements MusicPlayer {
  _Speaker(this._player);
  final AudioPlayer _player;

  static Future<MusicPlayer> open() async {
    final player = AudioPlayer()..positionUpdater = null;
    if (!kIsWeb) await player.setAudioContext(Sfx.context);
    await player.setReleaseMode(ReleaseMode.loop);
    await player.setSource(AssetSource('music/majlis.mp3'));
    return _Speaker(player);
  }

  @override
  Future<void> play() => _player.resume();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);
}
