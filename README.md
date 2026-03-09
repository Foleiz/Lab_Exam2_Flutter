# Dorm Food Analyzer

แอปวิเคราะห์อาหารหอพัก — ถ่ายรูปอาหาร ให้ AI วิเคราะห์โภชนาการ บันทึกประวัติ ติดตามสุขภาพรายวัน

---

## ฟีเจอร์หลัก

- **ถ่ายรูป / เลือกรูปอาหาร** จาก Gallery หรือกล้อง
- **ML Kit On-device** — ตรวจจับข้อความ (OCR) และประเภทอาหารจากรูปโดยไม่ต้องมีอินเทอร์เน็ต
- **AI วิเคราะห์โภชนาการ** ผ่าน Gemini 1.5 Flash (หลัก) และ OpenAI GPT-4o (fallback) พร้อม key rotation อัตโนมัติ
- **ผลวิเคราะห์ครบถ้วน** — แคลอรี่, โปรตีน, ไขมัน, คาร์บ, โซเดียม, Health Score, คำแนะนำภาษาไทย
- **บันทึกประวัติอาหาร** เก็บลงฐานข้อมูล SQLite พร้อมดูรายละเอียดและลบได้
- **ค้นหาและกรองรายการ** ตาม Risk Level (Low / Medium / High)
- **Offline-First** — ดูประวัติและวิเคราะห์ on-device ได้โดยไม่ต้องมีเน็ต
- **Dark / Light / System Theme** — toggle พร้อมจดจำการตั้งค่า

---

## โครงสร้างโปรเจกต์ (Clean Architecture)

```
lib/
├── core/
│   ├── app_theme.dart                    # Light / Dark theme
│   ├── error/failures.dart               # Failure types (Server, Network, Database)
│   ├── usecase/usecase.dart              # Base UseCase + NoParams
│   └── services/
│       ├── analysis_cache_service.dart   # Hive LRU cache ผลวิเคราะห์ AI
│       └── settings_service.dart         # SharedPreferences wrapper (ThemeMode)
│
├── domain/
│   ├── entities/food.dart                # Food entity (pure Dart)
│   ├── repositories/food_repository.dart # Abstract contract
│   └── usecases/
│       ├── add_food.dart
│       ├── analyze_food.dart
│       ├── delete_food.dart
│       └── get_foods.dart
│
├── data/
│   ├── local/app_database.dart                     # Drift ORM schema
│   ├── models/food_model.dart                       # @JsonSerializable model
│   ├── datasources/
│   │   ├── local/food_drift_datasource_impl.dart    # Mobile/Desktop (SQLite)
│   │   ├── local/food_local_datasource_impl.dart    # Web (Hive fallback)
│   │   └── remote/food_remote_datasource_impl.dart  # Gemini + OpenAI API
│   └── repositories/food_repository_impl.dart
│
├── presentation/
│   ├── pages/
│   │   ├── home_page.dart          # รายการอาหาร + ค้นหา + filter + theme toggle
│   │   ├── add_food_page.dart      # เพิ่มอาหาร + วิเคราะห์ AI + form validation
│   │   └── food_detail_page.dart   # รายละเอียด + Hero animation
│   ├── providers/
│   │   ├── food_notifier.dart      # Riverpod StateNotifier
│   │   ├── food_state.dart         # State machine
│   │   └── providers.dart
│   ├── widgets/food_list_item.dart
│   └── router/app_router.dart      # auto_route config
│
├── injection_container.dart        # GetIt Dependency Injection
└── main.dart
```

---

## เกณฑ์บังคับทางเทคนิค

### 1. Architecture & State Management

| เกณฑ์ | ที่อยู่ในโค้ด |
|---|---|
| Clean Architecture (Domain / Data / Presentation) | `lib/domain/`, `lib/data/`, `lib/presentation/` |
| Dependency Injection — `get_it` | `lib/injection_container.dart` → `setupServiceLocator()` |
| State Management — Riverpod `StateNotifier` | `lib/presentation/providers/food_notifier.dart` |

**FoodState machine:**

| State | ความหมาย |
|---|---|
| `FoodInitial` | ยังไม่ได้โหลด |
| `FoodLoading` | กำลังโหลด / บันทึก / วิเคราะห์ |
| `FoodLoaded` | โหลดรายการสำเร็จ |
| `FoodEmptyState` | ไม่มีรายการ |
| `FoodAnalysisLoaded` | วิเคราะห์สำเร็จ (online) |
| `FoodOffline` | วิเคราะห์สำเร็จ (offline fallback) |
| `FoodOperationSuccess` | บันทึก / ลบสำเร็จ |
| `FoodError` | เกิดข้อผิดพลาด |

### 2. Offline-First & Local Storage

| เกณฑ์ | ที่อยู่ในโค้ด |
|---|---|
| ฐานข้อมูลหลัก — Drift ORM (SQLite) | `lib/data/local/app_database.dart` + `food_drift_datasource_impl.dart` |
| Key-Value (SharedPreferences) — บันทึก ThemeMode | `lib/core/services/settings_service.dart` |
| Key-Value (Hive) — LRU Cache ผลวิเคราะห์ AI | `lib/core/services/analysis_cache_service.dart` |

| Platform | Database |
|---|---|
| Mobile / Desktop | Drift ORM (SQLite) — `FoodDriftDataSourceImpl` |
| Web | Hive — `FoodLocalDataSourceImpl` |

### 3. Networking & API

| เกณฑ์ | ที่อยู่ในโค้ด |
|---|---|
| Dio + Interceptors + Error Handling | `lib/injection_container.dart` (Dio setup) + `food_remote_datasource_impl.dart` |
| `json_serializable` — แปลง JSON | `lib/data/models/food_model.dart` → `@JsonSerializable()` |

