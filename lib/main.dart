import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ponto de entrada do aplicativo.
///
/// O metodo main prepara o Flutter, cria os controladores do app e entrega tudo
/// ao Provider. O Provider permite que as telas leiam os dados dos controladores
/// sem precisar passar objetos manualmente por construtores.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()..loadSession()),
        ChangeNotifierProvider(create: (_) => ConnectivityController()..init()),
        ChangeNotifierProvider(create: (_) => BluetoothController()..init()),
      ],
      child: const ConnectEduApp(),
    ),
  );
}

/// Aplicativo principal.
///
/// A configuracao visual usa Material 3 para deixar a interface limpa e moderna.
class ConnectEduApp extends StatelessWidget {
  const ConnectEduApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ConnectEdu Flutter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Decide qual tela deve aparecer: login ou painel principal.
///
/// Enquanto o app verifica se existe sessao salva, mostra um carregamento.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    if (auth.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (auth.isLoggedIn) {
      return const HomePage();
    }

    return const LoginPage();
  }
}

/// Controlador responsavel pela autenticacao didatica local.
///
/// Este exemplo NAO usa Firebase nem servidor para evitar configuracoes externas.
/// Em producao, a senha nao deve ser fixa nem salva localmente: use um backend,
/// HTTPS, tokens seguros e regras de autorizacao adequadas.
class AuthController extends ChangeNotifier {
  static const String demoEmail = 'aluno@etec.dev';
  static const String demoPassword = '123456';
  static const String _sessionKey = 'connectedu_session_email';

  bool isLoading = true;
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  String? userEmail;
  String? lastError;

  bool get isLoggedIn => userEmail != null;

  /// Carrega uma sessao previamente salva no aparelho.
  Future<void> loadSession() async {
    try {
      userEmail = await _prefs.getString(_sessionKey);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Valida usuario e senha de demonstracao e salva a sessao localmente.
  Future<bool> login({required String email, required String password}) async {
    final normalizedEmail = email.trim().toLowerCase();
    lastError = null;
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 350));

    if (normalizedEmail == demoEmail && password == demoPassword) {
      await _prefs.setString(_sessionKey, normalizedEmail);
      userEmail = normalizedEmail;
      notifyListeners();
      return true;
    }

    lastError = 'E-mail ou senha invalidos. Use aluno@etec.dev / 123456.';
    notifyListeners();
    return false;
  }

  /// Remove a sessao salva e volta para a tela de login.
  Future<void> logout() async {
    await _prefs.remove(_sessionKey);
    userEmail = null;
    notifyListeners();
  }
}

/// Controlador de conectividade.
///
/// O pacote connectivity_plus informa quais interfaces de rede estao ativas.
/// Importante: rede ativa nao garante internet real, pois pode existir portal
/// cativo, roteador sem internet ou bloqueio de DNS.
class ConnectivityController extends ChangeNotifier {
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  List<ConnectivityResult> results = const [ConnectivityResult.none];
  DateTime? lastCheckedAt;
  String? lastError;

  bool get hasNetwork => !results.contains(ConnectivityResult.none);

  String get readableStatus {
    if (results.isEmpty) return 'Status desconhecido';
    return results.map(_labelFor).join(', ');
  }

