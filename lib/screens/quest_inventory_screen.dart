import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../widgets/buggie_menu.dart';
import '../services/fruit_service.dart';

const _blue = Color(0xFF29AEEF);

class QuestRecord {
  final String title;
  final DateTime endedAt;
  final int limitSeconds;
  final int usedSeconds;
  final bool? isSuccessOverride;

  const QuestRecord(
    this.title,
    this.endedAt,
    this.limitSeconds,
    this.usedSeconds, {
    this.isSuccessOverride,
  }) : assert(limitSeconds > 0),
       assert(usedSeconds >= 0);

  // 제한 시간 이내에 종료하면 성공
  bool get success => isSuccessOverride ?? (usedSeconds <= limitSeconds);
}

class QuestInventoryScreen extends StatefulWidget {
  final List<QuestRecord> records;
  const QuestInventoryScreen({super.key, this.records = const []});

  // 개발 미리보기에서만 사용
  factory QuestInventoryScreen.preview() {
    final now = DateTime.now();
    return QuestInventoryScreen(
      records: [
        QuestRecord('핸드폰 20분만 보기', now, 1200, 900),
        QuestRecord('핸드폰 1시간만 보기', now, 3600, 4500),
        QuestRecord('핸드폰 2시간만 보기', now, 7200, 5400),
        QuestRecord('공부에 집중하기', now, 1800, 1260),
        QuestRecord(
          'SNS 10분만 보기',
          now.subtract(const Duration(days: 8)),
          600,
          480,
        ),
        QuestRecord(
          '게임 30분만 하기',
          now.subtract(const Duration(days: 40)),
          1800,
          2100,
        ),
      ],
    );
  }

  @override
  State<QuestInventoryScreen> createState() => _QuestInventoryScreenState();
}

class _QuestInventoryScreenState extends State<QuestInventoryScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  List<QuestRecord> _firebaseRecords = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (widget.records.isNotEmpty) {
      _firebaseRecords = widget.records;
      _isLoading = false;
    } else {
      _loadFirebaseRecords();
    }
  }

  Future<void> _loadFirebaseRecords() async {
    final rawList = await _firebaseService.getMissionHistory();
    final List<QuestRecord> loaded = [];

    for (final item in rawList) {
      if (item is! Map) continue;

      final String title =
          (item['missionName'] as String?)?.trim().isNotEmpty == true
          ? (item['missionName'] as String).trim()
          : '이름 없는 미션';

      DateTime endedAt = DateTime.now();
      final endTimeRaw = item['endTime'];
      if (endTimeRaw is Timestamp) {
        endedAt = endTimeRaw.toDate();
      } else if (endTimeRaw is DateTime) {
        endedAt = endTimeRaw;
      }

      final int limitMinutes = (item['limitMinutes'] as num?)?.toInt() ?? 30;
      final int limitSeconds =
          (item['limitSeconds'] as num?)?.toInt() ?? (limitMinutes * 60);
      final int usedSeconds = (item['actualSeconds'] as num?)?.toInt() ?? 0;
      final bool? isSuccess = item['isSuccess'] as bool?;

      loaded.add(
        QuestRecord(
          title,
          endedAt,
          limitSeconds > 0 ? limitSeconds : 1,
          usedSeconds < 0 ? 0 : usedSeconds,
          isSuccessOverride: isSuccess,
        ),
      );
    }

    if (!mounted) return;
    setState(() {
      _firebaseRecords = loaded;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // 이번 주 월요일
    final week = DateTime(now.year, now.month, now.day - now.weekday + 1);

    // 이번 달 1일
    final month = DateTime(now.year, now.month);

    // 최신 기록순 정렬
    final sorted = [..._firebaseRecords]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));

    // 기간별 미션 기록 조회
    Widget history(DateTime? start) {
      if (_isLoading) {
        return const Center(child: CircularProgressIndicator(color: _blue));
      }

      final items = sorted.where((record) {
        return !record.endedAt.isAfter(now) &&
            (start == null || !record.endedAt.isBefore(start));
      }).toList();

      // 기록이 없는 경우
      if (items.isEmpty) {
        return const Center(
          child: Text(
            '아직 완료한 미션이 없어요.',
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
        );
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
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'QUEST INVENTORY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 21),
            ),
          ),
          actions: const [BuggieMenu(inMissions: true)],
          bottom: const TabBar(
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorColor: _blue,
            indicatorWeight: 4,
            labelColor: Colors.black87,
            unselectedLabelColor: Colors.black54,
            labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            tabs: [
              Tab(text: 'week'),
              Tab(text: 'month'),
              Tab(text: 'entire'),
            ],
          ),
        ),
        floatingActionButton: TextButton(
          style: TextButton.styleFrom(backgroundColor: Colors.white),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('미션 기록 안내'),
              content: const Text(
                'week는 이번 주 월요일부터, month는 이번 달 1일부터, entire는 전체 기록이에요.\n\n초록색은 제한 시간 중 사용한 비율, 빨간색은 제한 시간을 초과한 비율이에요.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('확인'),
                ),
              ],
            ),
          ),
          child: const Text('기록 안내'),
        ),
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [history(week), history(month), history(null)],
          ),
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
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            offset: Offset(0, 6),
            blurRadius: 3,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ok ? '성공한 미션' : '실패한 미션',
                      style: const TextStyle(
                        color: _blue,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      record.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${date.year}.${date.month}.${date.day}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Image.asset(
                ok
                    ? 'assets/images/quest_success.png'
                    : 'assets/images/quest_fail.png',
                width: 84,
                height: 78,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                excludeFromSemantics: true,
              ),
            ],
          ),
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
          Text(
            '사용 ${time(record.usedSeconds)} / 제한 ${time(record.limitSeconds)}',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