**AI Provider Fallback Flow:**
```
Gemini 1.5 Flash
  └─ 429 / error → rotate Gemini key → keys exhausted
                       └─ OpenAI GPT-4o (มีรูป) / GPT-3.5 (ไม่มีรูป)
                            └─ 429 / error → rotate OpenAI key → keys exhausted → FoodError
```

### 4. AI & Machine Learning

| เกณฑ์ | ที่อยู่ในโค้ด |
|---|---|
| On-device ML — ML Kit Text Recognition (OCR) | `add_food_page.dart` → `TextRecognizer` |
| On-device ML — ML Kit Image Labeling | `add_food_page.dart` → `ImageLabeler` |
| Cloud LLM — Gemini API | `food_remote_datasource_impl.dart` → `_callGemini()` |
| Cloud LLM — OpenAI API (fallback) | `food_remote_datasource_impl.dart` → `_callOpenAI()` |

### 5. UI, UX & Routing

| เกณฑ์ | ที่อยู่ในโค้ด |
|---|---|
| `auto_route` — นำทางพร้อมส่ง parameters | `lib/presentation/router/app_router.dart` |
| Form + Validation (`GlobalKey<FormState>`) | `add_food_page.dart` → `_formKey` + validator ชื่ออาหาร |
| Implicit Animation | `AnimatedContainer`, `AnimatedSwitcher` ใน add_food_page / home_page |
| Explicit Animation | `AnimationController.repeat()` (pulse effect) ใน add_food_page |
| Hero Animation | `food_detail_page.dart` → `Hero` ภาพขยายจาก list → detail |

**Form Validation Rules:**
- ชื่ออาหาร: optional — ว่างได้, แต่ถ้ากรอกต้องมีอย่างน้อย 2 ตัวอักษร และไม่เกิน 100 ตัวอักษร
- ต้องอัปโหลดรูปก่อนกดวิเคราะห์ (แสดง SnackBar เตือนถ้าไม่มีรูป)

### 6. Testing Pyramid

| ระดับ | ไฟล์ | จำนวน |
|---|---|---|
| **Unit Test** (mocktail) — Use Cases | `test/unit/usecases_test.dart` | 13 tests |
| **Unit Test** (mocktail) — FoodNotifier states | `test/unit/food_notifier_test.dart` | 26 tests |
| **Widget Test** — Form Validation | `test/widget/add_food_form_test.dart` | 13 tests |
| **Integration Test** — E2E full flow | `integration_test/app_test.dart` | 1 test (9 steps) |

**Integration Test E2E Steps:**
1. หน้าหลักแสดง title และ FAB
2. กด FAB → เข้าหน้า AddFood
3. กดวิเคราะห์โดยไม่มีรูป → SnackBar เตือน
4. กรอกชื่อ 1 ตัว → validation error
5. กรอกชื่อถูกต้อง → ไม่มี error
6. กดวิเคราะห์อีกครั้ง → block ที่ validation รูป
7. **Inject ผลวิเคราะห์ → กดบันทึก → ข้อมูลแสดงในหน้ารวม**
8. กด Back → กลับหน้า Home
9. Theme Toggle วน 3 สถานะ (system → light → dark → system)

---

## การติดตั้งและรัน

### 1. ติดตั้ง dependencies
```bash
flutter pub get
```

### 2. สร้างไฟล์ `.env` ที่ root ของโปรเจกต์
```env
# Gemini API Keys (primary provider, free 15 req/min)
GEMINI_API_KEYS=AIzaSy-xxx,AIzaSy-yyy

# OpenAI API Keys (fallback provider)
OPENAI_API_KEYS=sk-proj-xxx,sk-proj-yyy
```
> หมายเหตุ: ใส่ key ได้หลายตัวคั่นด้วย `,` — แอปจะ rotate และ fallback อัตโนมัติ

### 3. Code Generation (Drift + json_serializable + auto_route)
```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4. รันแอป
```bash
# Android / iOS
flutter run

# Chrome (Web)
flutter run -d chrome
```

---

## Running Tests

```bash
# Unit + Widget tests ทั้งหมด (39 tests)
flutter test test/

# Unit tests เฉพาะ
flutter test test/unit/usecases_test.dart       # 13 tests
flutter test test/unit/food_notifier_test.dart  # 26 tests

# Widget tests
flutter test test/widget/add_food_form_test.dart  # 13 tests

# Integration test (ต้องการ emulator หรือ device)
flutter test integration_test/ --device-id <device_id>
```

---

## Tech Stack

| หมวด | Package | เวอร์ชัน |
|---|---|---|
| State Management | flutter_riverpod | ^2.5.1 |
| Dependency Injection | get_it | ^7.6.4 |
| Routing | auto_route | ^11.1.0 |
| Local DB (mobile/desktop) | drift + sqlite3_flutter_libs | ^2.22.1 |
| Local DB (web) | hive_flutter | ^1.1.0 |
| Settings | shared_preferences | ^2.2.0 |
| Networking | dio | ^5.4.0 |
| JSON Serialization | json_serializable | ^6.7.1 |
| On-device ML (OCR) | google_mlkit_text_recognition | ^0.15.1 |
| On-device ML (Labels) | google_mlkit_image_labeling | ^0.14.2 |
| Image Picker | image_picker | ^1.0.4 |
| Functional Programming | dartz + equatable | ^0.10.1 |
| Env vars | flutter_dotenv | ^5.1.0 |
| Testing | mocktail | ^1.0.0 |

---

## Developer

**Dornnaphat** — Flutter Lab Exam 2