  /// Faz a primeira leitura e passa a escutar alteracoes de conectividade.
  Future<void> init() async {
    await refresh();
    _subscription ??= _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> value) {
        results = value;
        lastCheckedAt = DateTime.now();
        lastError = null;
        notifyListeners();
      },
      onError: (Object error) {
        lastError = 'Erro ao observar conectividade: $error';
        notifyListeners();
      },
    );
  }

  /// Le a conectividade atual sob demanda.
  Future<void> refresh() async {
    try {
      results = await _connectivity.checkConnectivity();
      lastCheckedAt = DateTime.now();
      lastError = null;
    } catch (error) {
      lastError = 'Erro ao verificar conectividade: $error';
    }
    notifyListeners();
  }

  static String _labelFor(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.wifi:
        return 'Wi-Fi';
      case ConnectivityResult.mobile:
        return 'Dados moveis';
      case ConnectivityResult.ethernet:
        return 'Ethernet';
      case ConnectivityResult.vpn:
        return 'VPN';
      case ConnectivityResult.bluetooth:
        return 'Rede via Bluetooth';
      case ConnectivityResult.satellite:
        return 'Satelite';
      case ConnectivityResult.other:
        return 'Outro tipo de rede';
      case ConnectivityResult.none:
        return 'Sem conexao';
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

/// Controlador de Bluetooth Low Energy.
///
/// O FlutterBluePlus trabalha com BLE. Ele nao controla Bluetooth Classic,
/// como HC-05, HC-06, fones, caixas de som e teclados convencionais.
class BluetoothController extends ChangeNotifier {
  StreamSubscription<BluetoothAdapterState>? _adapterSubscription;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<bool>? _scanStateSubscription;

  bool _initialized = false;
  bool isSupported = false;
  bool isScanning = false;
  BluetoothAdapterState adapterState = BluetoothAdapterState.unknown;
  List<ScanResult> devices = <ScanResult>[];
  String message = 'Bluetooth ainda nao inicializado.';

  /// Inicializa o plugin, observa o estado do adaptador e observa resultados.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      isSupported = await FlutterBluePlus.isSupported;
      if (!isSupported) {
        message = 'Este dispositivo nao informa suporte a Bluetooth BLE.';
        notifyListeners();
        return;
      }

      _adapterSubscription = FlutterBluePlus.adapterState.listen(
        (BluetoothAdapterState state) {
          adapterState = state;
          message = 'Estado do Bluetooth: ${_adapterStateLabel(state)}';
          notifyListeners();
        },
      );

      _scanSubscription = FlutterBluePlus.scanResults.listen(
        (List<ScanResult> results) {
          final sorted = List<ScanResult>.from(results)
            ..sort((a, b) => b.rssi.compareTo(a.rssi));
          devices = sorted;
          notifyListeners();
        },
        onError: (Object error) {
          message = 'Erro na varredura BLE: $error';
          notifyListeners();
        },
      );

      _scanStateSubscription = FlutterBluePlus.isScanning.listen((bool value) {
        isScanning = value;
        notifyListeners();
      });
    } catch (error) {
      message = 'Erro ao inicializar Bluetooth: $error';
      notifyListeners();
    }
  }

  /// Solicita as permissoes necessarias para Bluetooth em Android.
  ///
  /// Em Android 12+ sao importantes BLUETOOTH_SCAN e BLUETOOTH_CONNECT.
  /// A localizacao pode ser exigida pelo Android para permitir a varredura BLE,
  /// principalmente em Android 11 ou inferior.
  Future<bool> requestBluetoothPermissions() async {
    if (!Platform.isAndroid) return true;

    final statuses = await <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final allGranted = statuses.values.every((PermissionStatus status) {
      return status.isGranted || status.isLimited;
    });

    if (!allGranted) {
      message = 'Permissoes de Bluetooth/localizacao negadas. Abra as configuracoes do app e autorize.';
      notifyListeners();
    }

    return allGranted;
  }

  /// Tenta ativar o Bluetooth no Android.
  ///
  /// No iOS, o sistema nao permite que o app ligue o Bluetooth diretamente.
  Future<void> turnOnBluetooth() async {
    if (!isSupported) await init();

    if (!Platform.isAndroid) {
      message = 'Neste sistema, ative o Bluetooth manualmente nas configuracoes.';
      notifyListeners();
      return;
    }

    try {
      await requestBluetoothPermissions();
      await FlutterBluePlus.turnOn();
      message = 'Solicitacao para ligar o Bluetooth enviada.';
    } catch (error) {
      message = 'Nao foi possivel ligar o Bluetooth: $error';
    }
    notifyListeners();
  }

  /// Inicia uma busca de 10 segundos por dispositivos BLE proximos.
  Future<void> startScan() async {
    await init();

    if (!isSupported) {
      message = 'Bluetooth BLE nao suportado neste dispositivo.';
      notifyListeners();
      return;
    }

    final hasPermissions = await requestBluetoothPermissions();
    if (!hasPermissions) return;

    try {
      if (Platform.isAndroid) {
        await FlutterBluePlus.turnOn();
      }

      try {
        await FlutterBluePlus.adapterState
            .where((BluetoothAdapterState state) => state == BluetoothAdapterState.on)
            .first
            .timeout(const Duration(seconds: 8));
      } on TimeoutException {
        message = 'Bluetooth nao ficou ativo a tempo. Ligue o Bluetooth e tente novamente.';
        notifyListeners();
        return;
      }

      devices = <ScanResult>[];
      message = 'Buscando dispositivos BLE por 10 segundos...';
      notifyListeners();

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    } catch (error) {
      message = 'Falha ao iniciar varredura BLE: $error';
      notifyListeners();
    }
  }

  /// Interrompe a busca manualmente.
  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
      message = 'Varredura interrompida.';
    } catch (error) {
      message = 'Erro ao parar varredura: $error';
    }
    notifyListeners();
  }

  /// Abre a tela de configuracoes do aplicativo para ajuste de permissoes.
  Future<void> openPermissionSettings() async {
    await openAppSettings();
  }

  static String _adapterStateLabel(BluetoothAdapterState state) {
    switch (state) {
      case BluetoothAdapterState.on:
        return 'ligado';
      case BluetoothAdapterState.off:
        return 'desligado';
      case BluetoothAdapterState.turningOn:
        return 'ligando';
      case BluetoothAdapterState.turningOff:
        return 'desligando';
      case BluetoothAdapterState.unauthorized:
        return 'sem autorizacao';
      case BluetoothAdapterState.unavailable:
        return 'indisponivel';
      case BluetoothAdapterState.unknown:
        return 'desconhecido';
    }
  }

  @override
  void dispose() {
    _adapterSubscription?.cancel();
    _scanSubscription?.cancel();
    _scanStateSubscription?.cancel();
    super.dispose();
  }
}

