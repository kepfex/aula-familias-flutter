import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_token_store.dart';
import 'features/auth/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SecureTokenStore();
  runApp(
    AulaFamilias(
      AuthService(
        ApiClient(http.Client()),
        storage,
        installationKey: storage.installationKey,
      ),
    ),
  );
}
