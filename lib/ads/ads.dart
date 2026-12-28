import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/remote.dart';
import '../core/telemetry.dart';
import 'ad_policy.dart';

/// The ad units. These are Google's public test units: they show real-looking
/// "Test Ad" ads and pay nothing. Swap in the AdMob account's own ids (and
/// the app ids in AndroidManifest.xml / Info.plist) before publishing.
class AdIds {
  static String get interstitial =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ca-app-pub-3940256099942544/4411468910' : 'ca-app-pub-3940256099942544/1033173712';
  static String get rewarded =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ca-app-pub-3940256099942544/1712485313' : 'ca-app-pub-3940256099942544/5224354917';
}

/// Everything ads, behind one door. Until [init] succeeds (never in tests,
/// never on the web) every call is a quiet no-op, so the game never waits
/// on, or breaks because of, an ad.
class Ads {
  Ads._();
  static final instance = Ads._();

  bool _ready = false;
  final _asked = Completer<bool>();
  AdPolicy _policy = AdPolicy();
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;

  /// Whether a rewarded ad is loaded: buttons that offer one show only then,
  /// so there is never a button that does nothing.
  final rewardedReady = ValueNotifier<bool>(false);

  // Everyone gets ads fit for all ages and not built on personal data: the
  // game is played by families, children included.
  static const _request = AdRequest(nonPersonalizedAds: true);

  /// Whether this player is somewhere no consent has to be asked for. Known
  /// once [init] has checked; without a connection the answer is no.
  Future<bool> get noConsentNeeded => _asked.future;

  /// What came from afar about ads: how often, and whether there are any.
  set remote(Remote now) {
    final (hadAds, hadRewarded) = (_adsOn, _rewardedOn);
    _policy.remote = now;
    rewardedReady.value = _rewarded != null && _rewardedOn;
    if (!hadAds && _interstitial == null) _loadInterstitial();
    if (!hadRewarded && _rewarded == null) _loadRewarded();
  }

  bool get _adsOn => _policy.remote.isOn(Part.ads);
  bool get _rewardedOn => _adsOn && _policy.remote.isOn(Part.rewardedAds);

  bool get _supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!_supported || _ready) return;
    try {
      _policy = (await AdPolicyStore.load())..remote = _policy.remote;
      await _consent();
      _asked.complete(await ConsentInformation.instance.getConsentStatus() == ConsentStatus.notRequired);
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(maxAdContentRating: MaxAdContentRating.g));
      await MobileAds.instance.initialize();
      _ready = true;
      _loadInterstitial();
      _loadRewarded();
    } catch (e, st) {
      Telemetry.error(e, st, where: 'ads off');
      if (!_asked.isCompleted) _asked.complete(false);
    }
  }

  /// Whether the player is somewhere the law gives them a standing choice
  /// about ads: the settings screen then offers the form again.
  Future<bool> get hasPrivacyChoices async {
    if (!_supported) return false;
    await _asked.future;
    try {
      return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() == PrivacyOptionsRequirementStatus.required;
    } catch (e, st) {
      Telemetry.error(e, st, where: 'ad choices');
      return false;
    }
  }

  Future<void> showPrivacyChoices() => ConsentForm.showPrivacyOptionsForm((e) {
    if (e != null) Telemetry.error(StateError('consent form ${e.errorCode}'), null, where: 'ad choices');
  });

  /// Google's consent form, only where the law asks for one (e.g. Europe).
  Future<void> _consent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) => done.complete()),
      (_) => done.complete(),
    );
    return done.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  void _loadInterstitial() {
    if (!_ready || !_adsOn) return;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(onAdLoaded: (ad) => _interstitial = ad, onAdFailedToLoad: (e) => debugPrint('Interstitial not loaded: $e')),
    );
  }

  void _loadRewarded() {
    if (!_ready || !_rewardedOn) return;
    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          rewardedReady.value = _rewardedOn;
        },
        onAdFailedToLoad: (e) => debugPrint('Rewarded not loaded: $e'),
      ),
    );
  }

  /// A سهرة ended.
  void partyFinished() {
    _policy.partyFinished();
    AdPolicyStore.save(_policy);
  }

  /// A plain عالم حربوق level ended.
  void levelFinished() {
    _policy.levelFinished();
    AdPolicyStore.save(_policy);
  }

  /// On the way out of a result screen: shows an interstitial if one is due
  /// and loaded, and completes when it is closed (at once otherwise).
  Future<void> betweenGames() async {
    if (!_ready || !_policy.takeTurn(DateTime.now())) return;
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        closed.complete();
      },
    );
    _policy.shown(DateTime.now());
    AdPolicyStore.save(_policy);
    await ad.show();
    await closed.future;
    _loadInterstitial();
  }

  /// Shows the rewarded ad the player asked for. True if they watched it to
  /// the end and earned the reward.
  Future<bool> rewarded() async {
    final ad = _rewarded;
    if (!_ready || ad == null) return false;
    _rewarded = null;
    rewardedReady.value = false;
    var earned = false;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        closed.complete();
      },
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    await closed.future;
    _loadRewarded();
    return earned;
  }

  /// «بدون إعلانات» was bought (or restored).
  Future<void> removeAds() async {
    _policy.adsRemoved = true;
    await AdPolicyStore.save(_policy);
  }
}