/// Tela de login com credenciais didaticas.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController(text: AuthController.demoEmail);
  final TextEditingController _passwordController = TextEditingController(text: AuthController.demoPassword);
  bool _obscurePassword = true;
  bool _submitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    final auth = context.read<AuthController>();
    final success = await auth.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;

    setState(() => _submitting = false);

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.lastError ?? 'Falha de login.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.bluetooth_connected, size: 56, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 16),
                    Text(
                      'ConnectEdu Flutter',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Projeto didatico sobre conectividade, autenticacao e Bluetooth BLE.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'E-mail',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Senha',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.login),
                      label: Text(_submitting ? 'Entrando...' : 'Entrar'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Credenciais de teste: aluno@etec.dev / 123456',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tela principal com navegacao por secoes.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ConnectEdu Flutter'),
        actions: [
          Center(child: Text(auth.userEmail ?? '')),
          IconButton(
            tooltip: 'Sair',
            onPressed: () => context.read<AuthController>().logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: const [
          DashboardPage(),
          ConnectivityPage(),
          BluetoothPage(),
          AboutPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.wifi_outlined), selectedIcon: Icon(Icons.wifi), label: 'Rede'),
          NavigationDestination(icon: Icon(Icons.bluetooth_outlined), selectedIcon: Icon(Icons.bluetooth), label: 'Bluetooth'),
          NavigationDestination(icon: Icon(Icons.info_outline), selectedIcon: Icon(Icons.info), label: 'Sobre'),
        ],
      ),
    );
  }
}

/// Painel inicial do projeto.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityController>();
    final bluetooth = context.watch<BluetoothController>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Aula pratica: conectividade, autenticacao e Bluetooth',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Este aplicativo demonstra tres recursos comuns em apps reais: login, leitura do estado da rede e varredura Bluetooth BLE.',
        ),
        const SizedBox(height: 16),
        StatusCard(
          icon: Icons.verified_user_outlined,
          title: 'Autenticacao',
          subtitle: 'Sessao local ativa usando SharedPreferences.',
          statusText: 'Usuario autenticado',
          isPositive: true,
        ),
        StatusCard(
          icon: Icons.wifi,
          title: 'Conectividade',
          subtitle: 'Interfaces detectadas: ${connectivity.readableStatus}',
          statusText: connectivity.hasNetwork ? 'Rede ativa' : 'Sem rede',
          isPositive: connectivity.hasNetwork,
        ),
        StatusCard(
          icon: Icons.bluetooth,
          title: 'Bluetooth BLE',
          subtitle: bluetooth.message,
          statusText: bluetooth.isScanning ? 'Buscando' : 'Pronto',
          isPositive: bluetooth.adapterState == BluetoothAdapterState.on,
        ),
        const InfoBox(
          title: 'Atencao didatica',
          text: 'Para testar Bluetooth, use um aparelho fisico Android. Emuladores normalmente nao encontram dispositivos BLE reais.',
        ),
      ],
    );
  }
}

/// Tela de conectividade.
class ConnectivityPage extends StatelessWidget {
  const ConnectivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ConnectivityController>();

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Conectividade do dispositivo',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('A tela observa mudancas na rede e permite atualizar o status manualmente.'),
          const SizedBox(height: 16),
          StatusCard(
            icon: controller.hasNetwork ? Icons.cloud_done : Icons.cloud_off,
            title: 'Status atual',
            subtitle: controller.readableStatus,
            statusText: controller.hasNetwork ? 'Existe interface ativa' : 'Nenhuma interface ativa',
            isPositive: controller.hasNetwork,
          ),
          if (controller.lastCheckedAt != null)
            Text('Ultima verificacao: ${_formatDateTime(controller.lastCheckedAt!)}'),
          if (controller.lastError != null) ...[
            const SizedBox(height: 8),
            Text(controller.lastError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Atualizar agora'),
          ),
          const SizedBox(height: 16),
          const InfoBox(
            title: 'Importante',
            text: 'Conectividade ativa nao garante acesso real a internet. Um Wi-Fi de hotel, por exemplo, pode exigir login em portal cativo.',
          ),
        ],
      ),
    );
  }
}

