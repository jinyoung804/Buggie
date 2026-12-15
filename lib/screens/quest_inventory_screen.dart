import 'package:flutter/material.dart';

import '../widgets/buggie_menu.dart';

const _blue = Color(0xFF29AEEF);

class QuestRecord {
  final String title;
  final DateTime endedAt;
  final int limitSeconds;
  final int usedSeconds;

  const QuestRecord(this.title, this.endedAt, this.limitSeconds, this.usedSeconds)
      : assert(limitSeconds > 0), assert(usedSeconds >= 0);

  bool get success => usedSeconds <= limitSeconds;
}

class QuestInventoryScreen extends StatelessWidget {
  final List<QuestRecord> records;
  const QuestInventoryScreen({super.key, this.records = const []});

  // 개발 미리보기에서만 사용
  factory QuestInventoryScreen.preview() {
    final now = DateTime.now();
    return QuestInventoryScreen(records: [
      QuestRecord('핸드폰 20분만 보기', now, 1200, 900),
      QuestRecord('핸드폰 1시간만 보기', now, 3600, 4500),
      QuestRecord('핸드폰 2시간만 보기', now, 7200, 5400),
      QuestRecord('공부에 집중하기', now, 1800, 1260),
      QuestRecord('SNS 10분만 보기', now.subtract(const Duration(days: 8)), 600, 480),
      QuestRecord('게임 30분만 하기', now.subtract(const Duration(days: 40)), 1800, 2100),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final month = DateTime(now.year, now.month);
    final sorted = [...records]..sort((a, b) => b.endedAt.compareTo(a.endedAt));

    Widget history(DateTime? start) {
      final items = sorted.where((r) =>
      !r.endedAt.isAfter(now) &&
          (start == null || !r.endedAt.isBefore(start))).toList();
      if (items.isEmpty) {
        return const Center(child: Text('아직 완료한 미션이 없어요.', style: TextStyle(fontSize: 16, color: Colors.black54)));
      }
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
        itemCount: items.length,
        separatorBuilder: (_, index) => const SizedBox(height: 20),
        itemBuilder: (_, index) => _QuestCard(items[index]),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFD5F0FF),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _blue,
          leading: const BuggieBackButton(),
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const FittedBox(fit: BoxFit.scaleDown, child: Text('QUEST INVENTORY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 21))),
          actions: const [BuggieMenu(inMissions: true)],
          bottom: const TabBar(
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorColor: _blue,
            indicatorWeight: 4,
            labelColor: Colors.black87,
            unselectedLabelColor: Colors.black54,
            labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            tabs: [Tab(text: 'week'), Tab(text: 'month'), Tab(text: 'entire')],
          ),
        ),
        floatingActionButton: TextButton(
          style: TextButton.styleFrom(backgroundColor: Colors.white),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('미션 기록 안내'),
              content: const Text('week는 이번 주 월요일부터, month는 이번 달 1일부터, entire는 전체 기록이에요.\n\n초록색은 제한 시간 중 사용한 비율, 빨간색은 제한 시간을 초과한 비율이에요.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('확인')),
              ],
            ),
          ),
          child: const Text('기록 안내'),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(children: [history(week), history(month), history(null)]),
        ),
      ),
    );
  }
}

class _QuestCard extends StatelessWidget {
  final QuestRecord record;
  const _QuestCard(this.record);

  @override
  Widget build(BuildContext context) {
    final ok = record.success;
    final date = record.endedAt.toLocal();
    final ratio = record.usedSeconds / record.limitSeconds;
    final value = ok ? ratio : ratio - 1;
    String time(int s) => '${s ~/ 60}분 ${s % 60}초';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 6), blurRadius: 3)],
      ),
      child: Column(children: [
        Row(children: [
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ok ? '성공한 미션' : '실패한 미션',
                  style: const TextStyle(color: _blue, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const SizedBox(height: 4),
              Text(record.title, style: const TextStyle(fontSize: 14,
                  fontWeight: FontWeight.w500, color: Colors.black87)),
              const SizedBox(height: 5),
              Text('${date.year}.${date.month}.${date.day}',
                  style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          )),
          Image.asset(ok ? 'assets/images/quest_success.png' : 'assets/images/quest_fail.png',
              width: 84, height: 78, fit: BoxFit.contain, filterQuality: FilterQuality.high, excludeFromSemantics: true),
        ]),
        const SizedBox(height: 14),
        LinearProgressIndicator(
          value: value.clamp(0.0, 1.0).toDouble(),
          backgroundColor: _blue,
          color: ok ? const Color(0xFF81D965) : const Color(0xFFFF6565),
          borderRadius: BorderRadius.circular(20),
          minHeight: 14,
          semanticsLabel: ok ? '제한 시간 대비 사용량' : '제한 시간 대비 초과량',
        ),
        const SizedBox(height: 6),
        Text('사용 ${time(record.usedSeconds)} / 제한 ${time(record.limitSeconds)}',
            style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );
  }
}
