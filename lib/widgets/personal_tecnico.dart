import 'package:flutter/material.dart';

import '../services/importador_excel.dart';
import '../services/resumen_cliente.dart';
import '../theme/app_theme.dart';
import 'piezas.dart';

/// Elige al técnico de la lista, sin tener que saberse su DNI.
Future<PersonaOperativa?> elegirTecnico(BuildContext context) =>
    showDialog<PersonaOperativa>(
      context: context,
      builder: (_) => const _ElegirTecnico(),
    );

List<PersonaOperativa> buscarPersonal(String texto) {
  final q = texto.trim().toLowerCase();
  return DatosOficina.instancia.personal.values
      .where(
        (p) =>
            '${p.nombre} ${p.dni} ${p.razonSocial}'.toLowerCase().contains(q),
      )
      .toList()
    ..sort((a, b) => a.nombre.compareTo(b.nombre));
}

class _ElegirTecnico extends StatefulWidget {
  const _ElegirTecnico();

  @override
  State<_ElegirTecnico> createState() => _ElegirTecnicoState();
}

class _ElegirTecnicoState extends State<_ElegirTecnico> {
  String _busca = '';

  @override
  Widget build(BuildContext context) {
    final lista = buscarPersonal(_busca);
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('¿Qué técnico hizo el trabajo?'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('buscar_tecnico'),
                autofocus: true,
                onChanged: (x) => setState(() => _busca = x),
                onSubmitted: (_) {
                  if (lista.length == 1) Navigator.pop(context, lista.single);
                },
                decoration: const InputDecoration(
                  hintText: 'Nombre, DNI o empresa',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
              const SizedBox(height: 8),
              for (final p in lista.take(40))
                ListTile(
                  key: ValueKey('tecnico_${p.dni}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(ResumenCliente.sinGritar(p.nombre)),
                  subtitle: Text(
                    [
                      p.dni,
                      p.razonSocial,
                    ].where((x) => x.isNotEmpty).join(' · '),
                  ),
                  onTap: () => Navigator.pop(context, p),
                ),
              if (lista.length > 40)
                const Text('Hay más: escribe parte del nombre.'),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No está en la lista. Puedes agregarlo.'),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        OutlinedButton(
          onPressed: () async {
            final p = await editarPersona(context);
            if (p != null && context.mounted) Navigator.pop(context, p);
          },
          child: const Text('Agregar técnico'),
        ),
      ],
    );
  }
}

/// Agrega un técnico, o cambia sus datos si se pasa [actual].
Future<PersonaOperativa?> editarPersona(
  BuildContext context, {
  PersonaOperativa? actual,
}) => showDialog<PersonaOperativa>(
  context: context,
  builder: (_) => _EditarPersona(actual: actual),
);

class _EditarPersona extends StatefulWidget {
  final PersonaOperativa? actual;
  const _EditarPersona({this.actual});

  @override
  State<_EditarPersona> createState() => _EditarPersonaState();
}

class _EditarPersonaState extends State<_EditarPersona> {
  late final _dni = TextEditingController(text: widget.actual?.dni);
  late final _nombre = TextEditingController(text: widget.actual?.nombre);
  late final _empresa = TextEditingController(text: widget.actual?.razonSocial);
  String _error = '';

  @override
  void dispose() {
    _dni.dispose();
    _nombre.dispose();
    _empresa.dispose();
    super.dispose();
  }

  void _guardar() {
    final datos = DatosOficina.instancia;
    final dni = _dni.text.trim(), nombre = _nombre.text.trim();
    final error = !RegExp(r'^\d{8}$').hasMatch(dni)
        ? 'El DNI tiene 8 números.'
        : nombre.isEmpty
        ? 'Escribe el nombre.'
        : widget.actual == null && datos.persona(dni) != null
        ? 'Ese DNI ya está en la lista: '
              '${ResumenCliente.sinGritar(datos.persona(dni)!.nombre)}.'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final p = PersonaOperativa(
      dni,
      nombre.toUpperCase(),
      _empresa.text.trim().toUpperCase(),
    );
    datos.ponerPersona(p);
    Navigator.pop(context, p);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    scrollable: true,
    title: Text(widget.actual == null ? 'Técnico nuevo' : 'Cambiar datos'),
    content: SizedBox(
      width: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('persona_dni'),
            controller: _dni,
            enabled: widget.actual == null,
            autofocus: widget.actual == null,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'DNI'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('persona_nombre'),
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Nombre completo'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('persona_empresa'),
            controller: _empresa,
            decoration: const InputDecoration(labelText: 'Empresa (opcional)'),
            onSubmitted: (_) => _guardar(),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Etiqueta(_error, aviso: true),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _guardar, child: const Text('Guardar')),
    ],
  );
}

/// Lista del personal en «Datos de oficina».
class ListaPersonal extends StatefulWidget {
  const ListaPersonal({super.key});

  @override
  State<ListaPersonal> createState() => _ListaPersonalState();
}

class _ListaPersonalState extends State<ListaPersonal> {
  String _busca = '';

  void _quitar(PersonaOperativa p) {
    DatosOficina.instancia.quitarPersona(p.dni);
    avisar(
      context,
      '${ResumenCliente.sinGritar(p.nombre)} ya no está en la lista. Sus '
      'boletas no cambian.',
      deshacer: () => DatosOficina.instancia.ponerPersona(p),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: DatosOficina.instancia,
    builder: (context, _) => _lista(context),
  );

  Widget _lista(BuildContext context) {
    final total = DatosOficina.instancia.personal.length;
    final lista = buscarPersonal(_busca);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              'Personal técnico ($total)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            OutlinedButton.icon(
              onPressed: () => editarPersona(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Agregar técnico'),
            ),
          ],
        ),
        if (total > 8) ...[
          const SizedBox(height: 8),
          TextField(
            onChanged: (x) => setState(() => _busca = x),
            decoration: const InputDecoration(
              hintText: 'Nombre, DNI o empresa',
              prefixIcon: Icon(Icons.search, size: 18),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (lista.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    total == 0
                        ? 'Agrega a quienes hacen el mantenimiento, o cárgalos '
                              'con el Excel. Luego los eliges en cada boleta.'
                        : 'Nadie coincide con la búsqueda.',
                  ),
                ),
              for (final p in lista.take(40))
                ListTile(
                  dense: true,
                  title: Text(ResumenCliente.sinGritar(p.nombre)),
                  subtitle: Text(
                    [
                      'DNI ${p.dni}',
                      p.razonSocial,
                    ].where((x) => x.isNotEmpty).join(' · '),
                    style: const TextStyle(color: AppColors.tintaSuave),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => editarPersona(context, actual: p),
                        child: const Text('Cambiar'),
                      ),
                      TextButton(
                        onPressed: () => _quitar(p),
                        child: const Text('Quitar'),
                      ),
                    ],
                  ),
                ),
              if (lista.length > 40)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Se muestran 40 de ${lista.length}. Usa el buscador.',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