/// Tela de Bluetooth BLE.
class BluetoothPage extends StatelessWidget {
  const BluetoothPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BluetoothController>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Bluetooth Low Energy (BLE)',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text('Use esta tela para solicitar permissoes e procurar dispositivos BLE proximos.'),
        const SizedBox(height: 16),
        StatusCard(
          icon: Icons.bluetooth,
          title: 'Adaptador Bluetooth',
          subtitle: controller.message,
          statusText: controller.adapterState == BluetoothAdapterState.on ? 'Ligado' : 'Verificar',
          isPositive: controller.adapterState == BluetoothAdapterState.on,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: controller.turnOnBluetooth,
              icon: const Icon(Icons.power_settings_new),
              label: const Text('Ligar Bluetooth'),
            ),
            FilledButton.tonalIcon(
              onPressed: controller.isScanning ? null : controller.startScan,
              icon: controller.isScanning
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.search),
              label: Text(controller.isScanning ? 'Buscando...' : 'Buscar BLE'),
            ),
            OutlinedButton.icon(
              onPressed: controller.isScanning ? controller.stopScan : null,
              icon: const Icon(Icons.stop),
              label: const Text('Parar'),
            ),
            OutlinedButton.icon(
              onPressed: controller.openPermissionSettings,
              icon: const Icon(Icons.settings),
              label: const Text('Permissoes'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Dispositivos encontrados (${controller.devices.length})',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (controller.devices.isEmpty)
          const InfoBox(
            title: 'Nenhum dispositivo listado',
            text: 'Coloque um dispositivo BLE em modo de divulgacao/advertising e toque em Buscar BLE. Fones, caixas de som e HC-05 geralmente usam Bluetooth Classic e nao aparecem como BLE compativel.',
          )
        else
          ...controller.devices.map((ScanResult result) {
            final advertisedName = result.advertisementData.advName;
            final platformName = result.device.platformName;
            final deviceName = advertisedName.isNotEmpty
                ? advertisedName
                : platformName.isNotEmpty
                    ? platformName
                    : 'Dispositivo sem nome';

            return Card(
              child: ListTile(
                leading: const Icon(Icons.memory),
                title: Text(deviceName),
                subtitle: Text('ID: ${result.device.remoteId}\nRSSI: ${result.rssi} dBm'),
                isThreeLine: true,
              ),
            );
          }),
      ],
    );
  }
}

/// Tela explicativa sobre o projeto.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        InfoBox(
          title: 'Objetivo pedagogico',
          text: 'Ensinar como um app Flutter pode integrar recursos reais do dispositivo: rede, sessao de usuario e Bluetooth BLE.',
        ),
        InfoBox(
          title: 'Limites do exemplo',
          text: 'A autenticacao e local e serve apenas para estudo. Apps reais devem usar backend seguro, criptografia, HTTPS e politicas de autorizacao.',
        ),
        InfoBox(
          title: 'Bluetooth BLE x Bluetooth Classic',
          text: 'Este app usa BLE. Modulos como HC-05 e HC-06 sao Bluetooth Classic e exigem outro tipo de biblioteca/plugin.',
        ),
      ],
    );
  }
}

/// Cartao visual para mostrar um recurso e seu estado.
class StatusCard extends StatelessWidget {
  const StatusCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.statusText,
    required this.isPositive,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String statusText;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    final color = isPositive ? Colors.green : Theme.of(context).colorScheme.error;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(subtitle),
                  const SizedBox(height: 8),
                  Chip(
                    label: Text(statusText),
                    avatar: Icon(isPositive ? Icons.check_circle : Icons.warning, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloco textual reutilizavel para explicacoes didaticas.
class InfoBox extends StatelessWidget {
  const InfoBox({required this.title, required this.text, super.key});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(text),
          ],
        ),
      ),
    );
  }
}

String _formatDateTime(DateTime value) {
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  final day = twoDigits(value.day);
  final month = twoDigits(value.month);
  final year = value.year.toString();
  final hour = twoDigits(value.hour);
  final minute = twoDigits(value.minute);
  return '$day/$month/$year $hour:$minute';
}
