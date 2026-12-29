import 'dart:convert';

import 'package:PiliPlus/common/widgets/video_card/video_card_transition.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

const _tag = 'video-test-card';
const _clipKey = ValueKey('video-transition-page-container');
const _opacityKey = ValueKey('video-transition-page-opacity');
const _sharedCoverKey = ValueKey('video-transition-shared-cover');

final _coverImage = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNgaPgPAAIDAYAkYfWXAAAAAElFTkSuQmCC',
  ),
);

Widget _app({required ValueNotifier<bool> showCard, bool sharedCover = false}) {
  final coverKey = GlobalKey();
  final playerKey = GlobalKey();
  return GetMaterialApp(
    initialRoute: '/',
    getPages: [
      GetPage(
        name: '/',
        page: () => Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: showCard,
            builder: (context, visible, _) => visible
                ? Align(
                    alignment: Alignment.topLeft,
                    child: Builder(
                      builder: (context) => SizedBox(
                        width: 180,
                        height: 120,
                        child: VideoCardHero(
                          tag: _tag,
                          surfaceColor: Colors.white,
                          child: GestureDetector(
                            onTap: () {
                              prepareVideoCardTransition(
                                _tag,
                                context,
                                coverContext: sharedCover
                                    ? coverKey.currentContext
                                    : null,
                              );
                              pushVideoPageTransition(
                                arguments: {'heroTag': _tag},
                              );
                            },
                            child: ColoredBox(
                              color: Colors.blue,
                              child: sharedCover
                                  ? Column(
                                      children: [
                                        SizedBox(
                                          key: coverKey,
                                          width: 180,
                                          height: 80,
                                          child: Image(image: _coverImage),
                                        ),
                                        const Center(child: Text('open')),
                                      ],
                                    )
                                  : const Center(child: Text('open')),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
      GetPage(
        name: '/videoV',
        page: () => VideoPageHeroTarget(
          tag: Get.arguments['heroTag'] as String,
          playerKey: sharedCover ? playerKey : null,
          child: sharedCover
              ? Scaffold(
                  body: Column(
                    children: [
                      SizedBox(
                        key: playerKey,
                        width: double.infinity,
                        height: 200,
                        child: const ColoredBox(color: Colors.red),
                      ),
                      const Center(child: Text('detail')),
                    ],
                  ),
                )
              : const Scaffold(body: Center(child: Text('detail'))),
        ),
      ),
    ],
  );
}

void main() {
  tearDown(Get.reset);

  testWidgets('card route expands, settles and returns to the same card', (
    tester,
  ) async {
    final showCard = ValueNotifier(true);
    addTearDown(showCard.dispose);
    await tester.pumpWidget(_app(showCard: showCard));
    await tester.pumpAndSettle();
    expect(isVideoPageTransitionActive(_tag), isFalse);
    expect(pushVideoPageTransition(arguments: {'heroTag': _tag}), isNull);
    await tester.tap(find.text('open'));
    await tester.pump();
    expect(isVideoPageTransitionActive(_tag), isTrue);
    final entry = waitForVideoPageEntry(_tag);
    await tester.pump(const Duration(milliseconds: 100));
    final clip = tester.widget<ClipPath>(find.byKey(_clipKey));
    final bounds = clip.clipper!.getClip(const Size(800, 600)).getBounds();
    expect(bounds.width, greaterThan(180));
    expect(bounds.width, lessThan(800));
    await tester.pumpAndSettle();
    expect(await entry, isTrue);
    expect(find.text('detail'), findsOneWidget);
    expect(Get.arguments['heroTag'], _tag);
    Get.key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(isVideoPageTransitionActive(_tag), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('shared cover morphs and page fades onto the live source card', (
    tester,
  ) async {
    final showCard = ValueNotifier(true);
    addTearDown(showCard.dispose);
    await tester.pumpWidget(_app(showCard: showCard, sharedCover: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final openingCover = tester.widget<Positioned>(find.byKey(_sharedCoverKey));
    expect(openingCover.width, greaterThan(180));
    expect(openingCover.width, lessThan(800));
    await tester.pumpAndSettle();
    expect(find.byKey(_sharedCoverKey), findsNothing);
    Get.key.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final returningCover = tester.widget<Positioned>(
      find.byKey(_sharedCoverKey),
    );
    expect(returningCover.width, greaterThan(0));
    expect(returningCover.width, lessThan(800));
    expect(tester.widget<Opacity>(find.byKey(_opacityKey)).opacity, 1);
    await tester.pump(const Duration(milliseconds: 80));
    final opacity = tester.widget<Opacity>(find.byKey(_opacityKey)).opacity;
    expect(opacity, greaterThan(0));
    expect(opacity, lessThan(1));
    expect(find.text('open'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.byKey(_opacityKey), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cancelled entry releases waiting player and route state', (
    tester,
  ) async {
    final showCard = ValueNotifier(true);
    addTearDown(showCard.dispose);
    await tester.pumpWidget(_app(showCard: showCard));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pump();
    final entry = waitForVideoPageEntry(_tag);
    await tester.pump(const Duration(milliseconds: 20));
    Get.key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await entry, isFalse);
    expect(isVideoPageTransitionActive(_tag), isFalse);
    expect(find.text('open'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('removed source invalidates pending card without push', (
    tester,
  ) async {
    final key = GlobalKey();
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (_, shown, _) => shown
                ? SizedBox(key: key, width: 100, height: 100)
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    prepareVideoCardTransition(_tag, key.currentContext!);
    expect(hasPendingVideoCardTransition(_tag), isTrue);
    visible.value = false;
    await tester.pump();
    expect(hasPendingVideoCardTransition(_tag), isFalse);
    expect(await waitForVideoPageEntry(_tag), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
