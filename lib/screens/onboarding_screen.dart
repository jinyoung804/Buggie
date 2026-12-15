import 'package:flutter/material.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({
    super.key,
    required this.onComplete,
  });

  @override
  State<OnboardingScreen> createState() =>
      _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const String path = 'assets/images/onboarding';

  final PageController _pageController = PageController();

  late final AnimationController _animationController;
  late final Animation<double> _floatingAnimation;

  int _currentPage = 0;

  // 온보딩 페이지별 이미지 및 위치 설정
  final List<_GuidePage> _pages = const [
    // 1페이지 : 부기 소개
    _GuidePage(
      guideImage: 'guide_1.png',
      top: 0,
      left: 0,
      width: 1.0,
      description: '만나서 반가워요! 저는 애벌레 부기예요!',
    ),

    // 2페이지 : 배고픈 부기
    _GuidePage(
      guideImage: 'guide_2.png',
      top: 0,
      left: 0,
      width: 1.0,
      description: '스마트폰을 오래 사용할수록 배가 고파져요!',
    ),

    // 3페이지 : 과일 선택
    _GuidePage(
      backgroundImage: 'background_3.png',
      guideImage: 'guide_3.png',
      top: 0.17,
      left: 0.09,
      width: 0.82,
      description: '지키고 싶은 과일을 선택해 주세요.',
    ),

    // 4페이지 : 타이머 및 미션 설정
    _GuidePage(
      backgroundImage: 'background_4.png',
      guideImage: 'guide_4.png',
      top: 0.24,
      left: 0.22,
      width: 0.72,
      description: '미션을 입력하고 타이머를 시작해 주세요.',
    ),

    // 5페이지 : 과일 오염도
    _GuidePage(
      backgroundImage: 'background_5.png',
      guideImage: 'guide_5.png',
      top: 0.15,
      left: 0.10,
      width: 0.87,
      description: '약속한 시간이 지나면 과일을 갉아 먹어요!',
    ),
  ];

  @override
  void initState() {
    super.initState();

    // 부기가 살짝 움직이는 애니메이션
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _floatingAnimation = Tween<double>(
      begin: 0,
      end: 5,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animationController.dispose();

    super.dispose();
  }

  // 다음 페이지 이동
  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _pages.length - 1;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF7F1),

      body: Stack(
        children: [
          // 온보딩 페이지
          Positioned.fill(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _pages.length,

              onPageChanged: (index) {
                setState(() {
                  _currentPage = index;
                });
              },

              itemBuilder: (context, index) {
                final page = _pages[index];

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,

                  // 화면을 터치해도 다음 페이지로 이동
                  onTap: index == _pages.length - 1
                      ? null
                      : _nextPage,

                  child: _buildPage(page),
                );
              },
            ),
          ),

          // 마지막 페이지 시작하기 버튼
          if (isLastPage)
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 55,
              child: Center(
                child: _buildStartButton(),
              ),
            ),

          // 하단 페이지 인디케이터
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.paddingOf(context).bottom + 24,
            child: _buildPageIndicator(),
          ),
        ],
      ),
    );
  }

  // 개별 페이지 화면 구성
  Widget _buildPage(_GuidePage page) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // 기본 베이지색 배경
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0xFFFAF7F1),
              ),
            ),

            // 3~5페이지 배경 이미지
            // 피그마에서 이미 불투명도 50% 적용
            if (page.backgroundImage != null)
              Positioned.fill(
                child: Image.asset(
                  '$path/${page.backgroundImage}',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                ),
              ),

            // 말풍선 및 애벌레 이미지
            Positioned(
              top: page.top == 0
                  ? MediaQuery.paddingOf(context).top
                  : h * page.top,
              left: w * page.left,
              width: w * page.width,

              child: AnimatedBuilder(
                animation: _floatingAnimation,

                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(
                      0,
                      _floatingAnimation.value,
                    ),
                    child: child,
                  );
                },

                child: Image.asset(
                  '$path/${page.guideImage}',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  semanticLabel: page.description,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // 하단 페이지 표시 동그라미
  Widget _buildPageIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,

      children: List.generate(
        _pages.length,
            (index) {
          final isSelected = _currentPage == index;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),

            margin: const EdgeInsets.symmetric(
              horizontal: 3,
            ),

            width: 9,
            height: 9,

            decoration: BoxDecoration(
              shape: BoxShape.circle,

              color: isSelected
                  ? const Color(0xFF686868)
                  : Colors.transparent,

              border: Border.all(
                color: const Color(0xFF686868),
                width: 1.2,
              ),
            ),
          );
        },
      ),
    );
  }

  // 마지막 페이지 시작하기 버튼
  Widget _buildStartButton() {
    return Container(
      width: 170,
      height: 54,

      padding: const EdgeInsets.only(bottom: 5),

      decoration: BoxDecoration(
        color: const Color(0xFFE65050),
        borderRadius: BorderRadius.circular(18),
      ),

      child: Material(
        color: const Color(0xFFFF6868),
        borderRadius: BorderRadius.circular(18),

        child: InkWell(
          borderRadius: BorderRadius.circular(18),

          onTap: widget.onComplete,

          child: const Center(
            child: Text(
              '시작하기',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 온보딩 페이지별 설정
class _GuidePage {
  final String guideImage;
  final String? backgroundImage;

  final double top;
  final double left;
  final double width;

  final String description;

  const _GuidePage({
    required this.guideImage,
    this.backgroundImage,
    required this.top,
    required this.left,
    required this.width,
    required this.description,
  });
}