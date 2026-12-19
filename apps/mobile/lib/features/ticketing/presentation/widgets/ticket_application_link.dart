import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/sdk/image_gallery.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import '../providers/live_ticket_page_providers.dart';
import 'ticket_price_format.dart';

/// 열기, 복사, 공유, 현장 QR은 모두 동일한 공개 신청 주소를 사용한다.
Future<void> openTicketApplication(
  BuildContext context,
  WidgetRef ref,
  Uri uri,
) async {
  try {
    if (await ref.read(ticketLinkOpenerProvider).openWeb(uri.toString())) {
      return;
    }
  } catch (_) {
    // 브라우저가 없거나 운영체제가 열기를 거절해도 주소를 복사할 수 있다.
  }
  if (context.mounted) {
    showAppToast(context, '신청 페이지를 열지 못했어요. 링크를 복사해 브라우저에서 열어 주세요.');
  }
}

Rect? _shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

Future<void> shareTicketApplication(
  BuildContext context,
  WidgetRef ref,
  Uri uri,
) async {
  try {
    await ref
        .read(ticketShareSheetProvider)
        .shareText(uri.toString(), origin: _shareOrigin(context));
  } catch (_) {
    if (context.mounted) showAppToast(context, '공유 화면을 열지 못했어요. 링크를 복사해 주세요.');
  }
}

/// Figma 2216:136026 / 2217:124599. 공개 링크만 인코딩하며 입장 처리용 QR과 구분한다.
class TicketApplicationLinkPanel extends ConsumerStatefulWidget {
  const TicketApplicationLinkPanel({
    super.key,
    required this.uri,
    required this.concertTitle,
    required this.page,
    required this.onClose,
    this.created = false,
  });

  final Uri uri;
  final LiveTicketPage page;
  final String? concertTitle;
  final VoidCallback onClose;
  final bool created;

  @override
  ConsumerState<TicketApplicationLinkPanel> createState() =>
      _TicketApplicationLinkPanelState();
}

enum _ImageAction { save, share }

