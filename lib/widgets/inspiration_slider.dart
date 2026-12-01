import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Auto-advancing, endlessly looping carousel of Christian images, each with a
/// short scripture caption. Swiping pauses the auto-advance.
class InspirationSlider extends StatefulWidget {
  /// How long each slide stays before moving to the next.
  final Duration interval;
  const InspirationSlider(
      {super.key, this.interval = const Duration(seconds: 3)});

  @override
  State<InspirationSlider> createState() => _InspirationSliderState();
}

class _Slide {
  final String image;

  /// Which part of the photo to keep in view when it is cropped to the banner.
  final Alignment focus;
  final String text;
  final String reference;
  const _Slide(this.image, this.focus, this.text, this.reference);
}

const _slides = [
  _Slide('assets/images/slide_1.png', Alignment(.6, 0),
      'Your word is a lamp to my feet.', 'Psalm 119:105'),
  _Slide('assets/images/slide_2.png', Alignment(0, -.3),
      'For God so loved the world.', 'John 3:16'),
  _Slide('assets/images/slide_3.png', Alignment(.3, 0),
      'The word of God is alive and active.', 'Hebrews 4:12'),
  _Slide('assets/images/slide_5.png', Alignment(.2, -.2),
      'Pray without ceasing.', '1 Thessalonians 5:17'),
  _Slide('assets/images/slide_6.png', Alignment(.4, .35),
      'Draw near to God, and He will draw near to you.', 'James 4:8'),
];

class _InspirationSliderState extends State<InspirationSlider> {
  // Start far into a huge virtual list so the user can swipe both ways forever.
  static const _start = 6000;
  final _controller = PageController(initialPage: _start);
  Timer? _timer;
  int _index = 0;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load every image up front so slides never pop in blank.
    if (!_precached) {
      _precached = true;
      for (final s in _slides) {
        precacheImage(AssetImage(s.image), context);
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final page = (_controller.page ?? _start.toDouble()).round();
      _controller.animateToPage(page + 1,
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(DP.radius),
          child: SizedBox(
            height: 168,
            child: Listener(
              onPointerDown: (_) => _timer?.cancel(),
              onPointerUp: (_) => _startTimer(),
              onPointerCancel: (_) => _startTimer(),
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (p) =>
                    setState(() => _index = p % _slides.length),
                itemBuilder: (context, p) =>
                    _slideView(_slides[p % _slides.length]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _index ? DP.blue : DP.blue.withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ]),
    );
  }

  Widget _slideView(_Slide s) {
    return Stack(fit: StackFit.expand, children: [
      Image.asset(
        s.image,
        fit: BoxFit.cover,
        alignment: s.focus,
        filterQuality: FilterQuality.medium,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0xC0000000)],
            stops: [.45, 1],
          ),
        ),
      ),
      Positioned(
        left: 16,
        right: 16,
        bottom: 13,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('“${s.text}”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontStyle: FontStyle.italic,
                  fontFamily: DP.serif,
                  height: 1.25,
                  shadows: [Shadow(blurRadius: 6, color: Colors.black54)],
                )),
            const SizedBox(height: 3),
            Text(s.reference.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFFFFE3A3),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                )),
          ],
        ),
      ),
    ]);
  }
}
