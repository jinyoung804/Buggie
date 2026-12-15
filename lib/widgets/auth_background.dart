import 'package:flutter/material.dart';

class AuthBackground extends StatelessWidget {
  final Widget child;
  final bool showLogo;

  const AuthBackground({
    super.key,
    required this.child,
    this.showLogo = true,
  });

  @override
  Widget build(BuildContext context) {
    final keyboardVisible =
        MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFD2EDFF),
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          return Stack(
            children: [
              // 전체 하늘색 배경
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0xFFD2EDFF),
                ),
              ),

              // 하단 고양이
              if (!keyboardVisible)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: h * 0.37,
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/login_cat.png',
                      fit: BoxFit.fitWidth,
                      alignment: Alignment.bottomCenter,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),

              // 화면 내용
              Positioned.fill(
                child: SafeArea(
                  child: Column(
                    children: [
                      // 상단 로고 및 뒤로가기
                      if (showLogo)
                        SizedBox(
                          height: 64,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Center(
                                child: Image.asset(
                                  'assets/images/status/buggie.png',
                                  width: w * 0.33,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),

                              Positioned(
                                left: 8,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: Colors.white,
                                    size: 25,
                                  ),
                                  onPressed: () {
                                    Navigator.maybePop(context);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),

                      // 입력창 및 버튼 영역
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, area) {
                            final bottomSpace = keyboardVisible
                                ? 16.0
                                : h * 0.31;

                            return SingleChildScrollView(
                              keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior
                                  .onDrag,
                              padding: EdgeInsets.symmetric(
                                horizontal: w * 0.14,
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: area.maxHeight,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    top: 20,
                                    bottom: bottomSpace,
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 400,
                                      ),
                                      child: child,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// 공통 버튼
class AuthButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isWhite;
  final bool alignLeft;

  const AuthButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isWhite = false,
    this.alignLeft = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 60,
      padding: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isWhite
            ? const Color(0xFFB5DDF3)
            : const Color(0xFF28A7ED),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        color: isWhite
            ? Colors.white
            : const Color(0xFF58BDF7),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: alignLeft
                  ? Alignment.centerLeft
                  : Alignment.center,
              child: Text(
                text,
                style: TextStyle(
                  color: isWhite
                      ? const Color(0xFF35AEF3)
                      : Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 공통 입력창
class AuthInput extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;

  const AuthInput({
    super.key,
    required this.controller,
    required this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.textInputAction = TextInputAction.next,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      textInputAction: textInputAction,
      autocorrect: false,
      enableSuggestions: !obscureText,
      cursorColor: const Color(0xFF29AEEF),
      style: const TextStyle(
        color: Color(0xFF555555),
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          color: Color(0xFFBDBDBD),
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        errorMaxLines: 2,
        errorStyle: const TextStyle(
          color: Color(0xFFBD3535),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Color(0xFFE4E4E4),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Color(0xFF45B8F6),
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Color(0xFFFF8888),
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Color(0xFFFF8888),
            width: 2,
          ),
        ),
      ),
    );
  }
}