import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/entry/data/repositories/synthetic_entry_repository.dart';
import '../features/entry/presentation/providers/entry_providers.dart';
import '../features/entry/presentation/view_models/entry_view_model.dart';
import '../features/entry/presentation/view_models/onsite_application_view_model.dart';
import '../features/entry/presentation/views/entry_demo_view.dart';
import '../features/entry/presentation/views/onsite_application_view.dart';
import '../features/entry/presentation/widgets/entry_dev_cases_panel.dart';
import '../features/home/models/home_show_phase.dart';
import '../features/home/presentation/widgets/home_concert_card.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_notice.dart';
import '../shared/widgets/home/home_show_card.dart';

/// dev 라우터만 생성한다. 홈과 조작 화면은 같은 경로 소유 원장을 읽는다.
/// 세션 통지 즉시 이전 원장을 폐기하고 다음 렌더에서 새 소유 범위를 만든다.
class DevHomeDemo extends ConsumerWidget {
  const DevHomeDemo({
    super.key,
    this.onBack,
    this.homeReselections,
    this.canPop = true,
    this.buildHome,
  });

  final VoidCallback? onBack;
  final Listenable? homeReselections;
  final bool canPop;
  final Widget Function(Widget)? buildHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final router = GoRouter.maybeOf(context);
    Widget ledger(bool Function() isActive) => _HomeLedgerOwner(
      key: ObjectKey(session),
      onBack: onBack,
      isActive: isActive,
      homeReselections: homeReselections,
      buildHome: buildHome,
      canPop: canPop,
    );
    if (router == null) return ledger(() => true);
    final pageKey = GoRouterState.of(context).pageKey;
    bool isActive() =>
        context.mounted &&
        router.routerDelegate.currentConfiguration.lastOrNull?.pageKey ==
            pageKey;
    // 홈 branch의 ModalRoute는 루트 갤러리나 다른 탭 아래에서도 current일 수 있다.
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, child) => ledger(isActive),
    );
  }
}

class _HomeLedgerOwner extends ConsumerStatefulWidget {
  const _HomeLedgerOwner({
    super.key,
    this.onBack,
    required this.isActive,
    this.homeReselections,
    this.buildHome,
    required this.canPop,
  });

  final VoidCallback? onBack;
  final bool Function() isActive;
  final Listenable? homeReselections;
  final Widget Function(Widget)? buildHome;
  final bool canPop;

  @override
  ConsumerState<_HomeLedgerOwner> createState() => _HomeLedgerOwnerState();
}

class _HomeLedgerOwnerState extends ConsumerState<_HomeLedgerOwner> {
  DateTime _now = DateTime.utc(2026, 11, 28, 9, 30);
  late final _repository = SyntheticEntryRepository(clock: () => _now);

  @override
  void dispose() {
    _repository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (previous, next) => _repository.dispose());
    return ProviderScope(
      overrides: [entryRepositoryProvider.overrideWithValue(_repository)],
      child: _HomeNavigation(
        now: () => _now,
        setNow: (now) => _now = now,
        onBack: widget.onBack,
        isActive: widget.isActive,
        homeReselections: widget.homeReselections,
        buildHome: widget.buildHome,
        canPop: widget.canPop,
      ),
    );
  }
}

enum _Surface { home, application, entry }

class _HomeNavigation extends ConsumerStatefulWidget {
  const _HomeNavigation({
    required this.now,
    required this.setNow,
    required this.isActive,
    this.onBack,
    this.homeReselections,
    this.buildHome,
    required this.canPop,
  });

  final DateTime Function() now;
  final ValueChanged<DateTime> setNow;
  final VoidCallback? onBack;
  final bool Function() isActive;
  final Listenable? homeReselections;
  final Widget Function(Widget)? buildHome;
  final bool canPop;

  @override
  ConsumerState<_HomeNavigation> createState() => _HomeNavigationState();
}

class _HomeNavigationState extends ConsumerState<_HomeNavigation> {
  late final _repository = ref.read(entryRepositoryProvider);
  late void Function() _unlisten;
  _Surface _surface = _Surface.home;
  _Surface _applicationOrigin = _Surface.home;
  int _revision = 0;
  bool _emptySchedule = false;

  @override
  void initState() {
    super.initState();
    _listen();
    widget.homeReselections?.addListener(_returnHome);
  }

  void _listen() {
    final observed = _repository.scope;
    _unlisten = _repository.listenChanges(observed, () {
      if (!identical(observed, _repository.scope)) {
        _unlisten();
        _listen();
        ref.invalidate(entryViewModelProvider);
        ref.invalidate(onsiteApplicationViewModelProvider);
        _surface = _Surface.home;
        _applicationOrigin = _Surface.home;
      }
      if (mounted) setState(() => _revision++);
    });
  }

