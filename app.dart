import 'package:flutter/material.dart';

void main() {
  runApp(OlxServicesApp());
}

class OlxServicesApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OLX Services',
      theme: ThemeData(
        primaryColor: Color(0xFF002F34),
        scaffoldBackgroundColor: Colors.grey[100],
      ),
      home: MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  bool _isProviderMode = false;

  void _toggleRole() {
    setState(() {
      _isProviderMode = !_isProviderMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isProviderMode ? ProviderDashboard() : ClientHome(),
      bottomNavigationBar: BottomAppBar(
        shape: CircularNotchedRectangle(),
        notchMargin: 8.0,
        child: Container(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(icon: Icon(Icons.home, color: _currentIndex == 0 ? Color(0xFF002F34) : Colors.grey), onPressed: () => setState(() => _currentIndex = 0)),
              IconButton(icon: Icon(Icons.chat_bubble_outline, color: _currentIndex == 1 ? Color(0xFF002F34) : Colors.grey), onPressed: () => setState(() => _currentIndex = 1)),
              SizedBox(width: 40), // Space for Sell button
              IconButton(icon: Icon(Icons.favorite_border, color: _currentIndex == 2 ? Color(0xFF002F34) : Colors.grey), onPressed: () => setState(() => _currentIndex = 2)),
              IconButton(icon: Icon(Icons.person_outline, color: _currentIndex == 3 ? Color(0xFF002F34) : Colors.grey), onPressed: () => setState(() => _currentIndex = 3)),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        onPressed: _toggleRole,
        backgroundColor: _isProviderMode ? Colors.green : Color(0xFF002F34),
        child: Icon(_isProviderMode ? Icons.settings : Icons.add, color: Colors.white),
      ),
    );
  }
}

class ClientHome extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          backgroundColor: Colors.white,
          title: Row(
            children: [
              Icon(Icons.location_on, color: Colors.black, size: 18),
              SizedBox(width: 5),
              Text("Lahore, Pakistan", style: TextStyle(color: Colors.black, fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(60),
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: TextField(
                decoration: InputDecoration(
                  hintText: "Search for Electricians, Plumbers...",
                  prefixIcon: Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.grey[200],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Categories", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 10),
                Container(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      CategoryItem(icon: Icons.flash_on, label: "Electrician"),
                      CategoryItem(icon: Icons.build, label: "Mechanic"),
                      CategoryItem(icon: Icons.opacity, label: "Plumber"),
                      CategoryItem(icon: Icons.format_paint, label: "Painter"),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => ProviderCard(),
            childCount: 5,
          ),
        ),
      ],
    );
  }
}

class ProviderCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.all(8),
      child: ListTile(
        leading: CircleAvatar(backgroundImage: NetworkImage('https://picsum.photos/200')),
        title: Text("Professional Service Provider"),
        subtitle: Text("Electrician • Rs. 500/hr"),
        trailing: ElevatedButton(
          onPressed: () {},
          child: Text("Hire"),
          style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34)),
        ),
      ),
    );
  }
}

class CategoryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  CategoryItem({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(right: 20),
      child: Column(
        children: [
          CircleAvatar(radius: 25, backgroundColor: Colors.white, child: Icon(icon, color: Color(0xFF002F34))),
          SizedBox(height: 5),
          Text(label, style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class ProviderDashboard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text("Provider Console", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          SizedBox(height: 10),
          ElevatedButton(onPressed: () {}, child: Text("Create Service Profile")),
        ],
      ),
    );
  }
}
