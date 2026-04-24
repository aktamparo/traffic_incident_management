import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:traffic_incident_management/widgets/advanced_dropdown.dart';
import '../utils/date_formatter.dart';
import '../utils/design_system.dart';
import '../widgets/confirmation_modal.dart';
import '../widgets/main_layout.dart';
import 'incident_details_screen.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _incidents = [];
  List<Map<String, dynamic>> _incidentLog = [];
  List<Map<String, dynamic>> _zones = [];
  bool _isLoading = true;
  String _userDisplayName = 'User';

  // Initialize with empty lists (not null)
  List<String> _statusOptions = [];
  List<String> _incidentTypeOptions = [];

  // Real-time subscriptions
  RealtimeChannel? _incidentsSubscription;
  bool _realtimeReady = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  @override
  void dispose() {
    if (_incidentsSubscription != null) {
      _supabase.removeChannel(_incidentsSubscription!);
    }
    super.dispose();
  }

  Future<void> _initializeData() async {
    // Load everything in parallel
    await Future.wait([
      _loadEnums(),
      _loadZones(),
      _loadIncidents(),
      _loadIncidentLog(),
    ]);

    if (mounted) {
      // Load display name synchronously after other data loads
      _loadUserDisplayName();
      
      setState(() {
        _isLoading = false;
      });
      // Setup real-time listeners after initial load
      await _setupRealtimeListeners();
    }
  }

  Future<void> _setupRealtimeListeners() async {
    try {
      _incidentsSubscription = _supabase.channel('incidents_changes');
      
      _incidentsSubscription!
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'incidents',
            callback: (payload) async {
              try {
                print('Real-time update received: ${payload.eventType}');
                await _loadIncidents();
                await _loadIncidentLog();
              } catch (e) {
                print('Error in real-time listener callback: $e');
              }
            },
          )
          .subscribe();
      
      _realtimeReady = true;
      print('Real-time listeners set up successfully');
    } catch (e) {
      print('Error setting up real-time listeners: $e');
      _realtimeReady = false;
    }
  }

  Future<void> _loadEnums() async {
    try {
      // Fetch enum values from PostgreSQL system tables
      final statusResponse = await _supabase.rpc(
        'get_enum_values',
        params: {'enum_name': 'incident_status_enum'},
      );

      final typeResponse = await _supabase.rpc(
        'get_enum_values',
        params: {'enum_name': 'incident_type_enum'},
      );

      setState(() {
        _statusOptions = (statusResponse as List)
            .map((e) => e['enum_value'] as String)
            .toList();
        _incidentTypeOptions = (typeResponse as List)
            .map((e) => e['enum_value'] as String)
            .toList();
      });

      print('Loaded statuses: $_statusOptions');
      print('Loaded types: $_incidentTypeOptions');
    } catch (e) {
      print('Error loading enums from DB: $e');
      // Fallback to hardcoded values if function doesn't exist yet
      setState(() {
        _statusOptions = ['Reported', 'In Progress', 'Resolved', 'Cancelled'];
        _incidentTypeOptions = [
          'Accident',
          'Flooding',
          'Road Closure',
          'Construction',
          'Breakdown',
          'Stalled Vehicle',
        ];
      });
    }
  }

  Future<void> _loadZones() async {
    try {
      final response = await _supabase
          .from('zones')
          .select('zone_id, district_name')
          .order('district_name', ascending: true);

      setState(() {
        _zones = List<Map<String, dynamic>>.from(response);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading zones: $e')));
      }
    }
  }

  Future<void> _loadIncidents() async {
    try {
      // Filter for ACTIVE incidents only (Reported, In Progress) and NOT soft-deleted
      // Join with zones table to get district_name
      final response = await _supabase
          .from('incidents')
          .select('*, zones(district_name)')
          .or('incident_status.eq.Reported,incident_status.eq.In Progress')
          .filter('deleted_at', 'is', null)
          .order('reported_at', ascending: false);
      
      if (mounted) {
        setState(() {
          _incidents = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (e) {
      print('Error loading incidents: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading incidents: $e')),
        );
      }
    }
  }

  Future<void> _loadIncidentLog() async {
    try {
      // Filter for HISTORICAL incidents (Resolved, Cancelled) and NOT soft-deleted
      // Join with zones table to get district_name
      final response = await _supabase
          .from('incidents')
          .select('*, zones(district_name)')
          .or('incident_status.eq.Resolved,incident_status.eq.Cancelled')
          .filter('deleted_at', 'is', null)
          .order('resolved_at', ascending: false);

      if (mounted) {
        setState(() {
          _incidentLog = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (e) {
      print('Error loading incident log: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading incident log: $e')),
        );
      }
    }
  }

  Future<void> _createIncident(
    String type,
    String description,
    String zoneId,
  ) async {
    try {
      print('Creating incident: type=$type, zone=$zoneId');
      
      await _supabase.from('incidents').insert({
        'incident_type': type,
        'description': description,
        'zone_id': int.tryParse(zoneId) ?? 1,
        'incident_status': 'Reported',
        // reported_at is set by PostgreSQL DEFAULT NOW()
      });

      print('Incident created successfully, loading incidents...');
      await _loadIncidents();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incident created successfully')),
        );
      }
    } catch (e) {
      print('Error creating incident: $e');
      print('Error type: ${e.runtimeType}');
      
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error creating incident: $e')));
      }
    }
  }

  void _showIncidentDetails(Map<String, dynamic> incident) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => IncidentDetailsScreen(incident: incident),
      ),
    ).then((_) {
      // Refresh data whenever returning from details screen
      // (whether deleted, edited, or just viewed)
      _loadIncidents();
      _loadIncidentLog();
    });
  }

  void _showIncidentViewModal(Map<String, dynamic> incident) {
    final districtName = incident['zones'] != null
        ? incident['zones']['district_name']
        : 'Zone ${incident['zone_id']}';

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Incident Details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D3436),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.close, size: 24),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Incident Type
                _buildDetailRow('Incident Type', incident['incident_type'] ?? '-'),
                const SizedBox(height: 16),
                // Status
                _buildDetailRow('Status', incident['incident_status'] ?? '-'),
                const SizedBox(height: 16),
                // Location
                _buildDetailRow('Location (District)', districtName),
                const SizedBox(height: 16),
                // Description
                _buildDetailRow('Description', incident['description'] ?? '-'),
                const SizedBox(height: 16),
                // Coordinates
                if (incident['latitude'] != null && incident['longitude'] != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDetailRow(
                        'Coordinates',
                        '${incident['latitude']}, ${incident['longitude']}',
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                const SizedBox(height: 16),
                // Timeline Section
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Timeline',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF636E72),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Column(
                        children: [
                          // Reported
                          _buildTimelineItemInModal(
                            'Reported',
                            DateFormatter.formatDateTime(incident['reported_at']),
                            Icons.check_circle,
                            const Color(0xFFFF9800),
                          ),
                          // In Progress (if applicable)
                          if (incident['in_progress_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItemInModal(
                                  'In Progress',
                                  DateFormatter.formatDateTime(incident['in_progress_at']),
                                  Icons.hourglass_bottom,
                                  const Color(0xFF2196F3),
                                ),
                              ],
                            ),
                          // Resolved (if applicable)
                          if (incident['incident_status'] == 'Resolved' && incident['resolved_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItemInModal(
                                  'Resolved',
                                  DateFormatter.formatDateTime(incident['resolved_at']),
                                  Icons.check_circle,
                                  const Color(0xFF43A047),
                                ),
                              ],
                            ),
                          // Cancelled (if applicable)
                          if (incident['incident_status'] == 'Cancelled' && incident['cancelled_at'] != null)
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                                  child: Divider(color: Colors.grey[200]),
                                ),
                                _buildTimelineItemInModal(
                                  'Cancelled',
                                  DateFormatter.formatDateTime(incident['cancelled_at']),
                                  Icons.cancel,
                                  const Color(0xFFE53935),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildDetailRow(
                  'Incident ID',
                  incident['incident_id'].toString(),
                ),
                const SizedBox(height: 16),
                // Zone ID
                _buildDetailRow(
                  'Zone ID',
                  incident['zone_id'].toString(),
                ),
                const SizedBox(height: 24),
                // Close Button
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFD770), Color(0xFFFFC94D)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                          child: Text(
                            'Close',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: Color(0xFF2D3436),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItemInModal(
    String status,
    String dateTime,
    IconData icon,
    Color color,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                status,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3436),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateTime,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF636E72),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showCreateIncidentDialog() {
    final descriptionController = TextEditingController();
    String? selectedType;
    String? selectedDistrictName;

    if (_incidentTypeOptions.isEmpty) {
      descriptionController.dispose();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No incident types available')),
      );
      return;
    }

    if (_zones.isEmpty) {
      descriptionController.dispose();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No zones available')));
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Create New Incident',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2D3436),
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              descriptionController.dispose();
                              Navigator.pop(context);
                            },
                            child: const Icon(Icons.close, size: 24),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Incident Type Dropdown
                      AdvancedDropdown(
                        labelText: 'Incident Type',
                        value: selectedType,
                        items: _incidentTypeOptions,
                        onChanged: (value) {
                          setDialogState(() {
                            selectedType = value;
                          });
                        },
                        hintText: 'Select incident type',
                      ),
                      const SizedBox(height: 16),
                      // Description Label
                      const Text(
                        'Description',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF636E72),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Description TextField
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: BanDashiShadows.smallShadow,
                          border: Border.all(
                            color: Colors.black.withOpacity(0.05),
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: descriptionController,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.all(12),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: 'Enter incident description',
                            hintStyle:
                                const TextStyle(color: Color(0xFFBDC3C7)),
                          ),
                          maxLines: 3,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF2D3436),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // District Dropdown
                      AdvancedDropdown(
                        labelText: 'District Name',
                        value: selectedDistrictName,
                        items: _zones
                            .map((zone) =>
                                zone['district_name'] as String? ?? 'Unknown')
                            .toSet()
                            .toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            selectedDistrictName = value;
                          });
                        },
                        hintText: 'Select a district',
                      ),
                      const SizedBox(height: 24),
                      // Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () {
                              descriptionController.dispose();
                              Navigator.pop(context);
                            },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFFE0E0E0),
                                  width: 1,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF636E72),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () {
                              if (selectedType != null &&
                                  descriptionController.text.isNotEmpty &&
                                  selectedDistrictName != null) {
                                // Find zone_id for selected district name
                                final selectedZone = _zones.firstWhere(
                                  (zone) => zone['district_name'] == selectedDistrictName,
                                  orElse: () => {'zone_id': 1},
                                );
                                final zoneId = selectedZone['zone_id'].toString();

                                final description = descriptionController.text;
                                descriptionController.dispose();
                                Navigator.pop(context);
                                _createIncident(selectedType!, description, zoneId);
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please fill all fields'),
                                  ),
                                );
                              }
                            },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFFD770), Color(0xFFFFC94D)],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Create',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await ConfirmationModal.show(
      context: context,
      title: 'Logout',
      message: 'Are you sure you want to logout?',
      confirmLabel: 'Logout',
      isDangerous: true,
    );

    if (confirmed != true) return;

    try {
      await _supabase.auth.signOut();
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const LoginScreen(),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          ),
          (route) => false, // Remove all routes from history
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
      }
    }
  }

  void _loadUserDisplayName() {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;
      
      // Get display_name from user's raw user metadata (stored in auth.users)
      final rawUserMetadata = user.userMetadata ?? {};
      final displayName = rawUserMetadata['display_name'] as String? ?? 
                         rawUserMetadata['name'] as String? ??
                         'User';
      
      if (displayName.isNotEmpty) {
        setState(() {
          _userDisplayName = displayName;
        });
        print('Loaded display name: $displayName');
      }
    } catch (e) {
      print('Error loading display name: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeIncidentsCount = _incidents.length;
    final now = DateTime.now();
    final dayOfWeek = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][now.weekday - 1];
    final formattedDate = 'May ${now.day}, ${now.year}';

    return MainLayout(
      currentRoute: '/dashboard',
      onLogout: () => _logout(context),
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                // Narrative Header Section
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(48, 32, 48, 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date Header
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Today is $dayOfWeek',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF2D3436),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF636E72),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        // Hero Card + Active Incidents Column + Incidents Log Row
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final availableWidth = constraints.maxWidth;
                              final availableHeight = constraints.maxHeight;
                              final gap = 32.0;
                              final remainingWidth = availableWidth - gap;
                              final tableWidth = remainingWidth * 0.65;
                              final logWidth = remainingWidth * 0.35;
                              
                              // Calculate left column height: greeting (210) + gap (24) + table (rest)
                              final greetingHeight = 210.0;
                              final greetingGap = 24.0;
                              final tableHeight = availableHeight - greetingHeight - greetingGap;
                              
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Left Column: Greeting Card + Active Incidents
                                  SizedBox(
                                    width: tableWidth,
                                    child: Column(
                                      children: [
                                        // Greeting Card
                                        Container(
                                          width: double.infinity,
                                          height: 210,
                                          decoration: BoxDecoration(
                                            image: const DecorationImage(
                                              image: AssetImage('images/traffic_bg.png'),
                                              fit: BoxFit.cover,
                                            ),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(0.04),
                                                blurRadius: 15,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          padding: const EdgeInsets.all(28),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'Hello, $_userDisplayName!',
                                                style: const TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF2D3436),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Text(
                                                'You have $activeIncidentsCount active incident${activeIncidentsCount != 1 ? 's' : ''} requiring your attention.',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w400,
                                                  color: Color(0xFF636E72),
                                                  height: 1.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        // Active Incidents Table
                                        Expanded(
                                          child: _buildIncidentsTable(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 32),
                                  // Right: Incident Log
                                  SizedBox(
                                    width: logWidth,
                                    child: _buildModernScrollableIncidentLog(),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  String _getDistrictName(Map<String, dynamic> incident) {
    try {
      final zones = incident['zones'];
      if (zones != null && zones is Map) {
        return zones['district_name'] ?? '-';
      }
      return '-';
    } catch (e) {
      return '-';
    }
  }

  Widget _buildIncidentsTable() {
    if (_incidents.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.all(32.0),
        child: Center(
          child: Text(
            'No incidents found',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF636E72),
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header with Title and Button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Active Incidents',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3436),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFFD770),
                        Color(0xFFFFC94D),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFFD770).withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _showCreateIncidentDialog,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          children: const [
                            Icon(Icons.add, size: 16, color: Colors.white),
                            SizedBox(width: 6),
                            Text(
                              'New Incident',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: const Color(0xFFF5F5F5), height: 1, thickness: 0.5),
          // Table Header Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Type',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'District',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Status',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Reported',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                SizedBox(
                  width: 60,
                  child: Text(
                    'Action',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF636E72),
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: const Color(0xFFF5F5F5), height: 1, thickness: 0.5),
          // Data Rows
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await _loadIncidents();
                await _loadIncidentLog();
              },
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    _incidents.length,
                  (index) {
                    final incident = _incidents[index];
                    return Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  incident['incident_type'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF2D3436),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  _getDistrictName(incident),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF2D3436),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Center(
                                  child: _buildStatusBadge(incident['incident_status'] ?? ''),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  DateFormatter.formatDateTime(
                                    incident['reported_at'] as String?,
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF636E72),
                                    fontWeight: FontWeight.w400,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Text(
                                  incident['description'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF636E72),
                                    fontWeight: FontWeight.w400,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.visibility),
                                        iconSize: 16,
                                        color: const Color(0xFF1976D2),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _showIncidentViewModal(incident),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.edit),
                                        iconSize: 16,
                                        color: const Color(0xFFFFD770),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _showIncidentDetails(incident),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (index < _incidents.length - 1)
                          Divider(color: const Color(0xFFF5F5F5), height: 1, thickness: 0.5),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bgColor;
    Color textColor;
    
    switch (status) {
      case 'Reported':
        bgColor = const Color(0xFFFFF4E6);
        textColor = const Color(0xFFFFD770);
        break;
      case 'In Progress':
        bgColor = const Color(0xFFE3F2FD);
        textColor = const Color(0xFF1976D2);
        break;
      case 'Resolved':
        bgColor = const Color(0xFFE8F5E9);
        textColor = const Color(0xFF43A047);
        break;
      case 'Cancelled':
        bgColor = const Color(0xFFFFEBEE);
        textColor = const Color(0xFFE53935);
        break;
      default:
        bgColor = const Color(0xFFF5F5F5);
        textColor = const Color(0xFF424242);
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildModernScrollableIncidentLog() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(28.0),
            child: Text(
              'Incidents Log',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3436),
              ),
            ),
          ),
          Divider(color: const Color(0xFFF5F5F5), height: 1, thickness: 0.5),
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
                child: _buildIncidentLogTable(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentLogTable() {
    if (_incidentLog.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24.0),
        child: Center(
          child: Text(
            'No resolved or cancelled incidents',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF636E72),
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        _incidentLog.length,
        (index) {
          final log = _incidentLog[index];
          final incidentType = log['incident_type'] ?? 'Unknown';
          final status = log['incident_status'] ?? 'Unknown';
          final reportedAt = log['reported_at'] ?? '';
          final completedAt = log['resolved_at'] ?? '';
          final description = log['description'] ?? '';

          final districtName = 
            (log['zones'] is Map ? log['zones']['district_name'] : null) as String? ??
            'Zone ${log['zone_id'] ?? 'Unknown'}';

          return GestureDetector(
            onTap: () => _showIncidentDetails(log),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12.0),
              decoration: BoxDecoration(
                color: const Color(0xFFFDFDFD),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Incident Type and Status Badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            incidentType,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2D3436),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildStatusBadge(status),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Location
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 14,
                          color: const Color(0xFF636E72),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            districtName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                              color: Color(0xFF636E72),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Description
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF636E72),
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),

                    // Timeline
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reported',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF636E72),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              DateFormatter.formatDateTime(reportedAt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                                color: Color(0xFF2D3436),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Completed',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF636E72),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              DateFormatter.formatDateTime(completedAt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                                color: Color(0xFF2D3436),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
