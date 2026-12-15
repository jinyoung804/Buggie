import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/fruit_service.dart';

const _blue = Color(0xFF29AEEF);

// 미션 기록 데이터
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
      })  : assert(limitSeconds > 0),
        assert(usedSeconds >= 0);

  // 제한 시간 이내에 종료하면 성공
  bool get success => isSuccessOverride ?? (usedSeconds <= limitSeconds);
}

class QuestInventoryScreen extends StatefulWidget {
  final List<QuestRecord> records;

  const QuestInventoryScreen({
    super.key,
    this.records = const [],
  });

  // 화면 테스트용 임시 데이터
  factory QuestInventoryScreen.preview() {
    final now = DateTime.now();

    return QuestInventoryScreen(
      records: [
        QuestRecord(
          '핸드폰 20분만 보기',
          now,
          1200,
          900,
        ),
        QuestRecord(
          '핸드폰 1시간만 보기',
          now,
          3600,
          4500,
        ),
        QuestRecord(
          '핸드폰 2시간만 보기',
          now,
          7200,
          5400,
        ),
        QuestRecord(
          '공부에 집중하기',
          now,
          1800,
          1260,
        ),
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
  State<QuestInventoryScreen> createState() =>
      _QuestInventoryScreenState();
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
    final week = DateTime(
      now.year,
      now.month,
      now.day - now.weekday + 1,
    );

    // 이번 달 1일
    final month = DateTime(
      now.year,
      now.month,
    );

    // 최신 기록순 정렬
    final sorted = [..._firebaseRecords]
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));

    // 기간별 미션 기록 조회
    Widget history(DateTime? start) {
      if (_isLoading) {
        return const Center(
          child: CircularProgressIndicator(
            color: _blue,
          ),
        );
      }

      final items = sorted.where((record) {
        return !record.endedAt.isAfter(now) &&
            (start == null ||
                !record.endedAt.isBefore(start));
      }).toList();

      // 기록이 없는 경우
      if (items.isEmpty) {
        return const Center(
          child: Text(
            '아직 완료한 미션이 없어요.',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        );
      }

      // 미션 카드 리스트
      return ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: items.length,
        separatorBuilder: (_, index) {
          return const SizedBox(height: 20);
        },
        itemBuilder: (_, index) {
          return _QuestCard(items[index]);
        },
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        // 하늘색 배경
        backgroundColor: const Color(0xFFD5F0FF),

        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _blue,
          automaticallyImplyLeading: false,
          centerTitle: false,
          elevation: 0,

          // 상단 제목
          title: const Text(
            'QUEST INVENTORY',
            style: TextStyle(
              color: _blue,
              fontWeight: FontWeight.w900,
              fontSize: 21,
            ),
          ),

          // 햄버거 메뉴
          actions: [
            PopupMenuButton<int>(
              icon: const Icon(
                Icons.menu,
                size: 32,
                color: _blue,
              ),
              onSelected: (value) {
                if (value == 0) {
                  Navigator.of(context).pop();
                }

                if (value == 1) {
                  showDialog<void>(
                    context: context,
                    builder: (ctx) {
                      return AlertDialog(
                        title: const Text('미션 기록 안내'),
                        content: const Text(
                          'week는 이번 주 월요일부터의 기록이에요.\n'
                              'month는 이번 달 1일부터의 기록이에요.\n'
                              'entire는 전체 기록이에요.\n\n'
                              '초록색은 제한 시간 중 사용한 비율,\n'
                              '빨간색은 제한 시간을 초과한 비율이에요.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                            },
                            child: const Text('확인'),
                          ),
                        ],
                      );
                    },
                  );
                }
              },
              itemBuilder: (_) => [
                if (Navigator.canPop(context))
                  const PopupMenuItem(
                    value: 0,
                    child: Text('이전 화면으로'),
                  ),
                const PopupMenuItem(
                  value: 1,
                  child: Text('기록 안내'),
                ),
              ],
            ),
          ],

          // 주간 / 월간 / 전체 탭
          bottom: const TabBar(
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorColor: _blue,
            indicatorWeight: 4,
            labelColor: Colors.black87,
            unselectedLabelColor: Colors.black54,
            labelStyle: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
            tabs: [
              Tab(text: 'week'),
              Tab(text: 'month'),
              Tab(text: 'entire'),
            ],
          ),
        ),

        // 탭별 화면
        body: SafeArea(
          top: false,
          child: TabBarView(
            children: [
              history(week),
              history(month),
              history(null),
            ],
          ),
        ),
      ),
    );
  }
}

// 개별 미션 카드
class _QuestCard extends StatelessWidget {
  final QuestRecord record;

  const _QuestCard(this.record);

  @override
  Widget build(BuildContext context) {
    final ok = record.success;
    final date = record.endedAt.toLocal();

    // 사용 시간 비율 계산
    final ratio =
        record.usedSeconds / record.limitSeconds;

    // 성공 시 사용 비율, 실패 시 초과 비율
    final value = ok ? ratio : ratio - 1;

    // 초 단위를 분, 초로 변환
    String time(int seconds) {
      return '${seconds ~/ 60}분 ${seconds % 60}초';
    }

    return Container(
      padding: const EdgeInsets.all(20),

      // 흰색 카드 디자인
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
              // 미션 정보
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    // 성공 및 실패 제목
                    Text(
                      ok ? '성공한 미션' : '실패한 미션',
                      style: const TextStyle(
                        color: _blue,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 미션 이름
                    Text(
                      record.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),

                    const SizedBox(height: 5),

                    // 미션 수행 날짜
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

              // 성공 및 실패 고양이 이미지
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

          // 미션 진행 바
          LinearProgressIndicator(
            value: value.clamp(0.0, 1.0).toDouble(),

            // 진행 바 배경색
            backgroundColor: _blue,

            // 성공은 초록색, 실패는 빨간색
            color: ok
                ? const Color(0xFF81D965)
                : const Color(0xFFFF6565),

            borderRadius: BorderRadius.circular(20),
            minHeight: 14,

            semanticsLabel: ok
                ? '제한 시간 대비 사용량'
                : '제한 시간 대비 초과량',
          ),

          const SizedBox(height: 6),

          // 실제 사용 시간과 제한 시간
          Text(
            '사용 ${time(record.usedSeconds)} / '
                '제한 ${time(record.limitSeconds)}',
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}