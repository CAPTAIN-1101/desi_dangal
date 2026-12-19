import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:desi_dangal/game/engine/engine.dart';

/// Audio for DESI DANGAL: one looping music player + a small round-robin
/// pool of low-latency SFX players so overlapping hits all sound.
///
/// Every call is wrapped in try/catch: audio failure (missing asset,
/// browser autoplay policy, no output device) must never crash the game.
///
/// Asset paths are relative to `assets/`, e.g. `audio/punch.wav`.
/// All sounds are original and synthesized by `tool/generate_audio.py`.
class AudioService extends GetxService {
  static const String _kMusicVol = 'dd_music_vol';
  static const String _kSfxVol = 'dd_sfx_vol';
  static const String _kMuted = 'dd_muted';

  static const String _musicAsset = 'audio/music_loop.wav';

  /// Logical SFX name -> asset path (relative to `assets/`).
  static const Map<String, String> _sfxAssets = <String, String>{
    'punch': 'audio/punch.wav',
    'kick': 'audio/kick.wav',
    'whiff': 'audio/whiff.wav',
    'block': 'audio/block.wav',
    'jump': 'audio/jump.wav',
    'land': 'audio/land.wav',
    'grab': 'audio/grab.wav',
    'throw': 'audio/throw.wav',
    'hurt': 'audio/hurt.wav',
    'superCharge': 'audio/super_charge.wav',
    'superBlast': 'audio/super_blast.wav',
    'ko': 'audio/ko_bell.wav',
    'roundSting': 'audio/round_sting.wav',
    'uiClick': 'audio/ui_click.wav',
    'uiSelect': 'audio/ui_select.wav',
    'cheer': 'audio/cheer.wav',
    // Projectile launch reuses the whoosh (no dedicated file by design).
    'projectile': 'audio/whiff.wav',
  };

  /// 0.0 .. 1.0, persisted.
  final RxDouble musicVolume = 0.6.obs;

  /// 0.0 .. 1.0, persisted.
  final RxDouble sfxVolume = 0.9.obs;

  /// Master mute, persisted.
  final RxBool muted = false.obs;

  final AudioPlayer _music = AudioPlayer();
  final AudioPlayer _voice = AudioPlayer();
  final List<AudioPlayer> _sfxPool = <AudioPlayer>[];
  static const int _poolSize = 6;
  int _poolIndex = 0;

  bool _unlocked = false;
  bool _musicWanted = true;
  bool _musicPlaying = false;
  bool _disposed = false;
  SharedPreferences? _prefs;

  /// Whether [unlock] has been called (first user interaction).
  bool get isUnlocked => _unlocked;

