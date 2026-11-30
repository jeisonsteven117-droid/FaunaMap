import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/comentario_dao.dart';
import 'package:faunamap/models/comentario_model.dart';

Future<void> mostrarComentariosAvistamiento(
  BuildContext context, {
  required String avistamientoId,
  required String rolActual,
  String? tituloAvistamiento,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ComentariosSheet(
      avistamientoId: avistamientoId,
      rolActual: rolActual,
      tituloAvistamiento: tituloAvistamiento,
    ),
  );
}

class _ComentariosSheet extends StatefulWidget {
  final String avistamientoId;
  final String rolActual;
  final String? tituloAvistamiento;

  const _ComentariosSheet({
    required this.avistamientoId,
    required this.rolActual,
    this.tituloAvistamiento,
  });

  @override
  State<_ComentariosSheet> createState() => _ComentariosSheetState();
}

class _ComentariosSheetState extends State<_ComentariosSheet> {
  final ComentarioDao _comentarioDao = ComentarioDao();
  final TextEditingController _textoController = TextEditingController();

  List<ComentarioModel> _comentarios = [];
  bool _cargando = true;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _cargarComentarios();
  }

  @override
  void dispose() {
    _textoController.dispose();
    super.dispose();
  }

  Future<void> _cargarComentarios() async {
    final lista = await _comentarioDao.obtenerPorAvistamiento(
      widget.avistamientoId,
    );
    if (!mounted) return;
    setState(() {
      _comentarios = lista;
      _cargando = false;
    });
  }

  Future<void> _enviarComentario() async {
    final texto = _textoController.text.trim();
    if (texto.isEmpty || _enviando) return;

    setState(() => _enviando = true);

    final ahora = DateTime.now();
    final esExperto = widget.rolActual == 'experto';

    final nuevo = ComentarioModel(
      id: 'com_${ahora.millisecondsSinceEpoch}',
      avistamientoId: widget.avistamientoId,
      usuarioId: 'usr_01',
      autorNombre:
          esExperto ? 'Jeison Patarroyo (Validador)' : 'Jeison Patarroyo',
      autorRol: widget.rolActual,
      contenido: texto,
      fechaHora: ahora.toIso8601String(),
    );

    await _comentarioDao.insertar(nuevo);
    _textoController.clear();

    if (!mounted) return;
    setState(() => _enviando = false);
    await _cargarComentarios();
  }

  String _formatearFecha(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m • $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.68,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.tituloAvistamiento != null
                  ? 'Comunidad • ${widget.tituloAvistamiento}'
                  : 'Comentarios de comunidad',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            const Text(
              'Debate rasgos clave, hábitat o posibles taxones antes de cerrar la validación.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _cargando
                  ? const Center(child: CircularProgressIndicator())
                  : _comentarios.isEmpty
                      ? const Center(
                          child: Text(
                            'Aún no hay comentarios.\nInicia la conversación aportando un rasgo observado.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _comentarios.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final c = _comentarios[index];
                            final esExperto = c.autorRol == 'experto';

                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: esExperto
                                    ? AppColors.primary.withValues(alpha: 0.07)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: esExperto
                                      ? AppColors.primary
                                          .withValues(alpha: 0.28)
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          c.autorNombre,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: esExperto
                                              ? AppColors.primary
                                              : Colors.grey.shade600,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          esExperto ? 'Experto' : 'Ciudadano',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    c.contenido,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatearFecha(c.fechaHora),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textoController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _enviarComentario(),
                    decoration: const InputDecoration(
                      hintText: 'Aporta una observación o sugerencia...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _enviando ? null : _enviarComentario,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
