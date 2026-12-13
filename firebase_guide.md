# BUGGIE Firebase 서비스 및 DB 명세서 (`firebase_guide.md`)

화면(UI) 및 타이머 로직에서 Firebase 기능을 역할별로 깔끔하게 호출할 수 있도록 두 개의 서비스 파일로 분리해 두었습니다.

- **`lib/services/auth_service.dart` (`AuthService`)**: 회원가입, 로그인, 로그아웃, 현재 사용자 정보 및 UID 조회
- **`lib/services/fruit_service.dart` (`FirebaseService`)**: 과일 선택, 타이머 제어, 과일 상태 및 손상 진행률, 미션 기록 저장/조회

---

## 1. Firestore 데이터 구조 (DB 명세서)

로그인한 사용자 고유 UID(`users/{uid}`)를 기준으로 회원별 데이터를 분리 저장합니다.

### ① 회원 기본 정보 (`users/{uid}`)
| 필드명 | 자료형 (Type) | 설명 | 예시 |
| :--- | :--- | :--- | :--- |
| `email` | `String` | 회원 이메일 주소 | `"user@example.com"` |
| `createdAt` | `Timestamp` | 계정 생성 시각 (서버 기준) | `Timestamp` |
| `updatedAt` | `Timestamp` | 정보 최종 수정 시각 (서버 기준) | `Timestamp` |

### ② 현재 과일 및 타이머 상태 (`users/{uid}/fruitData/current`)
현재 진행 중인 과일과 타이머 상태를 저장하며, 앱 재실행 시 이 문서를 읽어 상태를 복구합니다.

| 필드명 | 자료형 (Type) | 기본값 | 설명 |
| :--- | :--- | :--- | :--- |
| `fruitId` | `String` | `"blueberry"` | 선택한 과일 ID (`"blueberry"`, `"apple"` 등) |
| `limitMinutes` | `int` | `30` | 설정한 제한 시간(분) |
| `startTime` | `Timestamp?` | `null` | 타이머 시작 시각 (서버 기준) |
| `pausedAt` | `Timestamp?` | `null` | 일시정지 시작 시각 (실행 중이면 `null`) |
| `totalPausedSeconds` | `int` | `0` | 일시정지 상태로 머문 총 누적 시간(초) |
| `isTimerRunning` | `bool` | `false` | 현재 타이머 작동 여부 (`true`: 실행 중, `false`: 정지) |
| `fruitState` | `String` | `"healthy"` | 과일 단계 (`"healthy"` / `"eating"` / `"damaged"`) |
| `damageProgress` | `double` | `0.0` | 제한 시간 초과에 따른 손상 진행률 (`0.0` ~ `1.0`) |
| `updatedAt` | `Timestamp` | 서버 시각 | 문서 최종 업데이트 시각 |

#### 과일 8종 ID 및 제한 시간 기준 (`lib/data/fruit_catalog.dart`)
| 과일 이름 | `fruitId` (DB 저장값) | `limitMinutes` (제한 시간) |
| :--- | :--- | :--- |
| 블루베리 | `"blueberry"` | `30` |
| 사과 | `"apple"` | `40` |
| 복숭아 | `"peach"` | `50` |
| 키위 | `"kiwi"` | `60` |
| 토마토 | `"tomato"` | `90` |
| 망고 | `"mango"` | `120` |
| 수박 | `"watermelon"` | `180` |
| 포도 | `"grape"` | `240` |

### ③ 완료/종료된 미션 기록 (`users/{uid}/missions/{missionId}`)
퀘스트 인벤토리(`QuestInventoryScreen`)에서 이전 미션 기록을 조회하기 위한 누적 컬렉션입니다.

| 필드명 | 자료형 (Type) | 설명 | 예시 |
| :--- | :--- | :--- | :--- |
| `missionName` | `String` | 사용자가 입력한 미션 이름 (`QuestRecord.title`) | `"공부에 집중하기"` |
| `fruitId` | `String` | 사용한 과일 ID | `"blueberry"` |
| `limitMinutes` | `int` | 설정한 제한 시간(분) | `30` |
| `limitSeconds` | `int` | 설정한 제한 시간(초) (`QuestRecord.limitSeconds`) | `1800` |
| `actualSeconds` | `int` | 실제 사용한 시간(초) (`QuestRecord.usedSeconds`) | `1260` |
| `isSuccess` | `bool` | 성공 여부 (`true`: 제한 시간 내 완료, `false`: 시간 초과/실패) | `true` |
| `damageProgress` | `double` | 최종 오염도 (`0.0` ~ `1.0`) | `0.0` |
| `startTime` | `Timestamp` | 미션 시작 시각 | `Timestamp` |
| `endTime` | `Timestamp` | 미션 종료 시각 (`QuestRecord.endedAt`, 최신순 정렬 기준) | `Timestamp` |
| `createdAt` | `Timestamp` | DB 기록 저장 시각 | `Timestamp` |