  @override
  void dispose() {
    widget.homeReselections?.removeListener(_returnHome);
    _unlisten();
    super.dispose();
  }

  HomeShowPhase get _phase => HomeShowPhase.at(
    now: widget.now(),
    salesStart: DateTime.utc(2026, 11, 20),
    showStart: DateTime.utc(2026, 11, 28, 10),
    // 권한 없음(null)을 판매 마감(false)으로 해석하지 않는다.
    onsiteOpen: _repository.onsiteSalesOpen(_repository.scope) ?? true,
  );

  void _move(_Surface surface) => setState(() {
    _surface = surface;
    _revision++;
  });

  void _returnHome() {
    if (!mounted || !widget.isActive()) return;
    ref.read(onsiteApplicationViewModelProvider.notifier).discardDraft();
    ref.read(entryViewModelProvider.notifier).closeSearch();
    _applicationOrigin = _Surface.home;
    _move(_Surface.home);
  }

  void _case(DateTime now, {bool open = true}) {
    widget.setNow(now);
    _repository.setOnsiteSalesOpen(_repository.scope, open: open);
    setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) {
    // 표면 전환 중에도 VM을 유지한다. 쓰기 원장은 항상 하나다.
    final entryState = ref.watch(entryViewModelProvider);
    final onsiteState = ref.watch(onsiteApplicationViewModelProvider);
    final scope = _repository.scope;
    final revision = _revision;
    final surface = _surface;
    bool current() =>
        mounted &&
        widget.isActive() &&
        identical(scope, _repository.scope) &&
        revision == _revision &&
        surface == _surface &&
        identical(entryState, ref.read(entryViewModelProvider)) &&
        identical(onsiteState, ref.read(onsiteApplicationViewModelProvider));
    void home() {
      if (!current()) return;
      _returnHome();
    }

    if (surface == _Surface.application) {
      bool ready() {
        if (!current()) return false;
        final onsite = ref.read(onsiteApplicationViewModelProvider);
        return identical(onsite.scope, scope) &&
            onsite.request == null &&
            onsite.review == null &&
            _repository.totals(scope) != null;
      }

      return OnsiteApplicationView(
        isActive: () =>
            mounted && widget.isActive() && _surface == _Surface.application,
        onBack: () {
          if (!current()) return;
          ref.read(onsiteApplicationViewModelProvider.notifier).discardDraft();
          ref.read(entryViewModelProvider.notifier).closeSearch();
          _move(_applicationOrigin);
        },
        onLookup: () {
          if (!ready()) return;
          final vm = ref.read(entryViewModelProvider.notifier);
          vm.closeSearch();
          vm.openSearch();
          vm.search('현장 합성 관객');
          _move(_Surface.entry);
        },
        onInspectBooking: (id) {
          if (!ready() || _repository.inspectBooking(scope, id).guest == null) {
            return;
          }
          final vm = ref.read(entryViewModelProvider.notifier);
          vm.closeSearch();
          vm.openBooking(id);
          _move(_Surface.entry);
        },
      );
    }
    if (surface == _Surface.entry) {
      return EntryDemoView(
        onBack: home,
        canPop: false,
        isActive: () =>
            mounted && widget.isActive() && _surface == _Surface.entry,
        onOpenOnsite: _repository.onsiteApplications(scope) == null
            ? null
            : () {
                if (!current() ||
                    _repository.onsiteApplications(scope) == null) {
                  return;
                }
                ref.read(entryViewModelProvider.notifier).closeSearch();
                _applicationOrigin = _Surface.entry;
                _move(_Surface.application);
              },
      );
    }
    final applications = _repository.applicationTotals(scope);
    final totals = _repository.totals(scope);
    final phase = _phase;
    final existingListOnly =
        phase == HomeShowPhase.dayClosed &&
        totals == null &&
        _repository.onsiteApplications(scope) != null;
    final day =
        phase == HomeShowPhase.dayOpen || phase == HomeShowPhase.dayClosed;
    final List<HomeShowStat> stats = day
        ? [
            if (totals != null) ...[
              (label: '입장 인원', value: '${totals.entered}명'),
              (label: '입금 확인 인원', value: '${totals.confirmed}명'),
            ],
          ]
        : [
            if (applications != null) ...[
              (label: '신청', value: '${applications.applications}건'),
              (label: '입금 대기', value: '${applications.pending}건'),
            ],
          ];
    final operations = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x4,
          children: [
            const AppNotice(message: 'DEV · 합성 공연 · 실제 신청·입금·입장이 아닙니다.'),
            HomeConcertCard(
              phase: phase,
              title: scope.concertId == 'demo-concert' ? '합성 공연' : '다른 합성 공연',
              details: day
                  ? const ['11.28', '공연 19:00', '입장 18:00']
                  : const ['2026.11.28', '서울', '2팀'],
              bands: const [
                (name: '합성 밴드', image: null),
                (name: '예시 밴드', image: null),
              ],
              stats: stats,
              nextSchedule: (
                label: '다음 일정',
                value: _emptySchedule ? '일정 없음' : '11.28 리허설',
              ),
              canReadStatus: totals != null,
              canReadSales: _repository.onsiteSalesOpen(scope) != null,
              entryLabel: existingListOnly ? '현장 신청 목록' : '현장 입장',
              onApplication:
                  phase == HomeShowPhase.dayOpen &&
                      _repository.onsiteSalesOpen(scope) == true
                  ? () {
                      if (!current() ||
                          _phase != HomeShowPhase.dayOpen ||
                          _repository.onsiteSalesOpen(scope) != true) {
                        return;
                      }
                      ref
                          .read(onsiteApplicationViewModelProvider.notifier)
                          .openApplicationSheet();
                      _applicationOrigin = _Surface.home;
                      _move(_Surface.application);
                    }
                  : null,
              onEntry: totals == null && !existingListOnly
                  ? null
                  : () {
                      if (!current() ||
                          (_phase != HomeShowPhase.dayOpen &&
                              _phase != HomeShowPhase.dayClosed)) {
                        return;
                      }
                      if (_repository.totals(scope) != null) {
                        ref.read(entryViewModelProvider.notifier).closeSearch();
                        _move(_Surface.entry);
                      } else if (_phase == HomeShowPhase.dayClosed &&
                          _repository.onsiteApplications(scope) != null) {
                        _applicationOrigin = _Surface.home;
                        _move(_Surface.application);
                      }
                    },
            ),
          ],
        ),
        EntryDevCasesPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              for (final item in [
                (
                  key: 'beforeSales',
                  label: '판매 전',
                  now: DateTime.utc(2026, 11, 19),
                  open: true,
                ),
                (
                  key: 'selling',
                  label: '판매 중',
                  now: DateTime.utc(2026, 11, 27, 14, 59),
                  open: true,
                ),
                (
                  key: 'dayOpen',
                  label: '공연 당일',
                  now: DateTime.utc(2026, 11, 28, 9, 30),
                  open: true,
                ),
                (
                  key: 'dayClosed',
                  label: '현장 판매 마감',
                  now: DateTime.utc(2026, 11, 28, 9, 30),
                  open: false,
                ),
                (
                  key: 'midnight',
                  label: 'KST 11.28 00:00',
                  now: DateTime.utc(2026, 11, 27, 15),
                  open: true,
                ),
              ])
                AppButton(
                  key: ValueKey('home_case_${item.key}'),
                  label: 'DEV · ${item.label}',
                  variant: AppButtonVariant.weak,
                  onPressed: () {
                    if (current()) _case(item.now, open: item.open);
                  },
                ),
              AppButton(
                key: const ValueKey('home_empty_schedule'),
                label: 'DEV · 빈 일정 전환',
                variant: AppButtonVariant.weak,
                onPressed: () {
                  if (!current()) return;
                  setState(() {
                    _emptySchedule = !_emptySchedule;
                    _revision++;
                  });
                },
              ),
              for (final actor in [
                'demo-operator',
                'demo-deposit-only',
                'demo-denied',
              ])
                AppButton(
                  key: ValueKey('home_actor_$actor'),
                  label: 'DEV · $actor',
                  variant: AppButtonVariant.weak,
                  onPressed: () {
                    if (!current()) return;
                    _repository.activate(scope.concertId, actor);
                  },
                ),
              AppButton(
                key: const ValueKey('home_other_concert'),
                label: 'DEV · 공연 전환',
                variant: AppButtonVariant.weak,
                onPressed: () {
                  if (!current()) return;
                  _repository.activate(
                    scope.concertId == 'demo-concert'
                        ? 'demo-other-concert'
                        : 'demo-concert',
                    scope.actorId,
                  );
                },
              ),
              if (widget.onBack case final back?)
                AppButton(
                  key: const ValueKey('home_preview_back'),
                  label: '프리뷰 닫기',
                  variant: AppButtonVariant.weak,
                  onPressed: () {
                    if (current()) back();
                  },
                ),
            ],
          ),
        ),
      ],
    );
    final page =
        widget.buildHome?.call(operations) ??
        Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.x4),
              child: operations,
            ),
          ),
        );
    final onBack = widget.onBack;
    if (onBack == null) return page;
    void exitPreview() {
      if (current() && !widget.canPop) onBack();
    }

    final popPage = PopScope<Object?>(
      canPop: !widget.isActive() || widget.canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) exitPreview();
      },
      child: page,
    );
    if (Router.maybeOf(context) == null) return popPage;
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!current() || widget.canPop) return false;
        exitPreview();
        return true;
      },
      child: popPage,
    );
  }
}
