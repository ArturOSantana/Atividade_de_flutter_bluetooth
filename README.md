# ConnectEdu Flutter — Conectividade, Autenticação e Bluetooth BLE

Projeto didático em Flutter/Dart para alunos do ensino médio técnico em Desenvolvimento de Sistemas.

O aplicativo demonstra três recursos comuns em aplicações mobile reais:

1. **Autenticação local didática** com e-mail/senha de demonstração.
2. **Conectividade** usando `connectivity_plus`.
3. **Bluetooth Low Energy (BLE)** usando `flutter_blue_plus`.

## Credenciais de teste

```text
E-mail: aluno@etec.dev
Senha: 123456
```

## Requisitos do ambiente

- Flutter 3.35 ou superior.
- Dart 3.9 ou superior.
- Android SDK Platform 36 instalada.
- Android Studio com Gradle JDK configurado para JDK 17.
- Aparelho Android físico para testar Bluetooth BLE.

> Observação: emuladores normalmente não localizam dispositivos Bluetooth BLE reais.

## Como executar

Abra o terminal na pasta raiz do projeto e execute:

```powershell
flutter clean
flutter pub get
flutter run
```

No Android Studio, abra a pasta do projeto e aguarde o carregamento do Gradle. Depois selecione um dispositivo Android físico e clique em **Run**.

## Correções aplicadas nesta versão

Esta versão já contém ajustes de compatibilidade para os erros de build mais comuns:

- `compileSdk 36` e `targetSdk 36`.
- Android Gradle Plugin 8.12.1.
- Kotlin Gradle Plugin 2.3.0.
- Plugin `org.jetbrains.kotlin.android` aplicado no módulo Android.
- Java e Kotlin padronizados para JVM 17.
- `kotlin { jvmToolchain(17) }` configurado.
- Versões dos pacotes fixadas no `pubspec.yaml` para evitar atualizações automáticas incompatíveis.
- Permissões Android revisadas para rede, Bluetooth BLE e localização.

## Estrutura principal

```text
lib/main.dart                                 Código principal Flutter/Dart
android/app/build.gradle                      Configuração Android do app
android/settings.gradle                       Plugins Gradle/Flutter/Kotlin
android/app/src/main/AndroidManifest.xml      Permissões Android
assets/diagrams/                              Imagens didáticas da apostila
scripts/limpar_e_executar_windows.ps1         Script auxiliar de limpeza e execução
CORRECOES_REALIZADAS.md                       Resumo técnico das correções
```

## Observação sobre Bluetooth

Este projeto usa **Bluetooth Low Energy (BLE)**. Ele não foi feito para Bluetooth Classic. Dispositivos como HC-05, HC-06, fones de ouvido, caixas de som, teclados e mouses podem aparecer nas configurações do sistema, mas geralmente não aparecem na varredura BLE do aplicativo.

## Se o build ainda falhar no Windows

Execute, dentro da pasta do projeto:

```powershell
.\scripts\limpar_e_executar_windows.ps1
```

Se o Android Studio informar que o SDK 36 não está instalado, acesse:

```text
File > Settings > Languages & Frameworks > Android SDK > SDK Platforms
```

Marque **Android API 36** e clique em **Apply**.
