# Correções realizadas no projeto Flutter

Este pacote é a versão corrigida do projeto didático **ConnectEdu Flutter**.

## Principais correções

1. Atualizado `android/app/build.gradle` para `compileSdk 36` e `targetSdk 36`.
2. Adicionado plugin Kotlin Android no módulo `app`.
3. Declarado Kotlin Gradle Plugin `2.3.0` em `android/settings.gradle`.
4. Adicionado `com.android.library` em `android/settings.gradle` para compatibilidade com plugins Android federados.
5. Padronizado Java e Kotlin para JVM 17:
   - `sourceCompatibility JavaVersion.VERSION_17`
   - `targetCompatibility JavaVersion.VERSION_17`
   - `kotlinOptions { jvmTarget = '17' }`
   - `kotlin { jvmToolchain(17) }`
6. Removida a dependência de configuração antiga que fazia Kotlin compilar com JVM 21.
7. Atualizado `pubspec.yaml` para refletir Flutter/Dart compatíveis com os plugins atuais.
8. Fixadas as versões dos pacotes para evitar atualização automática quebrar o build.
9. Revisado `AndroidManifest.xml` com permissões de rede, Bluetooth BLE e localização.
10. Corrigido ponto de lint assíncrono na tela de login, evitando uso de `BuildContext` após `await` sem checar `mounted`.

## Requisitos para executar

- Flutter 3.35 ou superior.
- Dart 3.9 ou superior.
- Android SDK Platform 36 instalada.
- Android Gradle Plugin 8.12.1 ou superior, já configurado no projeto.
- JDK 17 selecionado no Android Studio para o Gradle.

## Comandos recomendados

No terminal, dentro da pasta do projeto:

```powershell
flutter clean
flutter pub get
flutter run
```

Se houver cache antigo:

```powershell
Remove-Item -Recurse -Force ".\.dart_tool" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force ".\build" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force ".\android\.gradle" -ErrorAction SilentlyContinue
flutter pub get
flutter run
```

## Observação sobre Bluetooth

A varredura Bluetooth funciona com **Bluetooth Low Energy (BLE)**. Dispositivos Bluetooth Classic, como HC-05, HC-06, fones de ouvido e caixas de som, normalmente não aparecem na busca BLE.