class _TicketApplicationLinkPanelState
    extends ConsumerState<TicketApplicationLinkPanel> {
  final _qr = GlobalKey();
  _ImageAction? _exporting;
  bool _copied = false;

  Future<void> _copy() async {
    final uri = widget.uri;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted && uri == widget.uri) setState(() => _copied = true);
    } catch (_) {
      if (mounted) showAppToast(context, '링크를 복사하지 못했어요.');
    }
  }

  Future<void> _export(BuildContext button, _ImageAction action) async {
    final save = action == _ImageAction.save;
    if (_exporting != null) return;
    final boundary = _qr.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    final origin = _shareOrigin(button);
    final uri = widget.uri;
    setState(() => _exporting = action);
    try {
      // 카드와 확대 화면에서 내보내는 QR은 같은 크기의 PNG다.
      final image = await boundary.toImage(
        pixelRatio: 960 / boundary.size.width,
      );
      final ByteData? bytes;
      try {
        bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        image.dispose();
      }
      if (!mounted || uri != widget.uri) return;
      if (bytes == null) throw StateError('QR 이미지 생성 실패');
      final png = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      if (!save) {
        await ref.read(ticketShareSheetProvider).sharePng(png, origin: origin);
        return;
      }
      final result = await ref
          .read(ticketImageGalleryProvider)
          .savePng(png, name: 'highfive-ticket');
      if (!mounted || uri != widget.uri) return;
      showAppToast(context, switch (result) {
        ImageSaveResult.saved => 'QR 이미지를 사진에 저장했어요.',
        ImageSaveResult.denied => '사진 저장 권한을 허용하거나 공유하기를 이용해 주세요.',
        ImageSaveResult.storageFull => '기기 저장 공간이 부족해요.',
        ImageSaveResult.failed => 'QR 이미지를 저장하지 못했어요.',
      });
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          save ? 'QR 이미지를 저장하지 못했어요.' : 'QR 이미지를 공유하지 못했어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  Widget _code({required bool compact}) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(
        compact ? AppRadius.xs : AppRadius.xl,
      ),
      child: RepaintBoundary(
        key: _qr,
        child: QrImageView(
          key: const ValueKey('ticketLink_qr'),
          data: widget.uri.toString(),
          size: compact ? 120 : 240,
          padding: EdgeInsets.all(compact ? AppSpacing.x3 : AppSpacing.x6),
          backgroundColor: colors.staticWhite,
          eyeStyle: QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: colors.staticBlack,
          ),
          dataModuleStyle: QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: colors.staticBlack,
          ),
          semanticsLabel: '관객이 스캔해 신청 페이지를 여는 QR',
        ),
      ),
    );
  }

  Widget _address() => Material(
    color: context.colors.fillStrong,
    borderRadius: BorderRadius.circular(AppRadius.md),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x4,
        AppSpacing.x2,
        AppSpacing.x2,
        AppSpacing.x2,
      ),
      child: Row(
        spacing: AppSpacing.x2,
        children: [
          Expanded(
            child: Semantics(
              link: true,
              child: InkWell(
                key: const ValueKey('ticketLink_open'),
                onTap: () => openTicketApplication(context, ref, widget.uri),
                child: Text(
                  widget.uri.toString(),
                  style: context.textStyles.body1Medium,
                  maxLines: widget.created ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          AppButton(
            key: const ValueKey('ticketLink_copy'),
            label: _copied ? '복사 완료' : '복사',
            size: AppButtonSize.small,
            variant: AppButtonVariant.weak,
            onPressed: _copy,
          ),
        ],
      ),
    ),
  );

  Widget _shareLink() => Builder(
    builder: (button) => AppButton(
      key: const ValueKey('ticketLink_share'),
      label: '링크 공유하기',
      size: widget.created ? AppButtonSize.compactLarge : AppButtonSize.medium,
      onPressed: () => shareTicketApplication(button, ref, widget.uri),
    ),
  );

  Widget _imageActions() {
    Widget action(_ImageAction type) {
      final save = type == _ImageAction.save;
      return Builder(
        builder: (button) => AppButton(
          key: ValueKey(
            save ? 'ticketLink_saveImage' : 'ticketLink_shareImage',
          ),
          label: save
              ? '이미지 저장'
              : widget.created
              ? '공유하기'
              : 'QR 공유하기',
          size: widget.created ? AppButtonSize.small : AppButtonSize.medium,
          variant: AppButtonVariant.weak,
          onRaisedSurface: widget.created,
          loading: _exporting == type,
          onPressed: _exporting == null ? () => _export(button, type) : null,
        ),
      );
    }

    if (widget.created) {
      return Wrap(
        spacing: AppSpacing.x1_5,
        runSpacing: AppSpacing.x1_5,
        children: [action(_ImageAction.save), action(_ImageAction.share)],
      );
    }
    return Row(
      spacing: AppSpacing.x2,
      children: [
        Expanded(child: action(_ImageAction.save)),
        Expanded(child: action(_ImageAction.share)),
      ],
    );
  }

  Widget _createdCard(TextStyle help) {
    final text = context.textStyles;
    final title = widget.concertTitle;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x2_5),
      decoration: BoxDecoration(
        color: context.colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.x2,
            children: [
              if (title != null && title.trim().isNotEmpty)
                Text(
                  title,
                  style: text.body1SemiBold,
                  maxLines: widget.created ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                ),
              Text('신청 링크 QR', style: help),
              _imageActions(),
            ],
          );
          final fontSize = text.body1Regular.fontSize!;
          if (box.maxWidth < 270 ||
              MediaQuery.textScalerOf(context).scale(fontSize) >
                  fontSize * 1.3) {
            return Column(
              spacing: AppSpacing.x3,
              children: [_code(compact: true), details],
            );
          }
          return Row(
            spacing: AppSpacing.x2_5,
            children: [
              _code(compact: true),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }

  Widget _priceDetails() {
    final colors = context.colors;
    final text = context.textStyles;
    Widget line(String label, String value) => Row(
      spacing: AppSpacing.x3,
      children: [
        Text(
          label,
          style: text.body1Regular.copyWith(color: colors.labelAlternative),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: text.body1Regular,
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.x4),
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        spacing: AppSpacing.x2,
        children: [
          line('티켓 가격', formatTicketPrice(widget.page.price)),
          if (widget.page.price != null) line('입금 계좌', '신청 완료 후 안내'),
          line('신청 마감', ticketClosingTime(widget.page.autoClosesAt)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    final help = text.caption1Regular.copyWith(color: colors.labelAlternative);
    final label = widget.concertTitle;
    final page = widget.page;
    final heading = text.body1SemiBold;
    return Column(
      key: const ValueKey('ticketLink_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        if (widget.created) ...[
          Column(
            spacing: AppSpacing.x2,
            children: [
              AppIcon(
                AppIcons.checkCircleLarge,
                size: 60,
                color: colors.selectionBackground,
              ),
              Text(
                '티켓 신청 페이지가 만들어졌어요',
                textAlign: TextAlign.center,
                style: text.title2Bold,
              ),
              Text(
                '링크를 공유하면 관객이 로그인 없이 바로 신청할 수 있어요.',
                textAlign: TextAlign.center,
                style: help,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.x4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              Text('티켓 신청 페이지 링크', style: heading),
              _address(),
            ],
          ),
          _shareLink(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x1_5,
            children: [
              const SizedBox(height: AppSpacing.x1),
              Text('티켓 신청 페이지 QR', style: heading),
              Text('공연 당일 현장에서 이 QR을 보여주면 관객이 바로 신청할 수 있어요.', style: help),
              _createdCard(help),
            ],
          ),
          const SizedBox(height: AppSpacing.x4),
        ] else ...[
          Text(
            '티켓 신청 페이지 QR',
            style: text.title2Bold,
            textAlign: TextAlign.center,
          ),
          if (label != null && label.trim().isNotEmpty)
            Text(label, textAlign: TextAlign.center, style: text.head),
          Text(
            '${ticketClosingTime(page.autoClosesAt)} · ${switch (page.status) {
              TicketSalesStatus.open => '남은 자리 ${page.remainingCount}석',
              TicketSalesStatus.paused => '일시중지',
              TicketSalesStatus.closed => '판매 마감',
            }}',
            textAlign: TextAlign.center,
            style: text.body1Regular.copyWith(color: colors.labelSupporting),
          ),
          Center(child: _code(compact: false)),
          _priceDetails(),
          _address(),
          _imageActions(),
          _shareLink(),
        ],
        AppButton(
          key: const ValueKey('ticketLink_close'),
          label: widget.created ? '합동공연 페이지로 돌아가기' : '닫기',
          size: widget.created
              ? AppButtonSize.compactLarge
              : AppButtonSize.large,
          variant: AppButtonVariant.weak,
          onRaisedSurface: !widget.created,
          onPressed: widget.onClose,
        ),
      ],
    );
  }
}
