import 'dart:io' show Platform;

import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/badge.dart';
import 'package:PiliPlus/common/widgets/image/image_save.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/common/widgets/stat/stat.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_transition.dart';
import 'package:PiliPlus/common/widgets/video_popup_menu.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/utils/app_scheme.dart';
import 'package:PiliPlus/utils/date_utils.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:PiliPlus/utils/extension/dimension_ext.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// 视频卡片 - 垂直布局
class VideoCardV extends StatefulWidget {
  final BaseRcmdVideoItemModel videoItem;
  final VoidCallback? onRemove;
  final bool enableHeroTransition;

  const VideoCardV({
    super.key,
    required this.videoItem,
    this.onRemove,
    this.enableHeroTransition = false,
  });

  static final shortFormat = DateFormat('M-d');
  static final longFormat = DateFormat('yy-M-d');

  @override
  State<VideoCardV> createState() => _VideoCardVState();
}

class _VideoCardVState extends State<VideoCardV> {
  BaseRcmdVideoItemModel get videoItem => widget.videoItem;
  VoidCallback? get onRemove => widget.onRemove;
  String? _heroTag;
  final _coverKey = GlobalKey();
  Color? _surfaceColor;
  bool _pushing = false;

  // First experiment: Android home-page ordinary videos only.
  bool get _enableHero =>
      Platform.isAndroid &&
      widget.enableHeroTransition &&
      videoItem.goto == 'av' &&
      Pref.enableHeroCoverAnimation;

  String _makeHeroTag() =>
      Utils.makeHeroTag(videoItem.cid ?? videoItem.bvid ?? videoItem.aid);