  /// Load persisted volumes/mute and prepare players.
  /// Safe to call once at startup; returns `this` for `Get.putAsync`.
  Future<AudioService> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      musicVolume.value =
          (_prefs?.getDouble(_kMusicVol) ?? musicVolume.value)
              .clamp(0.0, 1.0)
              .toDouble();
      sfxVolume.value =
          (_prefs?.getDouble(_kSfxVol) ?? sfxVolume.value)
              .clamp(0.0, 1.0)
              .toDouble();
      muted.value = _prefs?.getBool(_kMuted) ?? muted.value;
    } catch (_) {
      // Defaults already set; persistence is best-effort.
    }
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setVolume(_effectiveMusicVolume);
    } catch (_) {}
    try {
      await _voice.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}
    for (int i = 0; i < _poolSize; i++) {
      final AudioPlayer player = AudioPlayer();
      try {
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
      } catch (_) {}
      _sfxPool.add(player);
    }
    return this;
  }

  double get _effectiveMusicVolume => muted.value ? 0.0 : musicVolume.value;

  /// Call on the first user interaction (tap/key). Browsers block audio
  /// before a gesture; this marks audio as allowed and starts the music
  /// if it is enabled.
  Future<void> unlock() async {
    if (_unlocked || _disposed) return;
    _unlocked = true;
    if (_musicWanted) {
      await startMusic();
    }
  }

  /// Start (or resume) the looping music. Before [unlock] this only
  /// records the intent; [unlock] will start it.
  Future<void> startMusic() async {
    _musicWanted = true;
    if (_disposed || !_unlocked || _musicPlaying) return;
    if (_effectiveMusicVolume <= 0) return;
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setVolume(_effectiveMusicVolume);
      await _music.play(AssetSource(_musicAsset));
      _musicPlaying = true;
    } catch (_) {
      _musicPlaying = false;
    }
  }

  /// Stop the music and remember that it should stay off until
  /// [startMusic] is called again.
  Future<void> stopMusic() async {
    _musicWanted = false;
    _musicPlaying = false;
    try {
      await _music.stop();
    } catch (_) {}
  }

  /// Play a one-shot sound by logical name (see [_sfxAssets]).
  /// Unknown names, mute, and zero volume are silent no-ops.
  void playSfx(String name) {
    if (_disposed || muted.value || sfxVolume.value <= 0) return;
    final String? asset = _sfxAssets[name];
    if (asset == null || _sfxPool.isEmpty) return;
    final AudioPlayer player = _sfxPool[_poolIndex];
    _poolIndex = (_poolIndex + 1) % _sfxPool.length;
    unawaited(_playOn(player, asset, sfxVolume.value));
  }

  /// Play a Hindi spoken voice clip (`assets/audio/voice_<key>.mp3`).
  /// Uses a dedicated player so dialogue is never cut off by punch/kick SFX.
  void playVoice(String key) {
    if (_disposed || muted.value || sfxVolume.value <= 0) return;
    unawaited(_speak('audio/voice_$key.mp3', sfxVolume.value));
  }

  Future<void> _speak(String asset, double volume) async {
    try {
      await _voice.stop();
      await _voice.setVolume(volume.clamp(0.0, 1.0).toDouble());
      await _voice.play(AssetSource(asset));
    } catch (_) {
      // Never let voice playback break gameplay.
    }
  }

  Future<void> _playOn(AudioPlayer player, String asset, double volume) async {
    try {
      await player.setVolume(volume.clamp(0.0, 1.0).toDouble());
      await player.play(AssetSource(asset));
    } catch (_) {
      // Never let audio break gameplay.
    }
  }

  /// Map an engine event to its sound. Call for every event drained
  /// from `MatchEngine.drainEvents()`.
  void handleEvent(GameEvent e) {
    switch (e.type) {
      case GameEventType.punchHit:
        playSfx('punch');
        break;
      case GameEventType.kickHit:
        playSfx('kick');
        break;
      case GameEventType.whiff:
        playSfx('whiff');
        break;
      case GameEventType.block:
        playSfx('block');
        break;
      case GameEventType.jump:
        playSfx('jump');
        break;
      case GameEventType.land:
        playSfx('land');
        break;
      case GameEventType.grab:
        playSfx('grab');
        break;
      case GameEventType.throwHit:
        playSfx('throw');
        break;
      case GameEventType.hurt:
        playSfx('hurt');
        break;
      case GameEventType.superCharge:
        playSfx('superCharge');
        break;
      case GameEventType.superBlast:
        playSfx('superBlast');
        break;
      case GameEventType.ko:
        playSfx('ko');
        playVoice('ko');
        // Crowd erupts just after the bell starts.
        Timer(const Duration(milliseconds: 450), () => playSfx('cheer'));
        break;
      case GameEventType.roundStart:
        playSfx('roundSting');
        playVoice('round_start');
        break;
      case GameEventType.fight:
        playSfx('uiSelect');
        playVoice('fight');
        break;
      case GameEventType.cheer:
        playSfx('cheer');
        break;
      case GameEventType.projectile:
        playSfx('projectile');
        break;
    }
  }

  /// Set + persist music volume (0..1). Starts/stops playback as needed.
  Future<void> setMusicVolume(double value) async {
    musicVolume.value = value.clamp(0.0, 1.0).toDouble();
    await _persist();
    try {
      await _music.setVolume(_effectiveMusicVolume);
    } catch (_) {}
    if (_effectiveMusicVolume > 0 && _musicWanted && !_musicPlaying) {
      await startMusic();
    } else if (_effectiveMusicVolume <= 0 && _musicPlaying) {
      // Keep position/state simple: pause by stopping; startMusic resumes
      // from the top of the loop, which is fine for a menu/fight loop.
      _musicPlaying = false;
      try {
        await _music.stop();
      } catch (_) {}
    }
  }

  /// Set + persist SFX volume (0..1).
  Future<void> setSfxVolume(double value) async {
    sfxVolume.value = value.clamp(0.0, 1.0).toDouble();
    await _persist();
  }

  /// Set + persist master mute. Unmuting resumes music if it was wanted.
  Future<void> setMuted(bool value) async {
    muted.value = value;
    await _persist();
    try {
      await _music.setVolume(_effectiveMusicVolume);
    } catch (_) {}
    if (value) {
      try {
        await _voice.stop();
      } catch (_) {}
    }
    if (!value && _musicWanted && !_musicPlaying) {
      await startMusic();
    } else if (value && _musicPlaying) {
      _musicPlaying = false;
      try {
        await _music.stop();
      } catch (_) {}
    }
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs =
          _prefs ??= await SharedPreferences.getInstance();
      await prefs.setDouble(_kMusicVol, musicVolume.value);
      await prefs.setDouble(_kSfxVol, sfxVolume.value);
      await prefs.setBool(_kMuted, muted.value);
    } catch (_) {}
  }

  @override
  void onClose() {
    _disposed = true;
    unawaited(_disposePlayers());
    super.onClose();
  }

  Future<void> _disposePlayers() async {
    try {
      await _music.dispose();
    } catch (_) {}
    try {
      await _voice.dispose();
    } catch (_) {}
    for (final AudioPlayer player in _sfxPool) {
      try {
        await player.dispose();
      } catch (_) {}
    }
    _sfxPool.clear();
  }
}
