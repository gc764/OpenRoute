import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          ListTile(
            leading: Icon(Icons.school),
            title: Text('Routing area'),
            subtitle: Text('Rutgers University–New Brunswick only'),
          ),
          Divider(),
          ListTile(
            leading: Icon(Icons.map),
            title: Text('Map data'),
            subtitle: Text('OpenStreetMap'),
          ),
          ListTile(
            leading: Icon(Icons.directions_bike),
            title: Text('Bike routing'),
            subtitle: Text('BRouter trekking profile'),
          ),
          Divider(),
          ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('OpenRoute V2'),
            subtitle: Text('Rutgers campus cycling prototype'),
          ),
        ],
      ),
    );
  }
}
