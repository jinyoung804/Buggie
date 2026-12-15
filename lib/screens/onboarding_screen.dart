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

  static const String imagePath = 'assets/images/onboarding';

  static const Color backgroundColor = Color(0xFFFAF7F1);
  static const Color mainColor = Color(0xFFFF6668);

  final PageController _pageController = PageController(
    keepPage: false,
  );

  late final AnimationController _animationController;

  int currentPage = 0;

  // 페이지별 이미지 및 위치 설정
  static const List<Map<String, dynamic>> pages = [
    // 1페이지
    {
      'guide': 'guide_1.png',
      'background': null,
      'top': 0.0,
      'left': 0.0,
      'width': 1.0,
    },

    // 2페이지
    {
      'guide': 'guide_2.png',
      'background': null,
      'top': 0.0,
      'left': 0.0,
      'width': 1.0,
    },

    // 3페이지 - 과일 선택 안내
    {
      'guide': 'guide_3.png',
      'background': 'background_3.png',
      'top': 0.17,
      'left': 0.09,
      'width': 0.82,
    },

    // 4페이지 - 타이머 안내
    {
      'guide': 'guide_4.png',
      'background': 'background_4.png',
      'top': 0.24,
      'left': 0.22,
      'width': 0.72,
    },

    // 5페이지 - 과일 오염도 안내
    {
      'guide': 'guide_5.png',
      'background': 'background_5.png',
      'top': 0.15,
      'left': 0.10,
      'width': 0.85,
    },
// 6페이지 - 애벌레 오버레이 안내
    {
      'guide': 'guide_6.png',
      'background': 'background_6.png',
      'top': 0.06,
      'left': 0.18,
      'width': 0.76,
    },

    // 7페이지 - 가이드 종료
    {
      'guide': 'guide_7.png',
      'background': null,
      'top': 0.0,
      'left': 0.0,
      'width': 1.0,
    },
  ];

  @override
  void initState() {
    super.initState();

    // 애벌레 둥둥 떠다니는 애니메이션
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animationController.dispose();

    super.dispose();
  }

  // 다음 페이지 이동
  void _nextPage() {
    if (currentPage >= pages.length - 1) return;

    if (_pageController.position.isScrollingNotifier.value) {
      return;
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  // 가이드 건너뛰기 및 완료
  void _finishOnboarding() {
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLastPage = currentPage == pages.length - 1;

    return Scaffold(
      backgroundColor: backgroundColor,

      body: Stack(
        children: [

          // 온보딩 페이지
          Positioned.fill(
            child: PageView.builder(
              controller: _pageController,
              itemCount: pages.length,

              onPageChanged: (index) {
                setState(() {
                  currentPage = index;
                });
              },

              itemBuilder: (context, index) {
                return _buildPage(index);
              },
            ),
          ),

          // 하단 버튼 및 페이지 표시
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,

            child: SafeArea(
              top: false,

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [

                  // 마지막 페이지에서만 시작하기 표시
                  if (isLastPage)
                    _buildStartButton()

                  // 나머지 페이지에서는 건너뛰기 표시
                  else
                    _buildSkipButton(),

                  const SizedBox(height: 12),

                  // 페이지 인디케이터
                  _buildPageIndicator(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 각 페이지 화면 구성
  Widget _buildPage(int index) {
    final page = pages[index];

    final String guideImage = page['guide'];
    final String? backgroundImage = page['background'];

    final double top = page['top'];
    final double left = page['left'];
    final double width = page['width'];

    final double statusBarHeight =
        MediaQuery.of(context).padding.top;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double screenWidth = constraints.maxWidth;
        final double screenHeight = constraints.maxHeight;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,

          // 화면 터치 시 다음 페이지 이동
          onTap: index == pages.length - 1
              ? null
              : _nextPage,

          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [

              // 기본 배경
              const Positioned.fill(
                child: ColoredBox(
                  color: backgroundColor,
                ),
              ),

              // 3~5페이지 배경 이미지
              if (backgroundImage != null && index != 5)
                Positioned.fill(
                  child: Image.asset(
                    '$imagePath/$backgroundImage',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    filterQuality: FilterQuality.high,
                  ),
                ),

// 6페이지 유튜브 배경 이미지
              if (index == 5)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.white,
                    child: SafeArea(
                      bottom: false,
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: 375,
                            height: 770,
                            child: Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                Positioned(
                                  left: -8,
                                  top: -64,
                                  width: 390,
                                  height: 844,
                                  child: Image.asset(
                                    '$imagePath/background_6.png',
                                    fit: BoxFit.fill,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // 말풍선 및 애벌레
              Positioned(
                top: statusBarHeight +
                    (screenHeight - statusBarHeight) * top,

                left: screenWidth * left,
                width: screenWidth * width,

                child: AnimatedBuilder(
                  animation: _animationController,

                  builder: (context, child) {
                    final double offset =
                        Curves.easeInOut.transform(
                          _animationController.value,
                        ) *
                            5;

                    return Transform.translate(
                      offset: Offset(0, offset),
                      child: child,
                    );
                  },

                  child: Image.asset(
                    '$imagePath/$guideImage',
                    fit: BoxFit.fitWidth,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 건너뛰기 버튼
  Widget _buildSkipButton() {
    return TextButton(
      onPressed: _finishOnboarding,

      style: TextButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: const Color(0xFF665B54),

        minimumSize: const Size(110, 48),

        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 10,
        ),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
      ),

      child: const Text(
        '건너뛰기',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // 마지막 페이지 시작하기 버튼
  Widget _buildStartButton() {
    return SizedBox(
      width: 176,
      height: 56,

      child: ElevatedButton(
        onPressed: _finishOnboarding,

        style: ElevatedButton.styleFrom(
          backgroundColor: mainColor,
          foregroundColor: Colors.white,

          elevation: 0,
          shadowColor: Colors.transparent,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        child: const Text(
          '시작하기',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // 하단 페이지 표시 점
  Widget _buildPageIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),

      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(30),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: List.generate(
          pages.length,
              (index) {
            final bool isSelected = currentPage == index;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),

              margin: const EdgeInsets.symmetric(
                horizontal: 3,
              ),

              width: 10,
              height: 10,

              decoration: BoxDecoration(
                shape: BoxShape.circle,

                color: isSelected
                    ? const Color(0xFF61564F)
                    : Colors.transparent,

                border: Border.all(
                  color: const Color(0xFF61564F),
                  width: 1.2,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}