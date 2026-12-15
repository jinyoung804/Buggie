import 'fruit_config.dart';
import 'apple.dart';
import 'blueberry.dart';
import 'peach.dart';
import 'kiwi.dart';

const String _path = 'assets/images/status';

// 건강한 과일 이미지 및 위치 설정
const Map<String, FruitConfig> fruitConfigMap = {
  // 사과
  'apple': appleConfig,

  // 블루베리
  'blueberry': blueberryConfig,

  // 복숭아
  'peach': peachConfig,

  // 키위
  'kiwi': kiwiConfig,

  // 토마토
  'tomato': FruitConfig(
    healthyImage: '$_path/healthy_tomato.png',
    left: 36,
    top: 220,
    width: 330,
    height: 350,
  ),

  // 망고
  'mango': FruitConfig(
    healthyImage: '$_path/healthy_mango.png',
    left: 26,
    top: 200,
    width: 350,
    height: 390,
  ),

  // 수박
  'watermelon': FruitConfig(
    healthyImage: '$_path/healthy_watermelon.png',
    left: 36,
    top: 190,
    width: 330,
    height: 375,
  ),

  // 포도
  'grape': FruitConfig(
    healthyImage: '$_path/healthy_grape.png',
    left: 46,
    top: 230,
    width: 310,
    height: 335,
  ),
};

// 썩은 과일 이미지 설정
class DamagedFruitConfig {
  final String imagePath;

  final double left;
  final double top;
  final double width;
  final double height;

  const DamagedFruitConfig({
    required this.imagePath,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });
}

// 썩은 과일별 이미지 및 위치 설정
const Map<String, DamagedFruitConfig>
damagedFruitConfigMap = {
  // 사과
  'apple': DamagedFruitConfig(
    imagePath: '$_path/damaged_apple.png',
    left: 95,
    top: 470,
    width: 295,
    height: 130,
  ),

  // 블루베리
  'blueberry': DamagedFruitConfig(
    imagePath: '$_path/damaged_blueberry.png',
    left: 130,
    top: 405,
    width: 245,
    height: 195,
  ),

  // 복숭아
  'peach': DamagedFruitConfig(
    imagePath: '$_path/damaged_peach.png',
    left: 113,
    top: 411,
    width: 275,
    height: 189,
  ),

  // 키위
  // 원본 이미지의 투명 여백을 고려하여 확대
  'kiwi': DamagedFruitConfig(
    imagePath: '$_path/damaged_kiwi.png',
    left: 49,
    top: 307,
    width: 400,
    height: 391,
  ),

  // 토마토
  'tomato': DamagedFruitConfig(
    imagePath: '$_path/damaged_tomato.png',
    left: 91,
    top: 337,
    width: 325,
    height: 315,
  ),

  // 망고
  'mango': DamagedFruitConfig(
    imagePath: '$_path/damaged_mango.png',
    left: 128,
    top: 397,
    width: 250,
    height: 203,
  ),

  // 수박
  // 위쪽 투명 영역을 고려한 위치
  'watermelon': DamagedFruitConfig(
    imagePath: '$_path/damaged_watermelon.png',
    left: 100,
    top: 275,
    width: 290,
    height: 325,
  ),

  // 포도
  'grape': DamagedFruitConfig(
    imagePath: '$_path/damaged_grape.png',
    left: 119,
    top: 335,
    width: 260,
    height: 265,
  ),
};