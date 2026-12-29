import 'package:web/web.dart';

/// The page takes its lights away.
void begin() => window.dispatchEvent(Event('game-begins'));