  @override
  void initState() {
    super.initState();
    if (_enableHero) _heroTag = _makeHeroTag();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_heroTag != null) _surfaceColor = transitionBackgroundOf(context);
  }

  @override
  void didUpdateWidget(covariant VideoCardV oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enableHeroTransition != oldWidget.enableHeroTransition ||
        !identical(oldWidget.videoItem, videoItem)) {
      if (_heroTag case final oldTag?) clearPendingVideoCardTransition(oldTag);
      _heroTag = _enableHero ? _makeHeroTag() : null;
      _surfaceColor = null;
    }
  }

  @override
  void dispose() {
    if (_heroTag case final tag?) clearPendingVideoCardTransition(tag);
    super.dispose();
  }

  Future<void> onPushDetail() async {
    final item = videoItem;
    final tag = _heroTag;
    if (tag == null || !_enableHero) {
      return _pushDetail(item);
    }
    if (_pushing) return;
    _pushing = true;
    final useHero = !isVideoPageTransitionActive(tag);
    if (useHero) {
      prepareVideoCardTransition(
        tag,
        context,
        coverContext: _coverKey.currentContext,
      );
    }
    try {
      await _pushDetail(item, heroTag: useHero ? tag : null);
    } catch (_) {
      if (useHero) clearPendingVideoCardTransition(tag);
      rethrow;
    } finally {
      // Ignore taps that slip through before the new route settles.
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _pushing = false;
      });
    }
  }

  Future<void> _pushDetail(
    BaseRcmdVideoItemModel videoItem, {
    String? heroTag,
  }) async {
    switch (videoItem.goto) {
      case 'bangumi':
        PageUtils.viewPgc(epId: videoItem.param!);
        break;
      case 'av':
        var bvid = videoItem.bvid ?? IdUtils.av2bv(videoItem.aid!);
        var cid = videoItem.cid;
        Dimension? dimension;
        if (videoItem is RcmdVideoItemAppModel) {
          dimension = videoItem.uri?.dimension;
        }
        if (cid == null) {
          if (await SearchHttp.ab2cWithDimension(aid: videoItem.aid, bvid: bvid)
              case final res?) {
            cid = res.cid;
            dimension ??= res.dimension;
          }
        }
        if (cid != null && (heroTag == null || mounted)) {
          final transitionTag = heroTag != null && _heroTag == heroTag
              ? heroTag
              : null;
          if (transitionTag == null && heroTag != null) {
            clearPendingVideoCardTransition(heroTag);
          }
          PageUtils.toVideoPage(
            aid: videoItem.aid,
            bvid: bvid,
            cid: cid,
            cover: videoItem.cover,
            title: videoItem.title,
            dimension: dimension,
            heroTag: transitionTag,
          );
        } else if (heroTag != null) {
          clearPendingVideoCardTransition(heroTag);
        }
        break;
      // 动态
      case 'picture':
        try {
          PiliScheme.routePushFromUrl(videoItem.uri!);
        } catch (err) {
          SmartDialog.showToast(err.toString());
        }
        break;
      default:
        if (videoItem.uri?.isNotEmpty == true) {
          PiliScheme.routePushFromUrl(videoItem.uri!);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    void onLongPress() => imageSaveDialog(
      title: videoItem.title,
      cover: videoItem.cover,
      bvid: videoItem.bvid,
    );
    Widget card = Card(
      child: InkWell(
        onTap: onPushDetail,
        onLongPress: onLongPress,
        onSecondaryTap: PlatformUtils.isMobile ? null : onLongPress,
        borderRadius: const .all(.circular(12)),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AspectRatio(
                  key: _enableHero ? _coverKey : null,
                  aspectRatio: Style.aspectRatio,
                  child: NetworkImgLayer.adaptive(
                    src: videoItem.cover,
                    borderRadius: const .vertical(top: .circular(12)),
                  ),
                ),
                if (videoItem.duration > 0)
                  PBadge(
                    bottom: 6,
                    right: 7,
                    size: .small,
                    type: .gray,
                    text: DurationUtils.formatDuration(
                      videoItem.duration,
                    ),
                  ),
              ],
            ),
            content(context),
          ],
        ),
      ),
    );
    if (_heroTag case final tag? when _enableHero) {
      card = VideoCardHero(
        tag: tag,
        surfaceColor: _surfaceColor ??= transitionBackgroundOf(context),
        child: card,
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        if (videoItem.goto == 'av')
          Positioned(
            right: -5,
            bottom: -2,
            width: 29,
            height: 29,
            child: VideoPopupMenu(
              iconSize: 17,
              videoItem: videoItem,
              onRemove: onRemove,
            ),
          ),
      ],
    );
  }

  Widget content(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Padding(
        padding: const .fromLTRB(6, 5, 6, 5),
        child: Column(
          crossAxisAlignment: .start,
          children: [
            Expanded(
              child: Text(
                videoItem.title,
                maxLines: 2,
                overflow: .ellipsis,
                style: const TextStyle(height: 1.38),
              ),
            ),
            videoStat(theme),
            Row(
              spacing: 2,
              children: [
                if (videoItem.goto == 'bangumi')
                  PBadge(
                    text: videoItem.pgcBadge,
                    isStack: false,
                    size: .small,
                    type: .line_primary,
                    fontSize: 9,
                  ),
                if (videoItem.rcmdReason != null)
                  PBadge(
                    text: videoItem.rcmdReason,
                    isStack: false,
                    size: .small,
                    type: .secondary,
                  ),
                if (videoItem.goto == 'picture')
                  const PBadge(
                    text: '动态',
                    isStack: false,
                    size: .small,
                    type: .line_primary,
                    fontSize: 9,
                  ),
                if (videoItem.isFollowed)
                  const PBadge(
                    text: '已关注',
                    isStack: false,
                    size: .small,
                    type: .secondary,
                  ),
                Expanded(
                  flex: 1,
                  child: Text(
                    videoItem.owner.name.toString(),
                    maxLines: 1,
                    overflow: .ellipsis,
                    semanticsLabel: 'UP：${videoItem.owner.name}',
                    style: TextStyle(
                      height: 1.5,
                      fontSize: theme.textTheme.labelMedium!.fontSize,
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
                if (videoItem.goto == 'av') const SizedBox(width: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget videoStat(ThemeData theme) {
    return Row(
      children: [
        StatWidget(
          type: .play,
          value: videoItem.stat.view,
        ),
        if (videoItem.goto != 'picture') ...[
          const SizedBox(width: 4),
          StatWidget(
            type: .danmaku,
            value: videoItem.stat.danmu,
          ),
        ],
        if (videoItem is RcmdVideoItemModel) ...[
          const Spacer(),
          Text.rich(
            maxLines: 1,
            TextSpan(
              style: TextStyle(
                fontSize: theme.textTheme.labelSmall!.fontSize,
                color: theme.colorScheme.outline.withValues(alpha: 0.8),
              ),
              text: DateFormatUtils.dateFormat(
                videoItem.pubdate,
                short: VideoCardV.shortFormat,
                long: VideoCardV.longFormat,
              ),
            ),
          ),
          const SizedBox(width: 2),
        ],
      ],
    );
  }
}
