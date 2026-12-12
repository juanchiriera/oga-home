import 'package:oga/core/ads/ad_gate.dart';
import 'package:oga/core/ads/admob_config.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Whether an inline ad card overlaps the scroll viewport.
@visibleForTesting
bool adCardIntersectsViewport({
  required Rect cardRect,
  required Rect viewportRect,
  double slack = 24,
}) {
  return cardRect.overlaps(viewportRect.inflate(slack));
}

/// Home-style [CozyCard] that hosts an AdMob banner.
///
/// Content and destination URL come from AdMob; taps are handled by the SDK.
/// The card keeps its height while loading and stays alive off-screen so a
/// home [ListView] scroll does not dispose and reload the banner.
/// The native [AdWidget] is mounted only while the card is on screen, so the
/// Android platform view is not composited over the rest of the Home scroll.
class InlineNativeAdCard extends StatefulWidget {
  const InlineNativeAdCard({
    required this.placement,
    this.adSize = AdSize.mediumRectangle,
    this.margin = const EdgeInsets.only(top: 16, bottom: 8),
    super.key,
  });

  final InlineAdPlacement placement;
  final AdSize adSize;
  final EdgeInsetsGeometry margin;

  @override
  State<InlineNativeAdCard> createState() => _InlineNativeAdCardState();
}

class _InlineNativeAdCardState extends State<InlineNativeAdCard>
    with AutomaticKeepAliveClientMixin {
  BannerAd? _bannerAd;
  bool _loaded = false;
  bool _loadStarted = false;
  bool _loadFailed = false;
  bool _intersectsViewport = true;
  ScrollPosition? _scrollPosition;

  @override
  bool get wantKeepAlive => _loadStarted && !_loadFailed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindScrollPosition();
    if (!_loadStarted && shouldShowAds(context)) {
      _loadStarted = true;
      updateKeepAlive();
      _loadAd();
    }
    _scheduleViewportCheck();
  }

  void _bindScrollPosition() {
    final next = Scrollable.maybeOf(context)?.position;
    if (identical(next, _scrollPosition)) {
      return;
    }
    _scrollPosition?.removeListener(_scheduleViewportCheck);
    _scrollPosition = next;
    _scrollPosition?.addListener(_scheduleViewportCheck);
  }

  void _scheduleViewportCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _updateViewportIntersection();
    });
  }

  void _updateViewportIntersection() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.hasSize ||
        !renderObject.attached) {
      return;
    }
    final cardRect =
        renderObject.localToGlobal(Offset.zero) & renderObject.size;
    final next = adCardIntersectsViewport(
      cardRect: cardRect,
      viewportRect: _viewportRect(),
    );
    if (next == _intersectsViewport) {
      return;
    }
    setState(() {
      _intersectsViewport = next;
    });
  }

  Rect _viewportRect() {
    final scrollable = Scrollable.maybeOf(context);
    final viewportObject = scrollable?.context.findRenderObject();
    if (viewportObject is RenderBox &&
        viewportObject.hasSize &&
        viewportObject.attached) {
      return viewportObject.localToGlobal(Offset.zero) & viewportObject.size;
    }
    return Offset.zero & MediaQuery.sizeOf(context);
  }

  bool _shouldMountAdView(BuildContext context) {
    return _loaded &&
        _bannerAd != null &&
        _intersectsViewport &&
        TickerMode.valuesOf(context).enabled;
  }

  Future<void> _loadAd() async {
    final ad = BannerAd(
      adUnitId: AdMobConfig.adUnitIdForPlacement(widget.placement),
      size: widget.adSize,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          if (!mounted) {
            loadedAd.dispose();
            return;
          }
          setState(() {
            _bannerAd = loadedAd as BannerAd;
            _loaded = true;
            _loadFailed = false;
          });
          _scheduleViewportCheck();
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint(
            'AdMob home inline failed (${widget.placement.name}): $error',
          );
          ad.dispose();
          if (!mounted) {
            return;
          }
          setState(() {
            _loaded = false;
            _bannerAd = null;
            _loadFailed = true;
          });
          updateKeepAlive();
        },
      ),
    );
    await ad.load();
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_scheduleViewportCheck);
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!shouldShowAds(context) || _loadFailed) {
      return const SizedBox.shrink();
    }

    final adHeight = widget.adSize.height.toDouble();
    final adWidth = widget.adSize.width.toDouble();
    final mountAdView = _shouldMountAdView(context);

    return Padding(
      padding: widget.margin,
      child: CozyCard(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          height: adHeight,
          width: double.infinity,
          child: Center(
            child: SizedBox(
              width: adWidth,
              height: adHeight,
              child: mountAdView
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AdWidget(ad: _bannerAd!),
                    )
                  : const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}
