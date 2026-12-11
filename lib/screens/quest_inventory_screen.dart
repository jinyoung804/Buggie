import 'package:flutter/material.dart';

// 1. DB 연동을 고려한 데이터 모델 정의
class QuestItem {
  final String id;
  final String title; // 예: '성공한 미션', '실패한 미션'
  final String description; // 예: '핸드폰 20분만 보기'
  final bool isSuccess; // 성공 여부
  final double progress; // 진행률 (0.0 ~ 1.0)
  final String filterType; // 'week', 'month', 'entire'
  final String? iconAsset; // 아이콘 경로 (필요시 사용)

  QuestItem({
    required this.id,
    required this.title,
    required this.description,
    required this.isSuccess,
    required this.progress,
    required this.filterType,
    this.iconAsset,
  });

  // 추후 Firestore DB 연동 시 사용할 map 변환 메서드 (미리 구조화)
  factory QuestItem.fromMap(Map<String, dynamic> map, String docId) {
    return QuestItem(
      id: docId,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      isSuccess: map['isSuccess'] ?? true,
      progress: (map['progress'] ?? 0.0).toDouble(),
      filterType: map['filterType'] ?? 'week',
    );
  }
}

class QuestInventoryScreen extends StatefulWidget {
  const QuestInventoryScreen({super.key});

  @override
  State<QuestInventoryScreen> createState() => _QuestInventoryScreenState();
}

class _QuestInventoryScreenState extends State<QuestInventoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // DB 연동 전 임시 데이터 (디자인 이미지 기반)
  final List<QuestItem> _dummyQuests = [
    QuestItem(
      id: '1',
      title: '성공한 미션',
      description: '핸드폰 20분만 보기',
      isSuccess: true,
      progress: 0.75,
      filterType: 'week',
    ),
    QuestItem(
      id: '2',
      title: '실패한 미션',
      description: '핸드폰 1시간만 보기',
      isSuccess: false,
      progress: 0.45,
      filterType: 'week',
    ),
    QuestItem(
      id: '3',
      title: '성공한 미션',
      description: '핸드폰 2시간만 보기',
      isSuccess: true,
      progress: 0.75,
      filterType: 'week',
    ),
    QuestItem(
      id: '4',
      title: '성공한 미션',
      description: '공부 빡집중하기!!',
      isSuccess: true,
      progress: 0.75,
      filterType: 'week',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFD6EFFF), // 이미지 배경 색상 (연파랑)
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'QUEST INVENTORY',
          style: TextStyle(
            color: Color(0xFF3DA9FC),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu, color: Color(0xFF3DA9FC), size: 28),
            onPressed: () {},
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.black,
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF3DA9FC),
          indicatorWeight: 4,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          tabs: const [
            Tab(text: 'week'),
            Tab(text: 'month'),
            Tab(text: 'entire'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildQuestList('week'),
          _buildQuestList('month'),
          _buildQuestList('entire'),
        ],
      ),
    );
  }

  // 탭별 퀘스트 리스트 빌더
  Widget _buildQuestList(String filter) {
    // 탭 구분에 따라 데이터 필터링
    final filteredList =
    _dummyQuests.where((q) => q.filterType == filter || filter == 'entire').toList();

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: filteredList.length,
      itemBuilder: (context, index) {
        return _buildQuestCard(filteredList[index]);
      },
    );
  }

  // 퀘스트 카드 위젯 (이미지 레이아웃 구현)
  Widget _buildQuestCard(QuestItem quest) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 텍스트 정보 (미션 제목 & 설명)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    quest.title,
                    style: const TextStyle(
                      color: Color(0xFF3DA9FC),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    quest.description,
                    style: TextStyle(
                      color: Colors.grey[800],
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              // 고양이 캐릭터 이모지/이미지 영역
              _buildCatAvatar(quest.isSuccess),
            ],
          ),
          const SizedBox(height: 12),
          // 진행률 프로그레스 바
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: quest.progress,
              minHeight: 12,
              backgroundColor: const Color(0xFF3DA9FC), // 바탕색 (파란색)
              valueColor: AlwaysStoppedAnimation<Color>(
                quest.isSuccess
                    ? const Color(0xFF7CE468) // 성공 시 연두색
                    : const Color(0xFFFF6565), // 실패 시 빨간색
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 고양이 얼굴 (에셋 이미지 연결 전 기본 그래픽 및 눈물 표현)
  Widget _buildCatAvatar(bool isSuccess) {
    return Stack(
      alignment: Alignment.center,
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: isSuccess ? Colors.grey[300] : const Color(0xFFFFE3B3),
          child: Icon(
            Icons.pets,
            color: isSuccess ? Colors.grey[700] : Colors.orange[700],
            size: 30,
          ),
        ),
        if (!isSuccess)
          const Positioned(
            bottom: 6,
            child: Text('💧', style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}