---

## 2. 서비스별 함수 입력값과 반환값 정리

### ① 인증 및 회원 관리: `AuthService`

    import 'package:buggie/services/auth_service.dart';

    final AuthService _authService = AuthService();

| 함수 / 속성명 | 입력값 (파라미터) | 반환값 (Return) | 용도 및 설명 |
| :--- | :--- | :--- | :--- |
| `signUpWithEmail()` | `email` (`String`, 필수)<br>`password` (`String`, 필수)<br>`passwordConfirm` (`String`, 필수) | `Future` (`UserCredential?`) | 이메일 회원가입 및 비밀번호 일치 여부 1차 검증 |
| `signInWithEmail()` | `email` (`String`, 필수)<br>`password` (`String`, 필수) | `Future` (`UserCredential?`) | 이메일/비밀번호 로그인 |
| `currentUser` | 없음 (getter) | `User?` | 현재 로그인된 Firebase `User` 객체 반환 |
| `getCurrentUserUid()` | 없음 | `String?` | 현재 로그인한 사용자의 UID 반환 (비로그인 시 `null`) |
| `logout()` | 없음 | `Future` (`bool`) | 로그아웃 실행 (성공 시 `true`, 실패 시 `false` 반환) |

### ② 과일, 타이머 및 미션 기록 관리: `FirebaseService`

    import 'package:buggie/services/fruit_service.dart';

    final FirebaseService _firebaseService = FirebaseService();

| 함수명 | 입력값 (파라미터) | 반환값 (Return) | 용도 및 설명 |
| :--- | :--- | :--- | :--- |
| `saveSelectedFruit()` | `fruitId` (`String`, 필수)<br>`limitMinutes` (`int`, 기본값 `60`) | `Future` (`bool`) | 새 과일 선택 시 저장 (`fruitState`는 `'healthy'`, `damageProgress`는 `0.0`으로 자동 초기화) |
| `getCurrentFruit()` | 없음 | `Future` (`Map?`) | 현재 저장된 과일 및 타이머 전체 데이터 조회 (데이터가 없으면 `null`) |
| `getTimerData()` | 없음 | `Future` (`Map?`) | 타이머 관련 데이터(`limitMinutes`, `startTime`, `pausedAt`, `totalPausedSeconds`, `isTimerRunning`)만 조회 |
| `saveTimerStart()` | `fruitId` (`String?`, 선택)<br>`limitMinutes` (`int?`, 선택) | `Future` (`bool`) | 타이머 시작 시각(`startTime`)을 서버 시간으로 기록하고 `isTimerRunning = true` 설정 |
| `pauseTimer()` | 없음 | `Future` (`bool`) | 타이머 일시정지 시점(`pausedAt`) 기록 및 `isTimerRunning = false` 설정 |
| `resumeTimer()` | 없음 | `Future` (`bool`) | 일시정지되어 있던 시간을 `totalPausedSeconds`에 누적하고 타이머 재개 |
| `stopTimer()` | 없음 | `Future` (`bool`) | 타이머 종료 시 `isTimerRunning = false` 및 `pausedAt = null` 저장 |
| `updateFruitState()` | `fruitState` (`String`, 필수)<br>`damageProgress` (`double`, 필수) | `Future` (`bool`) | 과일 상태(`'healthy'`/`'eating'`/`'damaged'`) 및 손상 진행률(`0.0` ~ `1.0`) 업데이트 |
| `getFruitState()` | 없음 | `Future` (`Map`) | 현재 과일 상태(`fruitState`)와 손상 진행률(`damageProgress`)만 조회 (없으면 `'healthy'`, `0.0` 반환) |
| `resetFruitData()` | 없음 | `Future` (`bool`) | 타이머 기록 초기화 및 과일 상태를 `'healthy'`, 진행률 `0.0`으로 리셋 |
| `watchCurrentFruit()` | 없음 | `Stream` | Firestore 문서가 변경될 때마다 실시간으로 최신 데이터를 전달하는 스트림 |
| `saveMissionRecord()` | `missionName` (`String`, 필수)<br>`fruitId` (`String`, 필수)<br>`limitMinutes` (`int`, 필수)<br>`actualSeconds` (`int`, 필수)<br>`isSuccess` (`bool`, 필수)<br>`damageProgress` (`double`, 필수)<br>`startTime` (`DateTime`, 필수)<br>`endTime` (`DateTime`, 필수) | `Future` (`bool`) | 완료/실패한 미션 기록을 `users/{uid}/missions` 컬렉션에 누적 저장 |
| `getMissionHistory()` | 없음 | `Future` (`List`) | 사용자의 모든 미션 기록을 `endTime` 기준 최신순으로 정렬하여 반환 |

