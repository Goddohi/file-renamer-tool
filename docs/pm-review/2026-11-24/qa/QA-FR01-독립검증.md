# QA FR-01 독립 검증 — 설치 경로의 DPI 분석 경고

검증일: 2026-12-03(KST). 작업 위치: QA 워크트리. 대상은 설치된 File Renamer 1.0.2.0 및 DpiControl 1.0.2.0, 원본 MSIX, 기존 일반 폴더 사본과 이번에 직접 읽어 만든 사본이다. 모든 산출물은 이 문서와 같은 `artifacts/qa/fr01-deep/` 아래에 보존했다.

## 결론

**현재 증거로 수정해야 할 DPI 선언·패키지 활성화 결함은 특정되지 않았다. 설치 위치에 따라 BinaryInfo 호출이 실패한다는 개발 결론은 독립 재검사에서도 재현됐다. 다만 “앱 결함이 없다”로 확대할 수 없으며, 공통 매니페스트의 문서 준수 보완 후보 1개와 기존 증거 표현의 보완점 1개를 확인했다.**

- 설치본 앱·대조군은 모두 `LoadBinary=Success` 후 `IsPerMonitorV2DPIAwarenessSet`에서 `0x80004005(E_FAIL)`이다. 각 EXE와 SHA256이 같은 기존 사본·새 사본·원본 MSIX 추출본은 총 6조건 모두 `True`다. 이번에는 일반 권한으로 직접 재수집했다.
- 내장 DPI 값·네임스페이스·위치·개수·리소스 ID·XML 파싱에는 이상을 발견하지 못했다. AppxManifest의 데스크톱 앱 선언도 확인했다.
- **보완 후보:** 앱과 대조군 모두 `assemblyIdentity`의 `type="win32"`가 생략되어 있다. Microsoft 문서는 이 속성을 필수로 설명한다. 선언을 문서에 맞추는 보완은 검토할 수 있으나, 원시 XML의 mt.exe 검증은 성공하고 같은 EXE의 일반 폴더 분석도 성공하므로 **FR-01 원인 또는 해결책으로 입증되지 않았다**. 양쪽이 같은 선언을 공유하므로 대조군만으로 공통 문제를 배제할 수 없다. [Microsoft application manifest 규격](https://learn.microsoft.com/en-us/windows/win32/sbscs/application-manifests#assemblyidentity)
- **증거 표현 보완:** 개발 문서의 매니페스트 SHA256 동일 주장은 `mt.exe` 추출 출력에 대해서는 재현된다. 그러나 PE 리소스의 **원시 바이트는 앱과 대조군이 다르다**. XML 구조·DPI 의미는 같고 BOM·XML 선언·직렬화 형식이 다르다. 따라서 원시 리소스까지 바이트 동일하다고 표현해서는 안 된다.
- ACL/소유자/패키지 조건부 ACE에는 설치본과 일반 사본의 차이가 있다. 이는 후속 원인 추적 단서이며, 접근 실패를 직접 추적하지 않았으므로 ACL이 원인이라고 확정할 수 없다. WindowsApps 권한 변경은 수행하지 않았다.

앱 소스·배포 패키지는 수정하지 않았다. FR-01은 원인 미확정이며 기존 WACK WARNING을 유지한다. 이번 직접 BinaryInfo 분석은 전체 WACK 재실행 또는 실행 화면 검증이 아니다.

## 1. 내장 매니페스트 직접 추출 및 검증

근거: [원시 추출·구조 분석](manifest-inspection.json), [원시 바이트와 mt 출력 비교](raw-vs-mt-comparison.json), [mt 추출·검증](mt-validation.json), [원시 XML mt 검증](raw-mt-validation.json).

`inspect_manifests.py`가 Python 표준 라이브러리 `struct`로 EXE의 PE 리소스 디렉터리를 읽고 RT_MANIFEST(24)의 모든 ID·언어 항목을 열거했다. EXE나 앱 DLL을 실행·로드하지 않고 원시 바이트를 저장했다. `ElementTree`로 XML을 파싱해 정확한 네임스페이스 경로·값·중복을 점검했다. 별도로 SDK `mt.exe`에서 ID 1을 추출하고 검증하여 단일 파서에만 의존하지 않았다.

| 항목 | 앱 설치본 | 대조군 설치본 |
|---|---|---|
| EXE 크기 | 161,280바이트 | 152,576바이트 |
| 원시 매니페스트 크기 | 1,019바이트 | 1,092바이트 |
| 리소스 | RT_MANIFEST 24 / ID 1 / 언어 0(중립), 1개 | 동일 |
| PE Resource Data CodePage / Reserved | 1252 / 0 | 1252 / 0 |
| XML 인코딩·BOM | utf-8 선언, UTF-8 엄격 디코딩 성공, BOM 없음 | UTF-8 선언, UTF-8 엄격 디코딩 성공, EF BB BF BOM |
| XML 선언 차이 | `standalone` 없음 | `standalone="yes"` |
| 루트 | asm.v1의 assembly, manifestVersion 1.0 | 동일 |
| DPI 컨테이너 | asm.v3의 application/windowsSettings | 동일 |
| dpiAware | 2005 WindowsSettings 네임스페이스, `true/pm`, 1개 | 동일 |
| dpiAwareness | 2016 WindowsSettings 네임스페이스, `PerMonitorV2`, 1개 | 동일 |
| 중복·손상 | DPI 동명 추가 요소 0, 중복 형제 요소 0, NUL 0 | 동일 |
| 실행 수준 | asInvoker, uiAccess=false | 동일 |
| assemblyIdentity | name=FileRenamer.App, version=1.0.0.0, type 생략 | 동일(대조군이 원본 선언 사용) |
| 원시 XML mt 검증 | 종료 0, 파싱 성공 | 종료 0, 파싱 성공 |

정확한 DPI 네임스페이스는 `http://schemas.microsoft.com/SMI/2005/WindowsSettings`와 `http://schemas.microsoft.com/SMI/2016/WindowsSettings`다. 두 DPI 요소를 함께 선언하는 방식과 최신 선언의 우선순위는 Microsoft 문서와 부합한다. 이 데스크톱 앱의 PerMonitorV2 설정 위치는 실행 파일의 Win32 application manifest다. [프로세스 기본 DPI 인식 설정](https://learn.microsoft.com/en-us/windows/win32/hidpi/setting-the-default-dpi-awareness-for-a-process)

CodePage 1252는 두 리소스에서 동일하며 XML 선언의 UTF-8과 별도로 기록했다. BOM을 제외한 두 본문은 모두 ASCII 범위여서 이 본문에서 비ASCII 문자 디코딩 차이는 관찰되지 않는다. 코드페이지 값을 바꾸면 설치 경로 E_FAIL이 해결된다는 증거는 없다. 리소스 데이터의 CodePage 필드는 PE 구조의 필드다. [PE 리소스 데이터 형식](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format#resource-data-entry)

원시 매니페스트 SHA256:

- 앱: `0C1FCBF796A4FF68095827D81880D3D2FD9215C2404B1E7F52358D7A1C9902FE`
- 대조군: `906E1C0ED873A758556AD3FDDE5B51C09E279D116684B40E643E930E3F2D52B9`
- mt.exe 출력 8개: 모두 `906E1C0ED873A758556AD3FDDE5B51C09E279D116684B40E643E930E3F2D52B9`

앱의 self-closing 태그가 mt 출력에서 명시적 닫는 태그로 바뀌는 등 직렬화 차이가 확인됐다. 주석·XML 선언·BOM·요소 사이 공백을 제외하고 요소 경로, 속성 및 텍스트를 비교하면 동일하다. 이 구조 비교의 제외 범위는 JSON에 명시했다. 대조군의 원시 바이트는 앱의 mt 추출 출력과 같다. 원시 XML도 별도로 검증했으므로 mt의 재직렬화가 원본 오류를 가렸다고 판단할 근거는 현재 없다.

## 2. 설치본·원본 MSIX의 AppxManifest

근거: 이 폴더의 `app-installed.AppxManifest.xml`, `app-original-msix.AppxManifest.xml`, `control-installed.AppxManifest.xml`, `control-original-msix.AppxManifest.xml`, [패키지 대조 결과](appx-comparison.json), [구조 분석](manifest-inspection.json)의 packages.

설치본은 해당 경로에서 직접 읽었고 원본 MSIX는 Python `zipfile.ZipFile`로 `AppxManifest.xml`과 EXE 엔트리만 읽어 산출물 폴더에 저장했다. 앱 원본은 main 작업 경로의 `artifacts/msix/Release/Dohi.FileRenamerDohi_1.0.2.0_x64.msix`, 대조군 원본은 wpf의 `artifacts/fr-investigation/control/Dohi.FileRenamerDpiControl_1.0.2.0_x64.msix`다. 정확한 절대 경로·파일 SHA256은 JSON에 보존했다.

| 확인 항목 | 앱 | 대조군 |
|---|---|---|
| 설치 AppxManifest와 원본 MSIX 엔트리 | 바이트 동일 | 바이트 동일 |
| Application 수 / Id | 1 / App | 1 / App |
| Executable | FileRenamer.App.exe | DpiControl.exe |
| EntryPoint | Windows.FullTrustApplication | 동일 |
| restricted capability | rescap:runFullTrust | 동일 |
| TargetDeviceFamily | Windows.Desktop | 동일 |
| MinVersion / MaxVersionTested | 10.0.19041.0 / 10.0.26100.0 | 동일 |
| 패키지 버전 / 아키텍처 | 1.0.2.0 / x64 | 동일 |
| DPI 관련 요소·속성 | 없음 | 없음 |

두 AppxManifest의 구조적 차이는 4곳뿐이다: Identity.Name, Properties.DisplayName, Application.Executable, VisualElements.DisplayName. Publisher, EntryPoint, runFullTrust, 대상 OS 선언에 차이는 없다.

`Windows.FullTrustApplication` 조합은 packaged classic app / mediumIL의 유효한 활성화 표현이다. MinVersion 19041 이상에서는 Microsoft가 `uap10:RuntimeBehavior`와 `uap10:TrustLevel` 표현을 선호하지만 기존 EntryPoint 조합도 유효하다고 설명한다. 따라서 새 속성 부재를 현재 DPI 경고의 원인으로 보지 않는다. [Application 활성화 속성 조합](https://learn.microsoft.com/en-us/uwp/schemas/appxpackage/uapmanifestschema/element-application#combinations-of-activation-info-attributes)

full-trust 앱에 필요한 runFullTrust가 실제로 선언되어 있다. 이 capability는 DPI 인식을 설정하는 항목이 아니다. [앱 capability 선언](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/app-capability-declarations)

**판정:** 위 Win32 DPI 선언과 Appx 활성화 규격을 함께 대조하면, 이 패키지에 별도 `dpiAware`/`dpiAwareness` Appx 요소를 추가해야 한다는 근거는 없다. 이는 문서와 실제 선언에서 도출한 판단이며 Appx 스키마 전체의 독립 XSD 검증을 했다는 뜻은 아니다. 기존 설치 성공이나 패키지 선언 확인도 전체 앱 품질을 입증하지 않는다.

## 3. 파일 속성·ACL·스트림 비교

근거: [파일 속성·ACL·ADS](file-properties-acl-streams.json), [상위 폴더 ACL](parent-acls.json), [네이티브 조회 명령·종료 코드·출력](native-command-results.json).

| 항목 | 앱·대조군 설치 EXE | 기존/새/원본 MSIX 일반 폴더 EXE |
|---|---|---|
| SHA256 | 각 제품의 일반 사본과 동일 | 각각 설치본과 동일 |
| Attributes | Archive | Archive |
| ReadOnly / Compressed / Sparse / ReparsePoint | 모두 false | 모두 false |
| 소유자 | NT AUTHORITY\SYSTEM | 현재 사용자 |
| ACL | 패키지 조건부 ACE, Users 읽기, SYSTEM/TrustedInstaller 권한 등 | 사용자·SYSTEM·Administrators 및 작업 폴더 상속 ACE |
| ACL 상속 차단 | false | false |
| 데이터 스트림 | 기본 `:$DATA`만 | 기본 `:$DATA`만 |
| fsutil sparse queryflag | sparse 아님, 종료 0 | 동일 |
| fsutil reparsepoint query | 오류 4390: reparse point 아님, 종료 1 | 동일 |
| fsutil file queryfileid | 읽기 성공, 종료 0 | 읽기 성공, 각각 별도 파일 ID |

8개 경로 모두 Get-Acl·스트림 열거 접근 오류는 없었다. `fsutil`의 오류 4390은 권한 거부가 아니라 reparse point가 아니라는 결과다. 파일 자체에 ReadOnly·압축·스파스·reparse 속성이나 Zone.Identifier 등 추가 ADS 차이를 찾지 못했다. 생성/수정 시각과 파일 ID는 JSON에 보존했으며 사본과 설치본의 시각 차이를 바이너리 내용 차이로 해석하지 않는다.

설치 EXE의 SDDL에는 `WIN://SYSAPPID Contains "Dohi.FileRenamerDohi_0xzf0d7sark16"` 또는 대조군 패키지명을 사용하는 조건부 읽기·실행 ACE가 있고, 일반 사본은 사용자 소유의 작업 폴더 ACL을 상속한다. `Get-Acl.Access`의 요약만으로 조건을 놓치지 않도록 원본 SDDL도 보존했다. 앱과 대조군 설치 ACL의 차이는 패키지 identity/SID에 대응한다.

**해석 한계:** 소유자·DACL·경로·패키지 문맥은 함께 달라져 각각을 독립 변수로 분리하지 못했다. 일반 읽기, PE 추출, mt 추출, BinaryInfo.LoadBinary는 설치 경로에서도 성공했다. 따라서 단순히 “설치 파일을 읽을 권한이 없다”는 설명은 충분하지 않다. 분석기 내부의 추가 접근·이미지 매핑 동작과 ACL/패키지 문맥의 상호작용은 남은 가설이다. 실패 접근의 종류·요구 권한·반환 코드를 이번에 추적하지 않았다.

## 4. 독립 BinaryInfo 재검사와 런타임 확인의 구분

근거: [직접 수집한 8조건 결과](binaryinfo-independent.json), [실행 환경·분석기 해시](collection-environment.json). 64비트 Windows PowerShell 5.1, STA, `Elevated=false`. BinaryInfo interop를 로드하여 각 조건마다 새 COM 객체에서 `LoadBinary(path)` → `IsPerMonitorV2DPIAwarenessSet()` → `UnloadBinary()`를 호출했다.

| 대상 | 설치본 | 기존 일반 폴더 사본 | 이번에 읽어 만든 일반 사본 | 원본 MSIX EXE 추출본 |
|---|---|---|---|---|
| 앱 | E_FAIL, Result=null | True | True | True |
| 대조군 | E_FAIL, Result=null | True | True | True |

모든 조건에서 LoadBinary는 성공했다. E_FAIL은 `False` 반환과 구분했다. EXE SHA256은 앱 전체 4조건 `DAE38E41528B1E0F37E3D807885390A7694075B58085FC5AEDB6208F2AB1664F`, 대조군 전체 4조건 `6225B1DA18E849EA05B7427DCA7E76D41AD8DD28CEA35569FC6D29B93EF75433`로 각각 동일하다. 기존 개발 결과를 단순 전재하지 않고 QA 경로의 새 사본에서도 재현했다. 새 사본의 물리 경로에도 한글이 있으므로 한글 경로 자체가 항상 실패한다는 가설은 맞지 않는다.

**실제 런타임 DPI 인식은 이번 작업에서 확인하지 않았다.** 관제가 별도로 확인하는 항목으로 남긴다. 앱 시작·UI 자동화·배율 변경을 하지 않았으며, BinaryInfo의 True는 실제 창의 PerMonitorV2 동작이나 잘림·겹침 부재를 입증하지 않는다. 앞선 사용자 총평이나 11월의 런타임 기록을 이번 직접 관찰로 취급하지 않았다.

보조적으로 현재 QA `src`에서 DPI API·AppContext 관련 문자열을 검색했다. 결과는 app.manifest의 DPI 선언 2행뿐이며 [검색 명령·출력](source-dpi-search.json)에 보존했다. 이는 설치된 관리 코드 전체와 현재 소스가 일치한다거나 동적·간접 호출이 없다는 증거는 아니다.

## 5. 수정 후보·남은 반증 가능성

| 후보 | 현재 근거 | 판단 |
|---|---|---|
| DPI 값·네임스페이스·리소스 ID 오류 또는 중복 | 원시 PE 추출, XML 경로 검사, 원시 XML mt 검사 | 확인되지 않음 |
| 원본 MSIX와 설치 manifest/EXE 차이 | 각 원본·설치·일반 사본 해시 및 Appx 바이트 일치 | 검사한 파일에서 확인되지 않음 |
| Appx EntryPoint/runFullTrust/대상 OS 누락 | 4개 AppxManifest 구조 대조 | 확인되지 않음 |
| BOM·XML 선언·직렬화 차이 | 원시 앱과 대조군 차이 있음, 둘 다 일반 폴더 True·설치 E_FAIL | 단독 원인 근거 부족; 원시 바이트 동일 주장만 보완 |
| assemblyIdentity.type 생략 | 두 원시 XML에서 생략, 공식 문서는 win32 필수 표기 | 문서 준수 보완 후보. DPI 실패와 인과 미확인; 현재 배포본 수정하지 않음 |
| 구형 Appx 활성화 표현 | Windows.FullTrustApplication 사용 | 유효한 조합; uap10 표현 전환은 현상 해결 증거 없음 |
| 파일 특성·추가 ADS | 양쪽 Archive, 특수 속성 false, 기본 스트림뿐 | 관찰 차이 없음 |
| 설치 경로 ACL/패키지 문맥과 분석기의 추가 접근 | 소유자·조건부 ACE 차이와 위치별 재현 | 구체 원인 미확정; 실패 접근 추적이 필요 |
| 실제 WPF 창의 DPI·화면 결함 | 이번 실행 관찰 없음 | 배제하지 않음; 관제의 런타임 확인 필요 |

`type="win32"`를 추가하는 보완을 검토한다면 별도 시험 산출물로 동일 설치 경로 조건의 재현 여부를 비교해야 FR-01과의 인과를 평가할 수 있다. 일반 폴더에서는 현재 선언도 이미 True이므로 그곳의 성공만으로 해결이라고 판정할 수 없다. 이번에는 변형 패키지 생성·서명·설치를 수행하지 않았다. 서로 다른 독립 선언을 쓰는 대조군, 별도 PC/도구 버전 및 실패 파일 접근 추적이 남은 반증 수단이다.

## 재현 명령과 증거 검증

QA 워크트리에서 다음을 실행했다. [PE/XML 수집 스크립트](inspect_manifests.py), [속성·ACL·mt·BinaryInfo 수집 스크립트](Collect-FileEvidence.ps1), [결과 검증 스크립트](verify_evidence.py)에 세부 명령이 있다.

```powershell
python artifacts/qa/fr01-deep/inspect_manifests.py
powershell.exe -NoProfile -ExecutionPolicy Bypass -File artifacts/qa/fr01-deep/Collect-FileEvidence.ps1
python artifacts/qa/fr01-deep/verify_evidence.py
```

처음 PowerShell에서 `.ps1` 직접 실행은 로컬 실행 정책으로 차단됐다. 이후 비관리자 자식 PowerShell 한 프로세스에만 ExecutionPolicy 옵션을 지정해 실행했다. 시스템·사용자 실행 정책이나 WindowsApps ACL은 변경하지 않았다. 수집기는 관리자 토큰이면 중단하도록 되어 있다.

주요 개별 조회 형태는 다음과 같다. `$exe`, `$rawXml`, `$outXml`의 실제 절대 경로 및 출력·종료 코드는 해당 JSON에 기록했다.

```powershell
Get-Item -LiteralPath $exe -Force
Get-Acl -LiteralPath $exe
Get-Item -LiteralPath $exe -Stream '*'
fsutil.exe sparse queryflag $exe
fsutil.exe reparsepoint query $exe
fsutil.exe file queryfileid $exe
& $mt '-nologo' ("-inputresource:" + $exe + ';#1') ("-out:" + $outXml)
& $mt '-nologo' '-manifest' $rawXml '-validate_manifest' '-check_for_duplicates'
```

mt의 검증·중복 확인 옵션은 [Microsoft mt.exe 문서](https://learn.microsoft.com/en-us/windows/win32/sbscs/mt-exe)를 참조했다. mt 검증 성공과 앞서 지적한 문서상 type 속성 생략을 모두 기록하며, 파싱 성공을 모든 규격·동작 보장의 의미로 확대하지 않는다.

[verification.json](verification.json)은 8개 EXE·4개 패키지 manifest의 일치/검증 결과를, [evidence-hashes.json](evidence-hashes.json)은 입력 및 산출물 SHA256을 보존한다. 입력 EXE·원본 MSIX·설치 AppxManifest의 수집 후 해시를 다시 대조한다. 관리자 작업·WindowsApps 권한 변경·런타임 DLL 삭제·커밋은 수행하지 않았다.
