import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/config_dao.dart';

/// Abre el panel para configurar o cambiar la API Key personal de Gemini.
/// Devuelve `true` si la clave fue guardada o eliminada.
Future<bool?> mostrarConfiguracionApiKey(
  BuildContext context, {
  String usuarioId = 'usr_01',
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ApiKeyConfigSheet(usuarioId: usuarioId),
  );
}

class _ApiKeyConfigSheet extends StatefulWidget {
  final String usuarioId;

  const _ApiKeyConfigSheet({required this.usuarioId});

  @override
  State<_ApiKeyConfigSheet> createState() => _ApiKeyConfigSheetState();
}

class _ApiKeyConfigSheetState extends State<_ApiKeyConfigSheet> {
  static const String _urlAiStudio = 'https://aistudio.google.com/apikey';

  final ConfigDao _configDao = ConfigDao();
  final TextEditingController _controller = TextEditingController();

  bool _cargando = true;
  bool _ocultarClave = true;
  bool _tieneClaveGuardada = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarClaveActual();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _cargarClaveActual() async {
    final actual = await _configDao.obtenerGeminiApiKey(
      usuarioId: widget.usuarioId,
    );
    if (!mounted) return;
    setState(() {
      if (actual != null && actual.isNotEmpty) {
        _controller.text = actual;
        _tieneClaveGuardada = true;
      }
      _cargando = false;
    });
  }

  Future<void> _copiarUrl() async {
    await Clipboard.setData(const ClipboardData(text: _urlAiStudio));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'Enlace copiado. Ábrelo en tu navegador para generar tu clave.'),
      ),
    );
  }

  Future<void> _guardar() async {
    final clave = _controller.text.trim();
    if (clave.length < 15) {
      setState(() {
        _error = 'Ingresa una API Key válida de Google AI Studio.';
      });
      return;
    }

    await _configDao.guardarGeminiApiKey(
      clave,
      usuarioId: widget.usuarioId,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _eliminar() async {
    await _configDao.eliminarGeminiApiKey(usuarioId: widget.usuarioId);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        4,
        18,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: _cargando
          ? const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Configurar Gemini AI (una sola vez)',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tu clave se guarda únicamente en este dispositivo. Después podrás cambiarla en Perfil → Ajustes de IA.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '¿Cómo obtener tu API Key gratuita?',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '1. Abre aistudio.google.com/apikey en tu navegador.\n'
                          '2. Inicia sesión con tu cuenta de Google.\n'
                          '3. Toca "Create API key" (no requiere tarjeta).\n'
                          '4. Copia la clave que empieza por "AIza..." y pégala abajo.',
                          style: TextStyle(fontSize: 12.5, height: 1.45),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _copiarUrl,
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text(
                              'Copiar enlace de Google AI Studio',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _controller,
                    obscureText: _ocultarClave,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Tu Gemini API Key',
                      hintText: 'AIzaSy...',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.key_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _ocultarClave = !_ocultarClave),
                        icon: Icon(
                          _ocultarClave
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.alertaUrgente,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: _guardar,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        _tieneClaveGuardada
                            ? 'Actualizar API Key'
                            : 'Guardar API Key',
                      ),
                    ),
                  ),
                  if (_tieneClaveGuardada) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: _eliminar,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.alertaUrgente,
                        ),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Eliminar clave guardada'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