---

## 3. 상황별 함수 사용 예시

### ① 과일 선택 화면: 과일 선택 후 저장

    bool isSaved = await _firebaseService.saveSelectedFruit(
      fruitId: 'blueberry',
      limitMinutes: 30,
    );

### ② 타이머 화면 진입 시: 기존 과일 및 타이머 상태 복구

    // 1) 전체 과일 + 타이머 데이터 한 번에 조회
    final fruitData = await _firebaseService.getCurrentFruit();
    if (fruitData != null) {
      String fruitId = fruitData['fruitId'] ?? 'blueberry';
      String fruitState = fruitData['fruitState'] ?? 'healthy';
      double damageProgress = (fruitData['damageProgress'] ?? 0.0).toDouble();
    }

    // 2) 타이머 데이터만 별도 조회
    final timerData = await _firebaseService.getTimerData();
    if (timerData != null) {
      int limitMinutes = timerData['limitMinutes'] ?? 30;
      bool isRunning = timerData['isTimerRunning'] ?? false;
      int totalPausedSeconds = timerData['totalPausedSeconds'] ?? 0;
    }

    // 3) 과일 상태 및 손상률만 별도 조회 (데이터 없으면 'healthy', 0.0 반환)
    final stateData = await _firebaseService.getFruitState();
    String currentState = stateData['fruitState'];
    double damage = stateData['damageProgress'];

### ③ 타이머 제어: 시작 / 일시정지 / 재개 / 종료

    // 타이머 시작
    await _firebaseService.saveTimerStart(
      fruitId: 'blueberry',
      limitMinutes: 30,
    );

    // 타이머 일시정지
    await _firebaseService.pauseTimer();

    // 타이머 재개
    await _firebaseService.resumeTimer();

    // 타이머 완료 또는 시간 초과 종료
    await _firebaseService.stopTimer();

### ④ 제한 시간 초과 시: 과일 상태 및 손상 진행률 업데이트

    // fruitState 단계: 'healthy'(건강) -> 'eating'(먹히는 중) -> 'damaged'(손상됨)
    await _firebaseService.updateFruitState(
      fruitState: 'eating',
      damageProgress: 0.45, // 0.0 ~ 1.0 사이 값
    );

### ⑤ 포기하기 / 새 세션 시작: 데이터 초기화

    await _firebaseService.resetFruitData();

### ⑥ 미션 종료 시: 미션 기록 누적 저장 및 퀘스트 인벤토리 조회

    // 1) 미션 종료 시 기록 저장
    bool isMissionSaved = await _firebaseService.saveMissionRecord(
      missionName: '공부에 집중하기',
      fruitId: 'blueberry',
      limitMinutes: 30,
      actualSeconds: 1260,
      isSuccess: true,
      damageProgress: 0.0,
      startTime: startDateTime,
      endTime: DateTime.now(),
    );

    // 2) 퀘스트 인벤토리(QuestInventoryScreen)에서 이전 기록 불러오기
    final historyList = await _firebaseService.getMissionHistory();
    final records = historyList.map((data) {
      return QuestRecord(
        data['missionName'] ?? '미션',
        (data['endTime'] as Timestamp).toDate(),
        data['limitSeconds'] ?? ((data['limitMinutes'] ?? 60) * 60),
        data['actualSeconds'] ?? 0,
      );
    }).toList();

### ⑦ 로그아웃 버튼 클릭 시 (`AuthService` 사용)

    bool isLoggedOut = await _authService.logout();
    if (isLoggedOut) {
      // 로그아웃 성공 (main.dart의 StreamBuilder가 감지하여 자동으로 LoginScreen으로 이동)
    }