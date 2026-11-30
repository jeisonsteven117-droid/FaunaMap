import 'dart:io';
import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/config_dao.dart';
import 'package:faunamap/data/remote/ia_service.dart';
import 'package:faunamap/shared/widgets/api_key_config_sheet.dart';

Future<ResultadoIdentificacion?> mostrarIdentificadorParcial(
  BuildContext context, {
  File? fotoPrincipal,
}) {
  return showModalBottomSheet<ResultadoIdentificacion>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _IdentificadorParcialSheet(
      fotoPrincipal: fotoPrincipal,
    ),
  );
}

class _IdentificadorParcialSheet extends StatefulWidget {
  final File? fotoPrincipal;

  const _IdentificadorParcialSheet({this.fotoPrincipal});

  @override
  State<_IdentificadorParcialSheet> createState() =>
      _IdentificadorParcialSheetState();
}

class _IdentificadorParcialSheetState
    extends State<_IdentificadorParcialSheet> {
  final IaService _iaService = IaService();
  final ConfigDao _configDao = ConfigDao();
  final TextEditingController _rasgosController = TextEditingController();

  bool _modoGemini = false;
  String _grupoFiltro = 'Todos';
  String? _apiKeyGuardada;
  List<ResultadoIdentificacion> _resultadosOffline = [];
  ResultadoIdentificacion? _resultadoGemini;
  bool _cargando = false;
  String? _error;

  static const List<String> _grupos = [
    'Todos',
    'Aves',
    'Mamíferos',
    'Reptiles',
    'Anfibios',
    'Insectos y Artrópodos',
    'Invertebrados',
    'Peces',
    'Moluscos',
  ];

  @override
  void initState() {
    super.initState();
    _cargarApiKeyGuardada();
    _buscarOffline();
  }

  @override
  void dispose() {
    _rasgosController.dispose();
    super.dispose();
  }

  Future<void> _cargarApiKeyGuardada() async {
    final clave = await _configDao.obtenerGeminiApiKey();
    if (!mounted) return;
    setState(() => _apiKeyGuardada = clave);
  }

  Future<void> _abrirConfiguracionClave() async {
    final cambio = await mostrarConfiguracionApiKey(context);
    if (cambio == true) {
      await _cargarApiKeyGuardada();
      if (!mounted) return;
      setState(() => _error = null);
    }
  }

  Future<void> _buscarOffline() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final lista = await _iaService.sugerirOfflinePorRasgos(
      grupoBiologico: _grupoFiltro,
      consultaRasgos: _rasgosController.text,
    );
    if (!mounted) return;
    setState(() {
      _resultadosOffline = lista;
      _cargando = false;
    });
  }

  Future<void> _ejecutarGemini() async {
    if (widget.fotoPrincipal == null) {
      setState(() {
        _error = 'Primero toma o selecciona al menos una foto en Captura.';
      });
      return;
    }

    final clave = _apiKeyGuardada;
    if (clave == null || clave.isEmpty) {
      await _abrirConfiguracionClave();
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
      _resultadoGemini = null;
    });

    try {
      final res = await _iaService.preanalizarFotoConGemini(
        archivoImagen: widget.fotoPrincipal!,
        apiKey: clave,
      );
      if (!mounted) return;
      setState(() {
        _resultadoGemini = res;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _cargando = false;
      });
    }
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
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Identificador parcial (preliminar)',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Sugerencia de apoyo en campo; siempre queda sujeta a validación experta.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Offline (Rasgos)')),
                    selected: !_modoGemini,
                    onSelected: (_) => setState(() {
                      _modoGemini = false;
                      _error = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('IA Foto (Gemini)')),
                    selected: _modoGemini,
                    onSelected: (_) => setState(() {
                      _modoGemini = true;
                      _error = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _modoGemini ? _buildPanelGemini() : _buildPanelOffline(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPanelOffline() {
    return Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: _grupoFiltro,
          decoration: const InputDecoration(
            labelText: 'Grupo biológico observado',
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: _grupos
              .map((g) => DropdownMenuItem(value: g, child: Text(g)))
              .toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() => _grupoFiltro = val);
              _buscarOffline();
            }
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _rasgosController,
          onChanged: (_) => _buscarOffline(),
          decoration: const InputDecoration(
            labelText: 'Rasgos o nombre coloquial',
            hintText: 'Ej. araña, chucha, mantis, iguana, colibrí...',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : _resultadosOffline.isEmpty
                  ? const Center(
                      child: Text(
                        'Sin coincidencias en el catálogo local.\nPuedes guardarlo como "Por identificar".',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _resultadosOffline.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = _resultadosOffline[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          title: Text(
                            item.sugerencia,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'Nivel: ${item.rangoTaxonomico} • ${item.justificacion}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              item.porcentajeTexto,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          onTap: () => Navigator.pop(context, item),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildPanelGemini() {
    final tieneClave = _apiKeyGuardada != null && _apiKeyGuardada!.isNotEmpty;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.fotoPrincipal != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                widget.fotoPrincipal!,
                height: 130,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: const Text(
                'Toma o selecciona una foto en la pantalla de Captura para poder analizarla con Gemini.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          const SizedBox(height: 12),
          if (!tieneClave)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Configura tu API Key de Google una sola vez',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cada usuario usa su propia cuota gratuita de Google AI Studio. Después no se volverá a pedir.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _abrirConfiguracionClave,
                      icon: const Icon(Icons.key_outlined),
                      label: const Text('Configurar API Key (ver guía)'),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.validado.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: AppColors.validado,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'API Key guardada. Puedes cambiarla en Perfil → Ajustes de IA.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _cargando ? null : _ejecutarGemini,
                icon: _cargando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  _cargando
                      ? 'Analizando fotografía...'
                      : 'Preanalizar foto con IA',
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(
                color: AppColors.alertaUrgente,
                fontSize: 12,
              ),
            ),
          ],
          if (_resultadoGemini != null) ...[
            const SizedBox(height: 14),
            Card(
              color: AppColors.background,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _resultadoGemini!.sugerencia,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          _resultadoGemini!.porcentajeTexto,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nivel sugerido: ${_resultadoGemini!.rangoTaxonomico.toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryLight,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _resultadoGemini!.justificacion,
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () =>
                            Navigator.pop(context, _resultadoGemini),
                        icon: const Icon(Icons.check),
                        label: const Text('Aplicar sugerencia preliminar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
